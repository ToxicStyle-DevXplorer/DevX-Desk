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
    // PATHS & CONSTANTS
    // =========================================================================
    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string wallHelper: homeDir + "/.config/quickshell/scripts/wall_helper"
    readonly property string wsCachePath: homeDir + "/.cache/devx-wall-ws.json"
    readonly property string uiCfgPath: homeDir + "/.config/quickshell/devx-ui.json"
    readonly property string fontDisplay: "Nimbus Sans Narrow"

    readonly property var wallpaperDirs: {
        const base = (SystemState.cfgWallpaperDir || (homeDir + "/Pictures/Wallpapers")).replace(/\/+$/, "");
        const live = homeDir + "/Pictures/LiveWallpapers";
        return base === live ? [base] : [base, live];
    }

    // Manga base constants
    readonly property color cVoid: "#09090b"
    readonly property color cPanel: "#0b0b0e"
    readonly property color cBorderDim: "#27272a"

    // Responsive section heights for fullscreen versus mode (sum = 100% height)
    readonly property int topBarH: Math.round(Math.max(48, height * 0.065))
    readonly property int carouselH: Math.round(Math.max(168, height * 0.24))
    readonly property int footerH: Math.round(Math.max(44, height * 0.065))
    readonly property int stageH: Math.max(200, height - topBarH - carouselH - footerH)

    // =====================================================================
    // STYLE & ANIMATION ENGINE (kept compatible with devx-ui.json & Theme)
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

    readonly property var stylePresetMap: Theme._presetMap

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

    readonly property var sty: {
        const _r = Theme.stylePacksRev;
        return Theme.presetFor(stylePreset);
    }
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
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.56 ? "#09090b" : "#fafafa";
    }
    function glass(c: color, alpha: real): color {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)));
    }
    function r(n: real): int { return Math.max(0, Math.round(n * rMul)); }
    function fs(n: real): int { return Math.max(8, Math.round(n * fontScale)); }
    function dur(ms: int): int { return Math.round(ms * durMul); }
    function pad2(n: int): string { return n < 10 ? ("0" + n) : String(n); }

    function toFileUrl(p: string): string {
        if (!p) return "";
        if (p.indexOf("file://") === 0) return p;
        return "file://" + p.split("/").map(seg => encodeURIComponent(seg)).join("/");
    }

    function closePicker(): void { requestClose(); }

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
    // CATALOG, VIEW MODE, MONITOR & EFFECT STATE
    // =========================================================================
    property var allWallpapers: []
    property var wallpapers: []
    property var filterClusters: []
    property var categories: ["ALL"]
    property string activeCategory: "ALL"

    // "versus" (default Seinen-Manga) | "cd" (legacy CD deck) | "grid" (legacy grid)
    property string viewMode: "versus"
    readonly property var viewModes: ["versus", "cd", "grid"]

    // Monitor choices: ALL + Quickshell.screens
    property int monitorIndex: 0
    readonly property var monitorChoices: {
        const list = ["ALL"];
        if (Quickshell.screens) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                const s = Quickshell.screens[i];
                if (s && s.name) list.push(String(s.name));
            }
        }
        return list;
    }
    readonly property string activeMonitor: monitorChoices[Math.min(monitorIndex, Math.max(0, monitorChoices.length - 1))] || "ALL"

    // Transition effect modes (T key)
    readonly property var effectModes: ["SHATTER", "WIPE", "INSTANT"]
    property int effectIndex: 0
    readonly property string activeEffect: effectModes[effectIndex] || "SHATTER"

    property int currentIndex: 0
    property int hoveredIndex: -1
    property string selectedClusterHex: ""
    property string searchQuery: ""
    property bool searchOpen: false
    property bool peekMode: false
    property bool isScanning: false
    property bool isCropping: false

    property bool confirmDelete: false
    property string deleteTargetPath: ""
    property var favoritePaths: ({})
    property bool onlyFavorites: false
    property string mediaFilter: "all"
    property string statusFlashText: ""

    // Hero preview state (kept for CD / Grid views)
    property string heroPrevThumb: ""
    property string heroCurrThumb: ""
    property string heroCurrAnimPath: ""
    property bool heroCurrIsAnim: false
    property real heroTransitionProgress: 1.0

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
    property var _wsByBase: ({})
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
                                            : String(itemAccent(activeItem))
    readonly property bool isActiveFavorite: Boolean(activeItem && activeItem.path && favoritePaths[activeItem.path])

    readonly property var currentItem: findItemByPath(currentSystemWall) || (allWallpapers.length > 0 ? allWallpapers[0] : null)
    readonly property bool hasRealCurrent: currentSystemWall !== "" && findItemByPath(currentSystemWall) !== null

    // Dynamic per-wallpaper accent colors (smoothly animated on switch)
    property color selectedAccent: itemAccent(activeItem)
    property color selectedAccentDark: itemAccentDark(activeItem)
    property color selectedContrast: itemContrast(activeItem)
    Behavior on selectedAccent { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on selectedAccentDark { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on selectedContrast { ColorAnimation { duration: 120 } }

    readonly property color currentAccent: itemAccent(currentItem)
    readonly property color currentAccentDark: itemAccentDark(currentItem)
    readonly property color currentContrast: itemContrast(currentItem)

    // Impact-frame SHATTER / WIPE overlay state
    property bool applying: false
    property string applyingEffect: "SHATTER"
    property string fxOldPath: ""
    property int fxOldW: 0
    property int fxOldH: 0
    property string fxNewPath: ""
    property string fxNewFramePath: ""
    property string fxTitle: ""
    property color fxAccent: "#f0b64d"
    property color fxAccentDark: "#5a421a"
    property color fxContrast: "#09090b"
    property real shatterClock: 0.0
    property real wipeClock: 0.0
    property bool applyLaunched: false
    property bool applyDone: false
    property bool animDone: false
    property string preloadedOldUrl: ""
    property string preloadedWipeUrl: ""
    property var _shatterShards: []
    property var _shatterSpikes: []
    property real _shatterCx: 0
    property real _shatterCy: 0

    // Safe item metadata helpers (handles cached entries gracefully)
    function itemAccent(item): color {
        if (!item) return "#cbd5e1";
        if (item.accentColor) return String(item.accentColor);
        if (item.dominantAccent) return String(item.dominantAccent);
        if (Array.isArray(item.palette) && item.palette.length > 0) return String(item.palette[0]);
        return "#cbd5e1";
    }

    function itemAccentDark(item): color {
        if (item && item.accentDark) return String(item.accentDark);
        return Qt.darker(itemAccent(item), 2.2);
    }

    function itemContrast(item): color {
        if (item && item.accentContrast) return String(item.accentContrast);
        return onColor(itemAccent(item));
    }

    function itemDisplayTitle(item): string {
        if (!item) return "NO WALLPAPER";
        if (item.displayTitle) return String(item.displayTitle);
        if (item.title) return String(item.title);
        if (item._cleanName) return String(item._cleanName).replace(/\s+/g, "_");
        return pathBaseName(String(item.path || "")).replace(/\.[^/.]+$/, "").toUpperCase();
    }

    function itemFileName(item): string {
        if (!item) return "NO WALLPAPER";
        if (item.filename) return String(item.filename);
        return pathBaseName(String(item.path || "")).toUpperCase();
    }

    function itemExt(item): string {
        if (!item) return "";
        if (item.ext) return String(item.ext);
        const fn = pathBaseName(String(item.path || ""));
        const dot = fn.lastIndexOf(".");
        return dot >= 0 ? fn.slice(dot + 1).toUpperCase() : "";
    }

    function framePathFor(item): string {
        if (!item || item.broken) return "";
        if (item.isVideo) return String(item.thumbPath || "");
        return String(item.path || item.thumbPath || "");
    }

    function pathBaseName(p: string): string {
        if (!p) return "";
        const s = p.lastIndexOf("/");
        return s >= 0 ? p.slice(s + 1) : p;
    }

    function findItemByPath(p: string): var {
        if (!p || !allWallpapers) return null;
        for (let i = 0; i < allWallpapers.length; i++) {
            if (allWallpapers[i] && String(allWallpapers[i].path || "") === p) return allWallpapers[i];
        }
        const b = pathBaseName(p);
        if (b !== "") {
            for (let j = 0; j < allWallpapers.length; j++) {
                if (allWallpapers[j] && pathBaseName(String(allWallpapers[j].path || "")) === b) return allWallpapers[j];
            }
        }
        return null;
    }

    function rebuildWsReverseMap(): void {
        const rev = Object.create(null);
        const revBase = Object.create(null);
        for (let k in wsWallpaperMap) {
            const p = wsWallpaperMap[k];
            if (!p) continue;
            if (!rev[p]) rev[p] = k;
            const b = pathBaseName(p);
            if (b && !revBase[b]) revBase[b] = k;
        }
        _wsByPath = rev;
        _wsByBase = revBase;
    }

    onWsWallpaperMapChanged: rebuildWsReverseMap()

    function syncHeroPreview(): void {
        const rawThumb = activeItem ? (activeItem.thumbPath || (!activeItem.isVideo ? activeItem.path : "")) : "";
        const nextThumb = (activeItem && !activeItem.broken && rawThumb) ? toFileUrl(String(rawThumb)) : "";
        const nextIsAnim = Boolean(activeItem && activeItem.isAnimated && !activeItem.broken);
        const nextAnimPath = nextIsAnim ? toFileUrl(String(activeItem.path || "")) : "";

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

    Timer { id: statusFlashTimer; interval: 1800; onTriggered: wallWindow.statusFlashText = "" }
    Timer {
        id: deleteConfirmTimer
        interval: 3500
        onTriggered: {
            wallWindow.confirmDelete = false;
            wallWindow.deleteTargetPath = "";
        }
    }
    Timer { id: rescanTimer; interval: 250; onTriggered: wallWindow.startScan() }
    Timer { id: searchDebounce; interval: 60; repeat: false; onTriggered: wallWindow.rebuildFilteredList() }
    Timer {
        id: settleCloseTimer
        interval: 80
        onTriggered: wallWindow.finishAndCloseOverlay()
    }
    Timer {
        id: safetyFinishTimer
        interval: 4000
        onTriggered: {
            if (wallWindow.applying) {
                wallWindow.finishAndCloseOverlay();
            }
        }
    }

    // Navigation & mode helpers
    function stepWallpaper(delta: int): void {
        if (applying || wallpapers.length === 0) return;
        const n = wallpapers.length;
        currentIndex = ((currentIndex + delta) % n + n) % n;
    }

    function jumpToWallpaper(idx: int): void {
        if (applying || idx < 0 || idx >= wallpapers.length) return;
        currentIndex = idx;
    }

    function stepCategory(delta: int): void {
        if (applying || categories.length <= 1) return;
        const curPos = categories.indexOf(activeCategory);
        const start = curPos >= 0 ? curPos : 0;
        const n = categories.length;
        setCategory(categories[((start + delta) % n + n) % n]);
    }

    function setCategory(cat: string): void {
        if (applying || cat === activeCategory) return;
        activeCategory = cat;
        rebuildFilteredList();
    }

    function selectRandom(): void {
        if (applying || wallpapers.length < 2) return;
        let pick = currentIndex;
        let guard = 0;
        while (pick === currentIndex && guard < 12) {
            pick = Math.floor(Math.random() * wallpapers.length);
            guard++;
        }
        currentIndex = pick;
    }

    function cycleMonitor(): void {
        if (applying || monitorChoices.length <= 1) return;
        monitorIndex = (monitorIndex + 1) % monitorChoices.length;
    }

    function cycleEffect(): void {
        if (applying) return;
        effectIndex = (effectIndex + 1) % effectModes.length;
    }

    function cycleViewMode(): void {
        if (applying) return;
        const idx = viewModes.indexOf(viewMode);
        viewMode = viewModes[((idx >= 0 ? idx : 0) + 1) % viewModes.length];
        Qt.callLater(function() { if (wallWindow.visible) keyScope.forceActiveFocus(); });
    }

    function isAchromaticHex(hex: string): bool {
        if (!hex || hex.length < 7) return false;
        const h = hex.charAt(0) === "#" ? hex.slice(1) : hex;
        const r = parseInt(h.slice(0, 2), 16) / 255.0;
        const g = parseInt(h.slice(2, 4), 16) / 255.0;
        const b = parseInt(h.slice(4, 6), 16) / 255.0;
        const maxC = Math.max(r, g, b);
        const minC = Math.min(r, g, b);
        return (maxC === 0 ? 0 : (maxC - minC) / maxC) < 0.15;
    }

    readonly property int effectiveSchemeIndex: (!userOverrodeScheme && isAchromaticHex(previewAccent)) ? 4 : schemeIndex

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
        const y = (rl * 0.2126729 + gl * 0.7151522 + bl * 0.0721750);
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
            if (filePath.indexOf(dirs[i] + "/") === 0) return true;
        }
        return false;
    }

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
                item._fileUrl = rawArt !== "" ? toFileUrl(rawArt) : "";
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
            if (activeCategory !== "ALL" && String(item.category || "") !== activeCategory) continue;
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
            } else if (foundIdx === -1 && wallpapers.length > 0 && currentIndex !== 0) {
                isRestoringWallIndex = true;
                currentIndex = 0;
                isRestoringWallIndex = false;
            }
        }

        if (currentIndex >= wallpapers.length) currentIndex = Math.max(0, wallpapers.length - 1);
        syncHeroPreview();
    }

    function preferredRememberedWall(): string {
        const wsKey = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id) ? String(Hyprland.focusedWorkspace.id) : "";
        if (wsKey !== "" && wsWallpaperMap[wsKey]) return wsWallpaperMap[wsKey];
        if (currentSystemWall !== "") return currentSystemWall;
        if (defaultGlobalWallpaper !== "") return defaultGlobalWallpaper;
        return lastSelectedWall;
    }

    function restoreLastWallpaperIndex(): void {
        if (!pendingRestoreLastWall || userNavigatedSinceOpen || wallpapers.length === 0) return;
        const target = preferredRememberedWall();
        if (!target) return;
        let idx = -1;
        for (let i = 0; i < wallpapers.length; i++) {
            if (wallpapers[i] && wallpapers[i].path === target) { idx = i; break; }
        }
        if (idx === -1) {
            const targetBase = pathBaseName(target);
            if (targetBase !== "") {
                for (let i = 0; i < wallpapers.length; i++) {
                    if (wallpapers[i] && pathBaseName(wallpapers[i].path) === targetBase) { idx = i; break; }
                }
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
        if (next < 0 || next >= pal.length) applySystemPalette("");
        else applySystemPalette(String(pal[next]));
    }

    onSelectedClusterHexChanged: { selectedAccentHex = ""; rebuildFilteredList(); }
    onSearchQueryChanged: {
        if (searchQuery === "") { searchDebounce.stop(); rebuildFilteredList(); }
        else searchDebounce.restart();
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
            if (pal.indexOf(selectedAccentHex) === -1) selectedAccentHex = "";
        }
    }

    function preloadOldFrame(): void {
        if (!visible || !currentItem) return;
        const fp = framePathFor(currentItem);
        const url = toFileUrl(fp);
        if (!url) return;
        if (activeEffect === "SHATTER") {
            if (url !== preloadedOldUrl) {
                if (preloadedOldUrl !== "") shatterCanvas.unloadImage(preloadedOldUrl);
                preloadedOldUrl = url;
                shatterCanvas.loadImage(url);
            }
        } else if (activeEffect === "WIPE") {
            if (url !== preloadedWipeUrl) {
                if (preloadedWipeUrl !== "") wipeCanvas.unloadImage(preloadedWipeUrl);
                preloadedWipeUrl = url;
                wipeCanvas.loadImage(url);
            }
        }
    }

    onCurrentItemChanged: preloadOldFrame()
    onActiveEffectChanged: preloadOldFrame()

    // =========================================================================
    // PROCEDURAL ICE SHATTER & WIPE CHOREOGRAPHY
    // =========================================================================
    function makeRng(seedVal: int): var {
        let s = seedVal >>> 0;
        return function() {
            s += 0x6D2B79F5;
            let t = Math.imul(s ^ (s >>> 15), 1 | s);
            t ^= t + Math.imul(t ^ (t >>> 7), 61 | t);
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296.0;
        };
    }

    function easeOutCubic(t: real): real {
        const k = Math.max(0.0, Math.min(1.0, t));
        return 1.0 - Math.pow(1.0 - k, 3.0);
    }
    function easeInCubic(t: real): real {
        const k = Math.max(0.0, Math.min(1.0, t));
        return k * k * k;
    }
    function easeOutExpo(t: real): real {
        const k = Math.max(0.0, Math.min(1.0, t));
        return k >= 1.0 ? 1.0 : 1.0 - Math.pow(2.0, -10.0 * k);
    }
    function clamp01(t: real): real {
        return Math.max(0.0, Math.min(1.0, t));
    }

    function drawCoverImage(ctx: var, imgUrl: string, iw: real, ih: real, dw: real, dh: real): bool {
        if (!imgUrl || dw <= 0 || dh <= 0) return false;
        if (iw > 0 && ih > 0) {
            const srcAspect = iw / ih;
            const dstAspect = dw / dh;
            let drawW = dw, drawH = dh, drawX = 0, drawY = 0;
            if (srcAspect > dstAspect) {
                drawH = dh;
                drawW = dh * srcAspect;
                drawX = (dw - drawW) * 0.5;
            } else {
                drawW = dw;
                drawH = dw / srcAspect;
                drawY = (dh - drawH) * 0.5;
            }
            ctx.drawImage(imgUrl, drawX, drawY, drawW, drawH);
        } else {
            ctx.drawImage(imgUrl, 0, 0, dw, dh);
        }
        return true;
    }

    function generateShatterGeometry(w: real, h: real): void {
        const rng = makeRng((Date.now() & 0xffffffff) ^ Math.round(currentIndex * 9973));
        const cx = w * 0.5 + (rng() - 0.5) * 48.0;
        const cy = h * 0.5 + (rng() - 0.5) * 34.0;
        _shatterCx = cx;
        _shatterCy = cy;

        const maxDist = Math.hypot(Math.max(cx, w - cx), Math.max(cy, h - cy)) + 90.0;
        const rayCount = 13;
        const angles = [];
        const baseStep = (Math.PI * 2.0) / rayCount;
        let acc = rng() * 0.35 + 0.14;
        for (let i = 0; i < rayCount; i++) {
            let ang = acc + (rng() - 0.5) * baseStep * 0.56;
            const mod90 = Math.abs(((ang % (Math.PI * 0.5)) + Math.PI * 0.5) % (Math.PI * 0.5));
            if (mod90 < 0.08) ang += 0.11;
            else if (mod90 > Math.PI * 0.5 - 0.08) ang -= 0.11;
            angles.push(ang);
            acc += baseStep;
        }
        angles.sort((a, b) => a - b);

        const ringFracs = [0.13, 0.29, 0.54, 1.05];
        const rings = [];
        for (let r = 0; r < ringFracs.length; r++) {
            const ringPts = [];
            for (let i = 0; i < rayCount; i++) {
                const radBase = maxDist * ringFracs[r];
                const radJit = r < ringFracs.length - 1
                               ? radBase * (1.0 + (rng() - 0.5) * 0.54)
                               : maxDist * (1.04 + rng() * 0.18);
                const angJit = r < ringFracs.length - 1
                               ? (rng() - 0.5) * baseStep * 0.44
                               : (rng() - 0.5) * baseStep * 0.14;
                const a = angles[i] + angJit;
                ringPts.push({ x: cx + Math.cos(a) * radJit, y: cy + Math.sin(a) * radJit });
            }
            rings.push(ringPts);
        }

        const shards = [];
        function pushShard(pts: var, ringIdx: int): void {
            let sx = 0, sy = 0;
            for (let k = 0; k < pts.length; k++) { sx += pts[k].x; sy += pts[k].y; }
            const mx = sx / pts.length;
            const my = sy / pts.length;
            const dx = mx - cx;
            const dy = my - cy;
            const dist = Math.hypot(dx, dy);
            const distNorm = Math.min(1.0, dist / maxDist);
            const ux = dist > 1e-3 ? dx / dist : Math.cos(rng() * Math.PI * 2);
            const uy = dist > 1e-3 ? dy / dist : Math.sin(rng() * Math.PI * 2);
            const speed = (1.0 - distNorm * 0.42) * (Math.max(w, h) * 0.62) * (0.78 + rng() * 0.62);
            const spinDeg = (rng() < 0.5 ? -1 : 1) * (12.0 + rng() * 28.0) * (1.15 - distNorm * 0.45);
            const delay = ringIdx * 0.032 + distNorm * 0.065 + rng() * 0.03;

            const microCracks = [];
            if (ringIdx >= 1 && rng() < 0.62 && pts.length >= 3) {
                const a = pts[Math.floor(rng() * pts.length)];
                const b = pts[(Math.floor(rng() * pts.length) + 1) % pts.length];
                const stX = (a.x + b.x) * 0.5;
                const stY = (a.y + b.y) * 0.5;
                microCracks.push({
                    x1: stX,
                    y1: stY,
                    x2: stX + (mx - stX) * (0.35 + rng() * 0.42) + (rng() - 0.5) * 18,
                    y2: stY + (my - stY) * (0.35 + rng() * 0.42) + (rng() - 0.5) * 18
                });
            }

            shards.push({
                pts: pts,
                cx: mx,
                cy: my,
                vx: ux * speed,
                vy: uy * speed,
                rotRad: spinDeg * Math.PI / 180.0,
                gravity: 160.0 + rng() * 240.0,
                delay: delay,
                sheen: rng(),
                facetIdx: Math.floor(rng() * pts.length),
                microCracks: microCracks
            });
        }

        const centerPt = { x: cx, y: cy };
        for (let i = 0; i < rayCount; i++) {
            const j = (i + 1) % rayCount;
            pushShard([centerPt, rings[0][i], rings[0][j]], 0);
        }
        for (let r = 0; r < ringFracs.length - 1; r++) {
            for (let i = 0; i < rayCount; i++) {
                const j = (i + 1) % rayCount;
                const p00 = rings[r][i], p01 = rings[r][j], p11 = rings[r + 1][j], p10 = rings[r + 1][i];
                if (rng() < (r === 2 ? 0.58 : 0.40)) {
                    if (rng() < 0.5) {
                        pushShard([p00, p01, p11], r + 1);
                        pushShard([p00, p11, p10], r + 1);
                    } else {
                        pushShard([p00, p01, p10], r + 1);
                        pushShard([p01, p11, p10], r + 1);
                    }
                } else {
                    pushShard([p00, p01, p11, p10], r + 1);
                }
            }
        }
        _shatterShards = shards;

        const spikes = [];
        function addEdgeSpikes(edge: string, count: int, lenMin: real, lenMax: real): void {
            for (let i = 0; i < count; i++) {
                const t = (i + 0.15 + rng() * 0.7) / count;
                const lenFrac = lenMin + rng() * (lenMax - lenMin);
                const len = (edge === "left" || edge === "right") ? w * lenFrac : h * lenFrac;
                const halfBase = (edge === "left" || edge === "right")
                                 ? (h / count) * (0.36 + rng() * 0.62)
                                 : (w / count) * (0.30 + rng() * 0.55);
                spikes.push({
                    edge: edge,
                    pos: t,
                    len: len,
                    halfBase: halfBase,
                    skew: (rng() - 0.5) * halfBase * 1.1,
                    litSide: rng() < 0.5 ? 0 : 1,
                    delay: rng() * 0.055
                });
            }
        }
        addEdgeSpikes("left", 14, 0.07, 0.24);
        addEdgeSpikes("right", 14, 0.07, 0.24);
        addEdgeSpikes("top", 9, 0.05, 0.16);
        addEdgeSpikes("bottom", 9, 0.05, 0.16);
        _shatterSpikes = spikes;
    }

    function triggerApply(itemOrPath, normPos): void {
        if (applying) return;
        const item = (typeof itemOrPath === "string") ? findItemByPath(itemOrPath) : (itemOrPath || activeItem);
        const path = (typeof itemOrPath === "string") ? itemOrPath : (item ? String(item.path || "") : "");
        if (!path) return;

        // Instant mode skips overlay completely
        if (activeEffect === "INSTANT" || reduceMotion || perfMode) {
            applyWallpaper(item || path, normPos || "0.50,0.50", "none");
            return;
        }

        const oldIt = currentItem;
        const oldFrame = oldIt ? framePathFor(oldIt) : "";
        const newFrame = item ? framePathFor(item) : path;

        applying = true;
        applyingEffect = activeEffect;
        fxOldPath = oldFrame;
        fxOldW = oldIt ? Number(oldIt.w || 0) : 0;
        fxOldH = oldIt ? Number(oldIt.h || 0) : 0;
        fxNewPath = path;
        fxNewFramePath = newFrame;
        fxTitle = itemDisplayTitle(item);
        fxAccent = itemAccent(item);
        fxAccentDark = itemAccentDark(item);
        fxContrast = itemContrast(item);
        applyLaunched = false;
        applyDone = false;
        animDone = false;
        safetyFinishTimer.restart();

        if (applyingEffect === "WIPE") {
            wipeClock = 0.0;
            const wipeUrl = toFileUrl(oldFrame);
            if (wipeUrl !== "" && !wipeCanvas.isImageLoaded(wipeUrl)) wipeCanvas.loadImage(wipeUrl);
            wipeCanvas.requestPaint();
            wipeAnim.restart();
            return;
        }

        generateShatterGeometry(wallWindow.width, wallWindow.height);
        shatterClock = 0.0;
        const oldUrl = toFileUrl(oldFrame);
        if (oldUrl !== "" && !shatterCanvas.isImageLoaded(oldUrl)) shatterCanvas.loadImage(oldUrl);
        shatterCanvas.requestPaint();
        shatterAnim.restart();
    }

    function launchOverlayBackend(): void {
        if (applyLaunched || applyWallProc.running) return;
        applyLaunched = true;

        const path = fxNewPath;
        lastSelectedWall = path;
        saveLastWallTimer.stop();

        let shouldDispatch = true;
        if (targetWorkspace > 0) {
            const nextMap = Object.assign({}, wsWallpaperMap);
            nextMap[String(targetWorkspace)] = path;
            wsWallpaperMap = nextMap;
            saveWsBindings();
            const activeWs = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : targetWorkspace;
            shouldDispatch = (activeWs === targetWorkspace);
        } else {
            defaultGlobalWallpaper = path;
            const activeWsKey = Hyprland.focusedWorkspace ? String(Hyprland.focusedWorkspace.id) : "";
            if (activeWsKey !== "" && wsWallpaperMap[activeWsKey] !== undefined) {
                const nextMap = Object.assign({}, wsWallpaperMap);
                delete nextMap[activeWsKey];
                wsWallpaperMap = nextMap;
            }
            saveWsBindings();
        }

        if (!shouldDispatch) {
            applyDone = true;
            maybeFinishOverlay();
            return;
        }

        _lastDispatchedWall = path;
        currentSystemWall = path;

        const script = homeDir + "/.local/bin/devx-wall";
        const scheme = matugenSchemes[effectiveSchemeIndex].value;
        const effectiveHex = selectedAccentHex !== "" ? selectedAccentHex : String(fxAccent);
        const monEnv = activeMonitor === "ALL" ? "" : activeMonitor;

        applyWallProc.command = [
            "env",
            "DEVX_TRANSITION_TYPE=none",
            "DEVX_TRANSITION_POS=0.50,0.50",
            "DEVX_TRANSITION_DURATION=0",
            "DEVX_TRANSITION_FPS=60",
            "DEVX_MONITOR=" + monEnv,
            "DEVX_SKIP_MATUGEN=0",
            "DEVX_ONLY_MATUGEN=0",
            "DEVX_ACCENT_HEX=" + effectiveHex,
            "DEVX_MATUGEN_TYPE=" + scheme,
            "DEVX_MATUGEN_MODE=" + matugenMode,
            script,
            path
        ];
        applyWallProc.running = true;
    }

    function maybeFinishOverlay(): void {
        if (animDone && applyDone) {
            settleCloseTimer.restart();
        }
    }

    function finishAndCloseOverlay(): void {
        safetyFinishTimer.stop();
        settleCloseTimer.stop();
        shatterAnim.stop();
        wipeAnim.stop();
        applying = false;
        applyLaunched = false;
        applyDone = false;
        animDone = false;
        SystemState.wallpaperPickerOpen = false;
    }

    function requestClose(): void {
        if (applying) return;
        SystemState.wallpaperPickerOpen = false;
    }

    NumberAnimation {
        id: shatterAnim
        target: wallWindow
        property: "shatterClock"
        from: 0.0
        to: 1.0
        duration: 1020
        easing.type: Easing.Linear
        onStopped: {
            if (wallWindow.applying && wallWindow.applyingEffect === "SHATTER") {
                if (!wallWindow.applyLaunched) wallWindow.launchOverlayBackend();
                wallWindow.animDone = true;
                wallWindow.maybeFinishOverlay();
            }
        }
    }

    NumberAnimation {
        id: wipeAnim
        target: wallWindow
        property: "wipeClock"
        from: 0.0
        to: 1.0
        duration: 520
        easing.type: Easing.InOutCubic
        onStopped: {
            if (wallWindow.applying && wallWindow.applyingEffect === "WIPE") {
                if (!wallWindow.applyLaunched) wallWindow.launchOverlayBackend();
                wallWindow.animDone = true;
                wallWindow.maybeFinishOverlay();
            }
        }
    }

    onShatterClockChanged: {
        if (applying && applyingEffect === "SHATTER") {
            if (shatterClock >= 0.56 && !applyLaunched) launchOverlayBackend();
            shatterCanvas.requestPaint();
        }
    }

    onWipeClockChanged: {
        if (applying && applyingEffect === "WIPE") {
            if (wipeClock >= 0.62 && !applyLaunched) launchOverlayBackend();
            wipeCanvas.requestPaint();
        }
    }

    Process {
        id: applyWallProc
        onExited: (exitCode, exitStatus) => {
            wallWindow.applyDone = true;
            wallWindow.maybeFinishOverlay();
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
        uiCfgReloadDebounce.stop();
        settleCloseTimer.stop();
        safetyFinishTimer.stop();
        heroFadeAnim.stop();
        shatterAnim.stop();
        wipeAnim.stop();
        if (scanProc.running) scanProc.running = false;
        if (cropProc.running) cropProc.running = false;
        if (saveWsProc.running) saveWsProc.running = false;
        if (copyProc.running) copyProc.running = false;
        if (applyWallProc.running) applyWallProc.running = false;
        if (preloadedOldUrl !== "") shatterCanvas.unloadImage(preloadedOldUrl);
        if (preloadedWipeUrl !== "") wipeCanvas.unloadImage(preloadedWipeUrl);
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
            applying = false;
            if (allWallpapers.length === 0) indexCacheView.reload();
            currentWallView.reload();
            loadWsBindings();
            startScan();
            preloadOldFrame();
            Qt.callLater(function() { if (wallWindow.visible) keyScope.forceActiveFocus(); });
        } else {
            deleteConfirmTimer.stop();
            statusFlashTimer.stop();
            rescanTimer.stop();
            searchDebounce.stop();
            settleCloseTimer.stop();
            safetyFinishTimer.stop();
            heroFadeAnim.stop();
            shatterAnim.stop();
            wipeAnim.stop();
            if (saveLastWallTimer.running) {
                saveLastWallTimer.stop();
                saveWsBindings();
            }
            if (preloadedOldUrl !== "") { shatterCanvas.unloadImage(preloadedOldUrl); preloadedOldUrl = ""; }
            if (preloadedWipeUrl !== "") { wipeCanvas.unloadImage(preloadedWipeUrl); preloadedWipeUrl = ""; }
            hoveredIndex = -1;
            peekMode = false;
            confirmDelete = false;
            searchOpen = false;
            applying = false;
        }
    }

    // =========================================================================
    // NATIVE C++20 BACKEND (wall_helper)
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
                const cachedCats = Array.isArray(parsed.categories) && parsed.categories.length > 0 ? parsed.categories : ["ALL"];
                if (cachedWalls.length > 0) {
                    wallWindow.allWallpapers = wallWindow.enrichWallpapers(cachedWalls);
                    wallWindow.filterClusters = cachedClusters;
                    wallWindow.categories = cachedCats;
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
                const cats = Array.isArray(parsed.categories) && parsed.categories.length > 0 ? parsed.categories : ["ALL"];
                wallWindow.allWallpapers = wallWindow.enrichWallpapers(walls);
                wallWindow.filterClusters = clusters;
                wallWindow.categories = cats;
                if (cats.indexOf(wallWindow.activeCategory) < 0) wallWindow.activeCategory = "ALL";
            } catch (e) {}
            wallWindow.isScanning = false;
            wallWindow.rebuildFilteredList();
        }
    }

    function cropToMonitor(item): void {
        if (!item || !item.path || item.isVideo || isCropping) return;
        isCropping = true;
        cropProc.command = [wallHelper, "--crop", item.path, String(monitorWidth), String(monitorHeight)];
        cropProc.running = true;
    }

    Process {
        id: cropProc
        stdout: StdioCollector {
            onStreamFinished: {
                wallWindow.isCropping = false;
                if (text.trim() !== "") wallWindow.startScan();
            }
        }
        onExited: (exitCode, exitStatus) => { wallWindow.isCropping = false; }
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
            if (nextMap[k] === targetPath) { delete nextMap[k]; stateChanged = true; }
        }
        if (stateChanged) wsWallpaperMap = nextMap;
        if (defaultGlobalWallpaper === targetPath) { defaultGlobalWallpaper = ""; stateChanged = true; }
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
    // WORKSPACE BINDINGS & DEVX-WALL DISPATCH
    // =========================================================================
    function loadWsBindings(): void { wsCacheView.reload(); }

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
        if (saveWsProc.running) saveWsProc.queuedPayload = payload;
        else { saveWsProc.pendingPayload = payload; saveWsProc.running = true; }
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
            if (boundPath && boundPath !== "") targetPath = boundPath;
            else if (wallWindow.defaultGlobalWallpaper !== "" && Object.keys(wallWindow.wsWallpaperMap).length > 0) targetPath = wallWindow.defaultGlobalWallpaper;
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
        const monEnv = activeMonitor === "ALL" ? "" : activeMonitor;

        Quickshell.execDetached([
            "env",
            "DEVX_TRANSITION_TYPE=" + trType,
            "DEVX_TRANSITION_POS=" + normPos,
            "DEVX_TRANSITION_DURATION=" + (trType === "none" ? "0" : "0.7"),
            "DEVX_TRANSITION_FPS=60",
            "DEVX_MONITOR=" + monEnv,
            "DEVX_SKIP_MATUGEN=" + (skipMatugen ? "1" : "0"),
            "DEVX_ONLY_MATUGEN=" + (onlyMatugen ? "1" : "0"),
            "DEVX_ACCENT_HEX=" + effectiveHex,
            "DEVX_MATUGEN_TYPE=" + scheme,
            "DEVX_MATUGEN_MODE=" + matugenMode,
            script,
            path
        ]);
    }

    function applySystemPalette(hex: string): void {
        selectedAccentHex = hex;
        if (!activeItem || !activeItem.path) return;
        dispatchWallpaperBackend(activeItem.path, "0.50,0.50", false, "none", true);
    }

    function applyWallpaper(itemOrPath, normPos, transitionOverride): void {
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
                dispatchWallpaperBackend(path, nPos, false, transitionOverride || currentTransition, false);
            }
        } else {
            defaultGlobalWallpaper = path;
            const activeWsKey = Hyprland.focusedWorkspace ? String(Hyprland.focusedWorkspace.id) : "";
            if (activeWsKey !== "" && wsWallpaperMap[activeWsKey] !== undefined) {
                const nextMap = Object.assign({}, wsWallpaperMap);
                delete nextMap[activeWsKey];
                wsWallpaperMap = nextMap;
            }
            saveWsBindings();
            dispatchWallpaperBackend(path, nPos, false, transitionOverride || currentTransition, false);
        }

        SystemState.wallpaperPickerOpen = false;
    }

    function applyRandomWallpaper(): void {
        if (wallpapers.length === 0) return;
        let idx = Math.floor(Math.random() * wallpapers.length);
        if (wallpapers.length > 1 && idx === currentIndex) idx = (idx + 1) % wallpapers.length;
        currentIndex = idx;
        selectedAccentHex = "";
        triggerApply(wallpapers[idx], "0.50,0.50");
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
        if (!p) return "";
        if (_wsByPath[p]) return _wsByPath[p];
        const b = pathBaseName(p);
        return (b && _wsByBase[b]) ? _wsByBase[b] : "";
    }

    function closeSearchOrPicker(): void {
        if (applying) return;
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

    // Footer keycaps data (rendered via Repeater instead of inline component KeyCap)
    readonly property var footerKeyCaps: [
        { k: "Tab / ←→", d: "Wallpaper" },
        { k: "↑↓ / C",   d: "Category" },
        { k: "R",        d: "Random" },
        { k: "M",        d: "Monitor" },
        { k: "T",        d: "Effect" },
        { k: "V",        d: "View" },
        { k: "↵",        d: "Apply" },
        { k: "ESC",      d: "Close" }
    ]

    // UI collapse progress during Phase 0 of SHATTER
    readonly property real uiCollapse: (applying && applyingEffect === "SHATTER")
                                       ? easeOutCubic(clamp01(shatterClock / 0.11))
                                       : ((applying && applyingEffect === "WIPE") ? 1.0 : 0.0)

    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        // Guarantee Tab / Shift+Tab NEVER leak into Qt focus chain
        Keys.onTabPressed: (event) => {
            event.accepted = true;
            if (versusLoader.item && versusLoader.item.searchFocused) return;
            if (legacyLoader.item && legacyLoader.item.searchFocused) return;
            wallWindow.stepWallpaper(1);
        }
        Keys.onBacktabPressed: (event) => {
            event.accepted = true;
            if (versusLoader.item && versusLoader.item.searchFocused) return;
            if (legacyLoader.item && legacyLoader.item.searchFocused) return;
            wallWindow.stepWallpaper(-1);
        }

        Keys.onPressed: (event) => {
            if (versusLoader.item && versusLoader.item.searchFocused) return;
            if (legacyLoader.item && legacyLoader.item.searchFocused) return;

            if (event.key === Qt.Key_Tab) {
                event.accepted = true;
                if (event.modifiers & Qt.ShiftModifier) wallWindow.stepWallpaper(-1);
                else wallWindow.stepWallpaper(1);
            } else if (event.key === Qt.Key_Backtab) {
                event.accepted = true;
                wallWindow.stepWallpaper(-1);
            } else if (event.key === Qt.Key_Escape) {
                event.accepted = true;
                wallWindow.closeSearchOrPicker();
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                event.accepted = true;
                wallWindow.triggerApply(wallWindow.activeItem);
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                event.accepted = true;
                wallWindow.stepWallpaper((event.modifiers & Qt.ShiftModifier) ? 5 : 1);
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                event.accepted = true;
                wallWindow.stepWallpaper((event.modifiers & Qt.ShiftModifier) ? -5 : -1);
            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_BracketLeft) {
                event.accepted = true;
                if (wallWindow.viewMode === "versus") wallWindow.stepCategory(-1);
                else wallWindow.stepWallpaper(-1);
            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_C || event.key === Qt.Key_BracketRight) {
                event.accepted = true;
                if (wallWindow.viewMode === "versus") wallWindow.stepCategory(1);
                else wallWindow.stepWallpaper(1);
            } else if (event.key === Qt.Key_R) {
                event.accepted = true;
                wallWindow.selectRandom();
            } else if (event.key === Qt.Key_M) {
                event.accepted = true;
                wallWindow.cycleMonitor();
            } else if (event.key === Qt.Key_T) {
                event.accepted = true;
                wallWindow.cycleEffect();
            } else if (event.key === Qt.Key_V) {
                event.accepted = true;
                wallWindow.cycleViewMode();
            } else if (event.key === Qt.Key_F) {
                event.accepted = true;
                wallWindow.toggleFavorite(wallWindow.activeItem);
            } else if (event.key === Qt.Key_Y) {
                event.accepted = true;
                wallWindow.copyWallpaperPath(wallWindow.activeItem);
            } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_X) {
                event.accepted = true;
                wallWindow.requestDeleteWallpaper(wallWindow.activeItem);
            } else if (event.key === Qt.Key_Slash) {
                event.accepted = true;
                wallWindow.searchOpen = true;
                if (versusLoader.item) versusLoader.item.focusSearch();
                else if (legacyLoader.item) legacyLoader.item.focusSearch();
            } else if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                event.accepted = true;
                wallWindow.peekMode = true;
            } else if (event.key === Qt.Key_K) {
                event.accepted = true;
                wallWindow.cyclePalette(-1);
            } else if (event.key === Qt.Key_J) {
                event.accepted = true;
                wallWindow.cyclePalette(1);
            } else {
                const num = event.key - Qt.Key_1;
                if (num >= 0 && num < 9) {
                    event.accepted = true;
                    wallWindow.jumpToWallpaper(num);
                }
            }
        }

        Keys.onReleased: (event) => {
            if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                wallWindow.peekMode = false;
                event.accepted = true;
            }
        }

        // === MODE 1: FULLSCREEN SEINEN-MANGA VERSUS (DEFAULT) ===
        Loader {
            id: versusLoader
            anchors.fill: parent
            active: wallWindow.visible && wallWindow.viewMode === "versus"
            sourceComponent: Component {
                Rectangle {
                    anchors.fill: parent
                    color: wallWindow.cVoid
                    opacity: wallWindow.peekMode ? 0.12 : 1.0
                    Behavior on opacity { NumberAnimation { duration: 130 } }

                    readonly property bool searchFocused: vsHeader.searchInput.activeFocus
                    function focusSearch(): void { vsHeader.searchInput.forceActiveFocus(); }

                    WallpaperHeroPane_UI {
                        wall: wallWindow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        y: wallWindow.topBarH
                        height: wallWindow.stageH
                        visible: !wallWindow.applying
                    }

                    WallpaperHeader_UI {
                        id: vsHeader
                        wall: wallWindow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        y: -wallWindow.topBarH * wallWindow.uiCollapse
                        height: wallWindow.topBarH
                        opacity: 1.0 - wallWindow.uiCollapse
                        z: 20
                    }

                    WallpaperCarousel_UX {
                        wall: wallWindow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        y: wallWindow.topBarH + wallWindow.stageH + (wallWindow.carouselH + wallWindow.footerH) * wallWindow.uiCollapse
                        height: wallWindow.carouselH
                        opacity: 1.0 - wallWindow.uiCollapse
                        z: 20
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        y: wallWindow.height - wallWindow.footerH + wallWindow.footerH * wallWindow.uiCollapse
                        height: wallWindow.footerH
                        color: wallWindow.cVoid
                        opacity: 1.0 - wallWindow.uiCollapse
                        z: 20

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: 1.5
                            color: wallWindow.cBorderDim
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: Math.round(Math.max(16, wallWindow.width * 0.015))

                            Repeater {
                                model: wallWindow.footerKeyCaps
                                delegate: Row {
                                    id: keyCapDelegate
                                    required property var modelData
                                    spacing: 7
                                    anchors.verticalCenter: parent.verticalCenter

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.round(kcKeyTxt.implicitWidth + 12)
                                        height: Math.round(kcKeyTxt.implicitHeight + 6)
                                        color: "#18181b"
                                        border.width: 1
                                        border.color: "#52525b"

                                        Text {
                                            id: kcKeyTxt
                                            anchors.centerIn: parent
                                            text: String(keyCapDelegate.modelData.k || "")
                                            textFormat: Text.PlainText
                                            renderType: Text.QtRendering
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.round(Math.max(11, wallWindow.height * 0.0115))
                                            font.weight: Font.Bold
                                            color: "#fafafa"
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: String(keyCapDelegate.modelData.d || "")
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.round(Math.max(12, wallWindow.height * 0.0125))
                                        color: "#e4e4e7"
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // === MODE 2 & 3: LEGACY CD DECK & GRID (PRESERVED) ===
        Loader {
            id: legacyLoader
            anchors.fill: parent
            active: wallWindow.visible && wallWindow.viewMode !== "versus"
            sourceComponent: Component {
                Item {
                    anchors.fill: parent
                    readonly property bool searchFocused: legHeader.searchInput.activeFocus
                    function focusSearch(): void { legHeader.searchInput.forceActiveFocus(); }

                    Rectangle {
                        anchors.fill: parent
                        color: "#04060A"
                        opacity: wallWindow.peekMode ? 0.12 : 0.65
                        MouseArea { anchors.fill: parent; onClicked: wallWindow.requestClose() }
                    }

                    Rectangle {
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
                        scale: fitScale
                        MouseArea { anchors.fill: parent }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Math.round(20 * wallWindow.densK)
                            spacing: Math.round(14 * wallWindow.densK)

                            WallpaperHeader_UI {
                                id: legHeader
                                wall: wallWindow
                            }

                            WallpaperCdDeck_UX {
                                wall: wallWindow
                                visible: wallWindow.viewMode === "cd"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                            }

                            WallpaperGridPane_UI {
                                wall: wallWindow
                                visible: wallWindow.viewMode === "grid"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                            }
                        }
                    }
                }
            }
        }

        // === FULLSCREEN TRANSITION OVERLAY (SHATTER / WIPE) ===
        Item {
            id: fxOverlay
            anchors.fill: parent
            z: 100
            visible: wallWindow.applying && wallWindow.applyingEffect !== "INSTANT"

            // NEW wallpaper already visible underneath the exploding shards
            Image {
                anchors.fill: parent
                source: wallWindow.fxNewFramePath !== "" ? wallWindow.toFileUrl(wallWindow.fxNewFramePath) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: true
                sourceSize.width: Math.min(2560, Math.round(wallWindow.width * 1.1))
                sourceSize.height: Math.min(1600, Math.round(wallWindow.height * 1.1))
                scale: wallWindow.applyingEffect === "SHATTER"
                       ? (1.05 - 0.05 * wallWindow.easeOutCubic(wallWindow.clamp01((wallWindow.shatterClock - 0.05) / 0.85)))
                       : 1.0
            }

            // Procedural Ice Shatter Canvas (60fps only while applying!)
            Canvas {
                id: shatterCanvas
                anchors.fill: parent
                visible: wallWindow.applying && wallWindow.applyingEffect === "SHATTER"
                renderTarget: Canvas.FramebufferObject
                renderStrategy: Canvas.Cooperative
                onImageLoaded: if (wallWindow.applying && wallWindow.applyingEffect === "SHATTER") requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    if (!ctx || width <= 0 || height <= 0) return;
                    ctx.clearRect(0, 0, width, height);
                    if (!wallWindow.applying || wallWindow.applyingEffect !== "SHATTER") return;

                    const t = wallWindow.shatterClock;
                    const oldUrl = wallWindow.toFileUrl(wallWindow.fxOldPath);
                    const hasOldImg = (oldUrl !== "" && isImageLoaded(oldUrl));
                    const accentStr = wallWindow.fxAccent.toString();
                    const accentDarkStr = wallWindow.fxAccentDark.toString();
                    const shards = wallWindow._shatterShards;
                    const spikes = wallWindow._shatterSpikes;

                    let shakeX = 0, shakeY = 0;
                    if (t >= 0.135 && t <= 0.27) {
                        const sf = 1.0 - (t - 0.135) / 0.135;
                        shakeX = Math.sin(t * 210.0) * 7.5 * sf;
                        shakeY = Math.cos(t * 265.0) * 6.0 * sf;
                    }

                    ctx.save();
                    ctx.translate(shakeX, shakeY);

                    if (t < 0.38) {
                        ctx.save();
                        if (hasOldImg) wallWindow.drawCoverImage(ctx, oldUrl, wallWindow.fxOldW, wallWindow.fxOldH, width, height);
                        else { ctx.fillStyle = "#121218"; ctx.fillRect(0, 0, width, height); }
                        ctx.restore();
                    }

                    // Phase 3: organic fracture web
                    if (t >= 0.14 && t < 0.40) {
                        const crackP = wallWindow.easeOutCubic(wallWindow.clamp01((t - 0.14) / 0.17));
                        const maxReach = Math.hypot(width, height) * 0.62 * crackP;
                        for (let s = 0; s < shards.length; s++) {
                            const sh = shards[s];
                            if (Math.hypot(sh.cx - wallWindow._shatterCx, sh.cy - wallWindow._shatterCy) > maxReach * 1.15) continue;
                            const pts = sh.pts;
                            ctx.strokeStyle = "rgba(0,0,0,0.58)";
                            ctx.lineWidth = 4.2;
                            ctx.beginPath();
                            ctx.moveTo(pts[0].x, pts[0].y);
                            for (let k = 1; k < pts.length; k++) ctx.lineTo(pts[k].x, pts[k].y);
                            ctx.closePath();
                            ctx.stroke();

                            ctx.strokeStyle = accentStr;
                            ctx.lineWidth = 1.6;
                            ctx.stroke();

                            ctx.strokeStyle = "rgba(255,255,255,0.92)";
                            ctx.lineWidth = 0.9;
                            ctx.stroke();

                            for (let m = 0; m < sh.microCracks.length; m++) {
                                const mc = sh.microCracks[m];
                                ctx.strokeStyle = "rgba(255,255,255,0.65)";
                                ctx.lineWidth = 1.0;
                                ctx.beginPath();
                                ctx.moveTo(mc.x1, mc.y1);
                                ctx.lineTo(mc.x2, mc.y2);
                                ctx.stroke();
                            }
                        }
                    }

                    // Phase 4: radial-wave exploding clipped old-wallpaper shards
                    if (t >= 0.38 && t <= 0.92) {
                        const baseFly = (t - 0.38) / 0.52;
                        for (let s = 0; s < shards.length; s++) {
                            const sh = shards[s];
                            const localT = wallWindow.clamp01((baseFly - sh.delay) / Math.max(0.28, 1.0 - sh.delay));
                            if (localT >= 0.99) continue;

                            const accel = localT * localT * 0.65 + localT * 0.35;
                            const tx = sh.vx * accel;
                            const ty = sh.vy * accel + sh.gravity * localT * localT;
                            const rot = sh.rotRad * localT;
                            const sc = 1.0 - localT * 0.24;
                            const alpha = localT < 0.55 ? 1.0 : Math.max(0.0, 1.0 - (localT - 0.55) / 0.45);
                            const pts = sh.pts;

                            ctx.save();
                            ctx.globalAlpha = alpha;
                            ctx.translate(sh.cx + tx, sh.cy + ty);
                            ctx.rotate(rot);
                            ctx.scale(sc, sc);
                            ctx.translate(-sh.cx, -sh.cy);

                            ctx.beginPath();
                            ctx.moveTo(pts[0].x, pts[0].y);
                            for (let k = 1; k < pts.length; k++) ctx.lineTo(pts[k].x, pts[k].y);
                            ctx.closePath();

                            ctx.save();
                            ctx.clip();
                            if (hasOldImg) wallWindow.drawCoverImage(ctx, oldUrl, wallWindow.fxOldW, wallWindow.fxOldH, width, height);
                            else { ctx.fillStyle = "#18181f"; ctx.fillRect(0, 0, width, height); }
                            ctx.fillStyle = sh.sheen > 0.55 ? "rgba(255,255,255,0.20)" : "rgba(255,255,255,0.06)";
                            ctx.fillRect(sh.cx - 220, sh.cy - 220, 440, 440);
                            ctx.restore();

                            ctx.strokeStyle = accentStr;
                            ctx.lineWidth = 2.0;
                            ctx.stroke();

                            const fa = pts[sh.facetIdx];
                            const fb = pts[(sh.facetIdx + 1) % pts.length];
                            ctx.strokeStyle = "rgba(255,255,255,0.95)";
                            ctx.lineWidth = 2.2;
                            ctx.beginPath();
                            ctx.moveTo(fa.x, fa.y);
                            ctx.lineTo(fb.x, fb.y);
                            ctx.stroke();

                            ctx.restore();
                        }
                    }

                    // Phase 1 & 5: perimeter stalactite spikes stabbing in & retracting
                    const spikeExt = t < 0.68
                                     ? wallWindow.easeOutExpo(wallWindow.clamp01(t / 0.19))
                                     : (1.0 - wallWindow.easeInCubic(wallWindow.clamp01((t - 0.68) / 0.28)));
                    if (spikeExt > 0.01) {
                        for (let i = 0; i < spikes.length; i++) {
                            const sp = spikes[i];
                            const localExt = t < 0.68
                                             ? wallWindow.easeOutExpo(wallWindow.clamp01((t - sp.delay) / 0.17))
                                             : spikeExt;
                            if (localExt <= 0.01) continue;
                            const L = sp.len * localExt;
                            const hb = sp.halfBase;
                            let ax = 0, ay = 0, bx = 0, by = 0, tipX = 0, tipY = 0;
                            if (sp.edge === "left") {
                                const py = sp.pos * height;
                                ax = -8; ay = py - hb; bx = -8; by = py + hb; tipX = L; tipY = py + sp.skew;
                            } else if (sp.edge === "right") {
                                const py = sp.pos * height;
                                ax = width + 8; ay = py - hb; bx = width + 8; by = py + hb; tipX = width - L; tipY = py + sp.skew;
                            } else if (sp.edge === "top") {
                                const px = sp.pos * width;
                                ax = px - hb; ay = -8; bx = px + hb; by = -8; tipX = px + sp.skew; tipY = L;
                            } else {
                                const px = sp.pos * width;
                                ax = px - hb; ay = height + 8; bx = px + hb; by = height + 8; tipX = px + sp.skew; tipY = height - L;
                            }

                            ctx.fillStyle = (i % 4 === 0) ? accentDarkStr : "#09090b";
                            ctx.beginPath();
                            ctx.moveTo(ax, ay);
                            ctx.lineTo(tipX, tipY);
                            ctx.lineTo(bx, by);
                            ctx.closePath();
                            ctx.fill();

                            ctx.fillStyle = "rgba(255,255,255,0.22)";
                            ctx.beginPath();
                            ctx.moveTo(sp.litSide === 0 ? ax : bx, sp.litSide === 0 ? ay : by);
                            ctx.lineTo(tipX, tipY);
                            ctx.lineTo((ax + bx) * 0.5, (ay + by) * 0.5);
                            ctx.closePath();
                            ctx.fill();

                            ctx.strokeStyle = accentStr;
                            ctx.lineWidth = 1.6;
                            ctx.beginPath();
                            ctx.moveTo(ax, ay);
                            ctx.lineTo(tipX, tipY);
                            ctx.lineTo(bx, by);
                            ctx.stroke();
                        }
                    }

                    // Phase 2: brief manga impact flash
                    if (t >= 0.135 && t <= 0.215) {
                        const fp = 1.0 - Math.abs((t - 0.165) / 0.045);
                        if (fp > 0) {
                            ctx.globalAlpha = Math.min(0.85, fp * 0.82);
                            const grad = ctx.createRadialGradient(
                                wallWindow._shatterCx, wallWindow._shatterCy, 0,
                                wallWindow._shatterCx, wallWindow._shatterCy, Math.max(width, height) * 0.65
                            );
                            grad.addColorStop(0.0, "#ffffff");
                            grad.addColorStop(0.45, accentStr);
                            grad.addColorStop(1.0, "rgba(255,255,255,0)");
                            ctx.fillStyle = grad;
                            ctx.fillRect(0, 0, width, height);
                        }
                    }

                    ctx.restore();
                }
            }

            // Phase 2 & 5: Bold Impact Punchline Title
            Item {
                id: punchlineBox
                anchors.centerIn: parent
                width: Math.round(wallWindow.width * 0.85)
                height: Math.round(wallWindow.height * 0.30)
                visible: wallWindow.applying && wallWindow.applyingEffect === "SHATTER" && wallWindow.shatterClock >= 0.12 && wallWindow.shatterClock <= 0.82

                readonly property real pIn: wallWindow.clamp01((wallWindow.shatterClock - 0.13) / 0.14)
                readonly property real pOut: wallWindow.clamp01((wallWindow.shatterClock - 0.66) / 0.15)
                readonly property real outBack: {
                    const c1 = 1.70158, c3 = c1 + 1.0, x = pIn - 1.0;
                    return 1.0 + c3 * x * x * x + c1 * x * x;
                }
                readonly property real chromaShift: (wallWindow.shatterClock >= 0.13 && wallWindow.shatterClock <= 0.21) ? 3.5 : 0.0

                opacity: pOut > 0 ? Math.max(0.0, 1.0 - pOut) : Math.min(1.0, pIn * 3.0)
                scale: pOut > 0 ? (1.0 + pOut * 0.18) : (1.75 - 0.75 * outBack)
                rotation: -4

                Item {
                    anchors.centerIn: parent
                    width: punchMainTxt.implicitWidth + 16
                    height: punchMainTxt.implicitHeight + 16
                    transform: Scale { yScale: Math.max(0.05, 1.0 - punchlineBox.pOut * 0.92); origin.y: punchMainTxt.implicitHeight * 0.5 }

                    Text {
                        visible: punchlineBox.chromaShift > 0.1
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: -punchlineBox.chromaShift
                        text: wallWindow.fxTitle
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: wallWindow.fontDisplay
                        font.pixelSize: Math.round(Math.min(148, wallWindow.height * 0.13))
                        font.weight: Font.Bold
                        font.italic: true
                        font.letterSpacing: 3
                        color: "#22d3ee"
                        opacity: 0.75
                    }
                    Text {
                        visible: punchlineBox.chromaShift > 0.1
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: punchlineBox.chromaShift
                        text: wallWindow.fxTitle
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: wallWindow.fontDisplay
                        font.pixelSize: Math.round(Math.min(148, wallWindow.height * 0.13))
                        font.weight: Font.Bold
                        font.italic: true
                        font.letterSpacing: 3
                        color: "#f43f5e"
                        opacity: 0.75
                    }
                    Text {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: 8
                        anchors.verticalCenterOffset: 8
                        text: wallWindow.fxTitle
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: wallWindow.fontDisplay
                        font.pixelSize: Math.round(Math.min(148, wallWindow.height * 0.13))
                        font.weight: Font.Bold
                        font.italic: true
                        font.letterSpacing: 3
                        color: "#09090b"
                    }
                    Text {
                        id: punchMainTxt
                        anchors.centerIn: parent
                        text: wallWindow.fxTitle
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: wallWindow.fontDisplay
                        font.pixelSize: Math.round(Math.min(148, wallWindow.height * 0.13))
                        font.weight: Font.Bold
                        font.italic: true
                        font.letterSpacing: 3
                        style: Text.Outline
                        styleColor: "#09090b"
                        color: "#ffffff"
                    }

                    // Skewed // SHATTERED subtitle
                    Item {
                        anchors.top: punchMainTxt.bottom
                        anchors.right: punchMainTxt.right
                        anchors.topMargin: -4
                        width: Math.round(subPunchTxt.implicitWidth + 24)
                        height: Math.round(subPunchTxt.implicitHeight + 8)

                        Rectangle {
                            width: parent.width
                            height: parent.height
                            x: 4; y: 4
                            color: "#09090b"
                            transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.18, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                        }
                        Rectangle {
                            anchors.fill: parent
                            color: wallWindow.fxAccent
                            transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.18, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                        }
                        Text {
                            id: subPunchTxt
                            anchors.centerIn: parent
                            text: "// SHATTERED"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            font.letterSpacing: 1.2
                            color: wallWindow.fxContrast
                        }
                    }
                }
            }

            // WIPE mode: fast diagonal katana sweep
            Canvas {
                id: wipeCanvas
                anchors.fill: parent
                visible: wallWindow.applying && wallWindow.applyingEffect === "WIPE"
                renderStrategy: Canvas.Cooperative
                onImageLoaded: if (wallWindow.applying && wallWindow.applyingEffect === "WIPE") requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    if (!ctx || width <= 0 || height <= 0) return;
                    ctx.clearRect(0, 0, width, height);
                    if (!wallWindow.applying || wallWindow.applyingEffect !== "WIPE") return;

                    const p = wallWindow.wipeClock;
                    const slant = height * 0.25;
                    const edgeX = -slant + (width + slant * 2.4) * p;
                    const oldUrl = wallWindow.toFileUrl(wallWindow.fxOldPath);

                    ctx.save();
                    ctx.beginPath();
                    ctx.moveTo(edgeX + slant, 0);
                    ctx.lineTo(width + 40, 0);
                    ctx.lineTo(width + 40, height);
                    ctx.lineTo(edgeX - slant, height);
                    ctx.closePath();
                    ctx.clip();

                    if (oldUrl !== "" && isImageLoaded(oldUrl)) {
                        wallWindow.drawCoverImage(ctx, oldUrl, wallWindow.fxOldW, wallWindow.fxOldH, width, height);
                    } else {
                        ctx.fillStyle = "#09090b";
                        ctx.fillRect(0, 0, width, height);
                    }
                    ctx.restore();

                    ctx.save();
                    ctx.strokeStyle = "#09090b";
                    ctx.lineWidth = 14;
                    ctx.beginPath();
                    ctx.moveTo(edgeX + slant, -10);
                    ctx.lineTo(edgeX - slant, height + 10);
                    ctx.stroke();
                    ctx.strokeStyle = wallWindow.fxAccent.toString();
                    ctx.lineWidth = 7;
                    ctx.stroke();
                    ctx.strokeStyle = "#ffffff";
                    ctx.lineWidth = 3;
                    ctx.stroke();
                    ctx.restore();
                }
            }
        }
    }
}
