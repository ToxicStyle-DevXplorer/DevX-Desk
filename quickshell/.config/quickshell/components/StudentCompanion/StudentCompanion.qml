pragma ComponentBehavior: Bound

// =========================================================================
// [Core] DEVX STUDENT COMPANION OVERLAY (Super + D)
// Built on the exact DevX-Desk Settings.qml architecture & SettingsKit_UI:
// - Full 12 OS/phone style presets + live devx-ui.json & Matugen sync
// - 7 lazy-loaded chapters: Расписание, Конспекты, Граф, Таймер, Журнал, Карточки, Успеваемость
// - Clean Hero class card with inset rounded progress bar (zero speedlines)
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"
import "../Settings"

PanelWindow {
    id: root

    // --- Window state & animations (mirrors Settings.qml) ---
    property bool open: false
    property bool animShown: false
    property int currentTab: 0
    property int tabDir: 1
    property real tabReveal: 1.0
    property string statusMsg: ""
    property real slashProg: -1.0
    property bool windowAnimating: false
    property bool winMaximized: true
    property real _savedWinScale: 1.0
    property bool tuiQuickToggle: false
    property int nowHour: (new Date()).getHours()

    // Lazy tab visit flags & pending cross-tab navigation payloads
    property bool visitedTab0: false
    property bool visitedTab1: false
    property bool visitedTab2: false
    property bool visitedTab3: false
    property bool visitedTab4: false
    property bool visitedTab5: false
    property bool visitedTab6: false
    property var _pendingNoteArgs: null      // { subject, absPath }
    property var _pendingClassArgs: null     // { subject, classId }
    property string _pendingFlashcardsSubj: ""

    // --- Full devx-ui.json Style Engine (1:1 with Settings.qml) ---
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
    property string switchStyle: "preset"
    property string fontOverride: ""
    property real winScale: 1.0
    property bool solidSurfaces: false
    property bool showWindowControls: true

    property string animProfile: "auto"
    property real animSpeed: 1.0
    property real overshootMul: 1.0
    property bool reduceMotion: false
    property bool animWindow: true
    property bool animTabs: true
    property bool animHover: true
    property string tabAnimOverride: "auto"
    property bool perfMode: false

    readonly property var stylePresets: [
        { id: "system",   name: "DevX System",  sub: "Soft Editorial Manga",        accent: "",        r: 0.48, op: 0.96, card: 1.0,  font: "sans-serif",
          icon: "manga",    sel: "manga",     sw: "manga",  anim: "manga",   border: 1, title: 24, dyn: false,
          dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },
          light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        { id: "oneui",    name: "One UI 8",     sub: "Samsung Galaxy",              accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",
          icon: "circle",   sel: "tint",      sw: "oneui",  anim: "oneui",   border: 0, title: 26, dyn: false,
          dark:  { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" },
          light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        { id: "material", name: "Material You", sub: "Android 16 · M3 Expressive",  accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",
          icon: "plain",    sel: "fill",      sw: "m3",     anim: "m3",      border: 0, title: 26, dyn: true,
          dark:  { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" },
          light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        { id: "coloros",  name: "ColorOS 17",   sub: "OPPO · Aqua Dynamics",        accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",
          icon: "squircle", sel: "tint",      sw: "oneui",  anim: "coloros", border: 0, title: 26, dyn: false,
          dark:  { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" },
          light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        { id: "hyperos",  name: "HyperOS 3",    sub: "Xiaomi",                      accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",
          icon: "squircle", sel: "fill",      sw: "ios",    anim: "hyperos", border: 0, title: 26, dyn: false,
          dark:  { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" },
          light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        { id: "ios",      name: "iOS 26",       sub: "Liquid Glass",                accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",
          icon: "squircle", sel: "fill",      sw: "ios",    anim: "ios",     border: 1, title: 28, dyn: false,
          dark:  { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" },
          light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        { id: "nothing",  name: "Nothing OS 3", sub: "Monochrome · Dot",            accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",
          icon: "plain",    sel: "outline",   sw: "m3",     anim: "minimal", border: 1, title: 26, dyn: false,
          dark:  { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" },
          light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        { id: "fluent",   name: "Windows 11",   sub: "Fluent · Mica",               accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text",
          icon: "plain",    sel: "indicator", sw: "fluent", anim: "fluent",  border: 1, title: 22, dyn: false,
          dark:  { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" },
          light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        { id: "macos",    name: "macOS Tahoe",  sub: "Apple · Glass",               accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",
          icon: "squircle", sel: "fill",      sw: "ios",    anim: "macos",   border: 1, title: 22, dyn: false,
          dark:  { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" },
          light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        { id: "gnome",    name: "GNOME 49",     sub: "libadwaita",                  accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",
          icon: "plain",    sel: "tint",      sw: "ios",    anim: "gnome",   border: 0, title: 22, dyn: false,
          dark:  { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" },
          light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        { id: "kde",      name: "KDE Plasma 6", sub: "Breeze",                      accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",
          icon: "plain",    sel: "fill",      sw: "fluent", anim: "kde",     border: 1, title: 21, dyn: false,
          dark:  { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" },
          light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        { id: "lite",     name: "Lite",         sub: "Max FPS · any PC",            accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",
          icon: "square",   sel: "tint",      sw: "fluent", anim: "off",     border: 1, title: 22, dyn: false,
          dark:  { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" },
          light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } },
        { id: "tui",      name: "Neovim TUI",   sub: "Arch · Catppuccin Mocha",     accent: "#89b4fa", r: 0.22, op: 0.96, card: 1.0,  font: "JetBrainsMono Nerd Font",
          icon: "square",   sel: "indicator", sw: "fluent", anim: "minimal", border: 1, title: 22, dyn: false,
          dark:  { bg: "#11111b", surface: "#1e1e2e", text: "#cdd6f4", dim: "#7f849c" },
          light: { bg: "#eff1f5", surface: "#e6e9ef", text: "#4c4f69", dim: "#7c7f93" } }
    ]

    readonly property var tuiPaletteDark:  ["#89b4fa", "#a6e3a1", "#f9e2af", "#cba6f7", "#f38ba8", "#94e2d5", "#fab387"]
    readonly property var tuiPaletteLight: ["#1e66f5", "#40a02b", "#df8e1d", "#8839ef", "#d20f39", "#179299", "#fe640b"]

    readonly property var animProfiles: [
        { id: "manga",   mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.08, tab: "slideX",  openScale: 0.96, openY: 0 },
        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.92, openY: 0 },
        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7,  tab: "slideX",  openScale: 0.86, openY: 0 },
        { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  tab: "zoom",    openScale: 0.88, openY: 0 },
        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  tab: "slideUp", openScale: 0.9,  openY: 0 },
        { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3,  tab: "slideX",  openScale: 0.96, openY: 40 },
        { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  tab: "slideUp", openScale: 0.98, openY: 24 },
        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  tab: "fade",    openScale: 0.97, openY: 0 },
        { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  tab: "slideX",  openScale: 0.95, openY: 0 },
        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 0.96, openY: 0 },
        { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4,  tab: "zoom",    openScale: 0.7,  openY: 0 },
        { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 1.0,  openY: 0 },
        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  tab: "none",    openScale: 1.0,  openY: 0 }
    ]

    readonly property var dayShortRu: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    // O(1) lookup maps for style presets & animation profiles
    readonly property var stylePresetMap: {
        const m = Object.create(null);
        for (let i = 0; i < stylePresets.length; i++) m[stylePresets[i].id] = stylePresets[i];
        return m;
    }
    readonly property var animProfileMap: {
        const m = Object.create(null);
        for (let i = 0; i < animProfiles.length; i++) m[animProfiles[i].id] = animProfiles[i];
        return m;
    }

    // Computed design tokens (exact match with Settings.qml + SettingsKit_UI + Neovim TUI)
    readonly property string effectiveStylePreset: tuiQuickToggle ? "tui" : stylePreset
    readonly property var sty: stylePresetMap[effectiveStylePreset] || stylePresets[1]
    readonly property bool isManga: effectiveStylePreset === "system"
    readonly property bool isTui: effectiveStylePreset === "tui"
    function subjectColor(idx: int): color {
        const palArr = isDark ? tuiPaletteDark : tuiPaletteLight;
        const n = Math.abs(Math.floor(Number(idx) || 0)) % palArr.length;
        return palArr[n];
    }
    readonly property string _effectiveAnimId: (reduceMotion || StudentService.fxOverrideOff) ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile)
    readonly property var mot: animProfileMap[_effectiveAnimId] || animProfiles[0]
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? Theme.accentPrimary
                                       : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color accent: {
        const c = baseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1);
        if (!isDark && l > 0.48) return Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1.0);
        if (isDark && l < 0.35) return Qt.hsla(h, s, 0.58, 1);
        return c;
    }
    readonly property var pal: {
        if (dynamicColor) {
            const h = Math.max(0, baseAccent.hslHue);
            return isDark
                ? { bg: Qt.hsla(h, 0.20, 0.075, 1), surface: Qt.hsla(h, 0.22, 0.15, 1), text: Qt.hsla(h, 0.25, 0.93, 1), dim: Qt.hsla(h, 0.12, 0.72, 1) }
                : { bg: Qt.hsla(h, 0.45, 0.965, 1), surface: Qt.hsla(h, 0.40, 0.905, 1), text: Qt.hsla(h, 0.30, 0.11, 1), dim: Qt.hsla(h, 0.12, 0.38, 1) };
        }
        if (sty.id === "system" && isDark) {
            return { bg: Theme.bgBase, surface: Theme.bgCard, text: Theme.textPrimary, dim: Theme.textSecondary };
        }
        return isDark ? sty.dark : sty.light;
    }

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: isDark ? "#fb7185" : "#dc2626"
    readonly property color cSuccess: isDark ? "#34d399" : "#15803d"
    readonly property color cWarning: isDark ? "#fbbf24" : "#b45309"
    readonly property color cInfo: isDark ? "#38bdf8" : "#0284c7"

    readonly property color inkBorder: isManga ? Qt.alpha(cText, 0.16) : glass(cText, 0.07)
    readonly property color inkBorderActive: isManga ? Qt.alpha(accent, 0.55) : accent
    readonly property color hardShadow: isManga ? Qt.alpha(cText, 0.07) : "transparent"
    readonly property color hardShadowActive: isManga ? Qt.alpha(accent, 0.16) : "transparent"
    readonly property color glassText06: glass(cText, 0.06)
    readonly property color glassText07: glass(cText, 0.07)
    readonly property color glassText08: glass(cText, 0.08)
    readonly property color glassBg55: glass(cBg, 0.55)
    readonly property color cSurfaceRow: isManga ? cSurface : glassBg55
    readonly property color cAccentTint16: Qt.alpha(accent, 0.16)
    readonly property color cAccentTint45: Qt.alpha(accent, 0.45)
    readonly property int radCard: isManga ? r(20) : r(26)
    readonly property int rad18: r(18)
    readonly property int rad16: r(16)
    readonly property int rad14: r(14)

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real densK: density === "compact" ? 0.86 : (density === "comfy" ? 1.14 : 1.0)
    readonly property string iconKind: iconStyle !== "preset" ? iconStyle : sty.icon
    readonly property string selKind: selStyle !== "preset" ? selStyle : sty.sel
    readonly property string switchKind: switchStyle !== "preset" ? switchStyle : sty.sw
    readonly property color cardColor: solid ? cSurface : Qt.alpha(cSurface, isManga ? Math.max(0.12, Math.min(0.96, panelAlpha * 0.88)) : Math.max(0.10, Math.min(0.90, 0.55 * sty.card * panelAlpha)))
    readonly property int cardBorderW: sty.border

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property string tabAnim: (!animTabs || durMul === 0) ? "none" : (tabAnimOverride !== "auto" ? tabAnimOverride : mot.tab)
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0

    // --- Style helpers ---
    function inRange(h: int, from: int, to: int): bool {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }
    function onColor(c: color): color {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.56 ? "#101114" : "#ffffff";
    }
    function r(n: real): int { return Math.max(0, Math.round(n * rMul)); }
    function fs(n: real): int { return Math.max(8, Math.round(n * fontScale)); }
    function dur(ms: int): int { return Math.round(ms * durMul); }
    function pad2(n: int): string { return (n < 10 ? "0" : "") + n; }
    function glass(c: color, alpha: real): color { return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card))); }

    function _markTabVisited(idx: int): void {
        if (idx === 0) visitedTab0 = true;
        else if (idx === 1) visitedTab1 = true;
        else if (idx === 2) visitedTab2 = true;
        else if (idx === 3) visitedTab3 = true;
        else if (idx === 4) visitedTab4 = true;
        else if (idx === 5) visitedTab5 = true;
        else if (idx === 6) visitedTab6 = true;
    }

    function triggerSlash(): void {
        if (isManga && !reduceMotion && !perfMode && !StudentService.fxOverrideOff) {
            slashAnim.restart();
        }
    }

    function notify(msg: string): void {
        statusMsg = msg;
        statusClearTimer.restart();
        triggerSlash();
    }

    function switchTab(idx: int): void {
        if (idx < 0 || idx >= navItems.length) return;
        _markTabVisited(idx);
        if (currentTab === idx) return;
        tabDir = idx > currentTab ? 1 : -1;
        currentTab = idx;
        tabReveal = 0.0;
        tabRevealAnim.restart();
        triggerSlash();
        if (idx === 5) {
            keyScope.forceActiveFocus();
            if (StudentService.flashcardsList.length === 0 && !StudentService.flashcardsLoading) {
                StudentService.refreshFlashcards();
            }
        } else if (idx === 2) {
            keyScope.forceActiveFocus();
            if ((!StudentService.graphData || !StudentService.graphData.nodes || StudentService.graphData.nodes.length === 0) && !StudentService.graphLoading) {
                StudentService.refreshGraphData();
            }
        }
    }

    function openNoteFromGraph(subject: string, absPath: string): void {
        root.switchTab(1);
        if (notesLoader.item) {
            notesLoader.item.loadNoteFromPath(subject, absPath);
        } else {
            root._pendingNoteArgs = { subject: subject, absPath: absPath };
        }
    }

    function openFlashcardsForSubject(subject: string): void {
        root.switchTab(5);
        if (flashcardsLoader.item) {
            flashcardsLoader.item.focusSubject(subject);
        } else {
            root._pendingFlashcardsSubj = subject;
        }
    }

    function openNotesForClass(subject: string, classId: string): void {
        root.switchTab(1);
        if (notesLoader.item) {
            notesLoader.item.selectClass(subject, classId);
        } else {
            root._pendingClassArgs = { subject: subject, classId: classId };
        }
    }

    function toggleWinMaximize() {
        if (winMaximized) {
            winMaximized = false;
            winScale = _savedWinScale > 0.5 ? _savedWinScale : 1.0;
        } else {
            _savedWinScale = winScale;
            winMaximized = true;
        }
    }

    function applyUiCfg(d) {
        if (!d) return;
        const ov = (d.componentOverrides && d.componentOverrides["devx-student-companion"] && d.componentOverrides["devx-student-companion"].enabled === true)
            ? d.componentOverrides["devx-student-companion"] : null;
        const keys = [
            "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
            "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle", "switchStyle",
            "fontOverride", "winScale", "solidSurfaces", "animProfile", "animSpeed", "overshootMul",
            "reduceMotion", "animWindow", "animTabs", "animHover", "tabAnimOverride", "perfMode"
        ];
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i];
            const rawVal = (ov && ov[k] !== undefined && ov[k] !== null) ? ov[k] : d[k];
            if (rawVal !== undefined && rawVal !== null && root[k] !== rawVal) root[k] = rawVal;
        }
    }

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if ((id === "" || id === "devx-student-companion") && Theme._rawUiCfg && Object.keys(Theme._rawUiCfg).length > 0) {
                root.applyUiCfg(Theme._rawUiCfg);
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
        path: root.uiCfgPath
        blockLoading: false
        watchChanges: true
        property string _lastUiCfgRaw: ""
        onFileChanged: uiCfgReloadDebounce.restart()
        onLoaded: {
            try {
                const raw = (text() || "").trim();
                if (!raw || raw === _lastUiCfgRaw) return;
                _lastUiCfgRaw = raw;
                root.applyUiCfg(JSON.parse(raw));
            } catch (e) {
                console.warn("[StudentCompanion] devx-ui.json parse error:", e);
            }
        }
    }

    // --- 7 Clean Navigation Chapters ---
    readonly property var navItems: [
        { title: "Расписание",   sub: "Пары по дням недели",     icon: "\uf073", badge: "#3b82f6" },
        { title: "Конспекты",    sub: "Obsidian Markdown",       icon: "\uf249", badge: "#10b981" },
        { title: "Граф",         sub: "Дерево знаний и связи",   icon: "\uf126", badge: "#89b4fa" },
        { title: "Таймер",       sub: "Песочные часы",           icon: "\uf252", badge: "#8b5cf6" },
        { title: "Журнал",       sub: "Алерты и Auto-DND",       icon: "\uf0f3", badge: "#f59e0b" },
        { title: "Карточки",     sub: "Тренажёр по конспектам",  icon: "\uf02d", badge: "#ec4899" },
        { title: "Успеваемость", sub: "Баллы, лабы и GPA",       icon: "\uf19d", badge: "#06b6d4" }
    ]

    readonly property string sidebarGpaBadge: StudentService.cachedSemesterGpaBadge

    // --- Derived class tension / progress ---
    readonly property int tensionLevel: {
        if (StudentService.statusState !== "in_class") return 0;
        if (StudentService.countdownSeconds <= 300) return 3;
        if (StudentService.countdownSeconds <= 600) return 2;
        if (StudentService.countdownSeconds <= 900) return 1;
        return 0;
    }

    readonly property string tensionBadgeText: {
        if (root.tensionLevel === 3) return "Осталось ≤ 5 мин";
        if (root.tensionLevel === 2) return "Осталось ≤ 10 мин";
        if (root.tensionLevel === 1) return "Осталось ≤ 15 мин";
        return "";
    }

    readonly property color heroAccent: {
        if (root.tensionLevel >= 3) return root.cDanger;
        if (root.tensionLevel === 2) return root.cWarning;
        if (StudentService.statusState === "in_class") return root.cSuccess;
        if (StudentService.statusState === "upcoming") return root.accent;
        return root.cTextDim;
    }

    readonly property string hourglassMiniText: {
        const totalSec = Math.max(0, Math.ceil(StudentService.hourglassRemainingMs / 1000));
        const h = Math.floor(totalSec / 3600);
        const m = Math.floor((totalSec % 3600) / 60);
        const s = totalSec % 60;
        return h > 0 ? (h + ":" + pad2(m) + ":" + pad2(s)) : (pad2(m) + ":" + pad2(s));
    }

    readonly property bool hourglassPaused: !StudentService.hourglassRunning
                                            && !StudentService.hourglassFinished
                                            && StudentService.hourglassRemainingMs < StudentService.hourglassTotalMs

    // --- Window geometry & Wayland layer (Fullscreen stretch by default) ---
    readonly property int designW: 1180
    readonly property int designH: 780

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    visible: open || StudentService.visible || container.opacity > 0.01
    color: "transparent"

    WlrLayershell.namespace: "devx-student-companion"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Component.onCompleted: {
        if (StudentService.requestedTab >= 0) {
            root.switchTab(StudentService.requestedTab);
            StudentService.requestedTab = -1;
        }
        if (StudentService.visible) {
            Qt.callLater(() => {
                if (StudentService.visible) root.open = true;
            });
        }
    }

    Connections {
        target: StudentService
        function onVisibleChanged() {
            root.open = StudentService.visible;
        }
        function onRequestedTabChanged() {
            if (StudentService.requestedTab >= 0) {
                root.switchTab(StudentService.requestedTab);
                StudentService.requestedTab = -1;
            }
        }
        function onClockTextChanged() {
            if (root.open && root.colorMode === "auto") {
                const h = (new Date()).getHours();
                if (h !== root.nowHour) root.nowHour = h;
            }
        }
        function onObsidianPushFinished(ok, savedPath, action, errorMsg) {
            if (ok) root.notify("Конспект сохранён в Obsidian");
            else root.notify("Ошибка сохранения конспекта");
        }
        function onHourglassCompleted() {
            root.notify("Таймер песочных часов завершён");
        }
        function onSemesterReportExported(ok, savedPath, errorMsg) {
            if (ok) root.notify("Отчёт сохранён в Obsidian");
            else root.notify("Ошибка экспорта отчёта");
        }
    }

    onOpenChanged: {
        root.windowAnimating = root.animWindow && !root.perfMode && root.durMul > 0;
        if (root.windowAnimating) windowAnimTimer.restart();
        else windowAnimTimer.stop();
        if (open) {
            root._markTabVisited(root.currentTab);
            if (root.colorMode === "auto") root.nowHour = (new Date()).getHours();
            root.animShown = true;
            keyScope.forceActiveFocus();
        } else {
            root.animShown = false;
        }
    }

    Component.onDestruction: {
        uiCfgReloadDebounce.stop();
        statusClearTimer.stop();
        windowAnimTimer.stop();
        tabRevealAnim.stop();
        slashAnim.stop();
    }

    Timer { id: statusClearTimer; interval: 2800; onTriggered: root.statusMsg = "" }
    Timer { id: windowAnimTimer; interval: Math.max(180, root.dur(310)); repeat: false; onTriggered: root.windowAnimating = false }
    NumberAnimation { id: tabRevealAnim; target: root; property: "tabReveal"; from: 0.0; to: 1.0; duration: root.dur(260); easing.type: root.easeStd }
    NumberAnimation {
        id: slashAnim
        target: root
        property: "slashProg"
        from: 0.0
        to: 1.0
        duration: 210
        easing.type: Easing.OutExpo
        onStopped: root.slashProg = -1.0
    }

    // =========================================================================
    // MAIN FOCUS SCOPE & SETTINGS-PARITY WINDOW CONTAINER
    // =========================================================================
    FocusScope {
        id: keyScope
        anchors.centerIn: parent
        width: root.winMaximized ? parent.width : Math.min(parent.width * 0.92, root.designW)
        height: root.winMaximized ? parent.height : Math.min(parent.height * 0.92, root.designH)
        focus: true

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                if (root.currentTab === 5 && flashcardsLoader.item && flashcardsLoader.item.creatorOpen) {
                    flashcardsLoader.item.closeCreator();
                    event.accepted = true;
                    return;
                }
                if (root.currentTab === 2 && graphLoader.item && graphLoader.item.handleKey(event)) {
                    event.accepted = true;
                    return;
                }
                StudentService.close();
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_7) {
                root.switchTab(event.key - Qt.Key_1);
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Tab) {
                root.switchTab((root.currentTab + ((event.modifiers & Qt.ShiftModifier) ? root.navItems.length - 1 : 1)) % root.navItems.length);
                event.accepted = true;
            } else if (root.currentTab === 5 && flashcardsLoader.item && flashcardsLoader.item.handleKey(event)) {
                event.accepted = true;
            } else if (root.currentTab === 2 && graphLoader.item && graphLoader.item.handleKey(event)) {
                event.accepted = true;
            }
        }

        Rectangle {
            id: container
            anchors.fill: parent
            radius: root.winMaximized ? 0 : (root.isManga ? root.r(24) : (root.isTui ? root.r(14) : root.r(32)))
            color: Qt.alpha(root.cBg, root.panelAlpha)
            border.width: root.winMaximized ? 0 : (StudentService.dndActive ? 1.5 : 1)
            border.color: StudentService.dndActive ? Qt.alpha(root.cDanger, 0.65) : (root.isTui ? Qt.alpha(root.cText, 0.16) : (root.isManga ? root.inkBorder : root.glass(root.cText, 0.07)))
            clip: true

            layer.enabled: root.windowAnimating
            layer.smooth: true
            readonly property bool shown: root.animShown
            opacity: shown ? 1.0 : 0.0
            scale: (shown || !root.animWindow) ? 1.0 : root.mot.openScale
            transform: Translate {
                y: (container.shown || !root.animWindow) ? 0 : root.mot.openY
                Behavior on y {
                    enabled: root.durMul > 0
                    NumberAnimation {
                        duration: root.animWindow ? root.dur(270) : 0
                        easing.type: root.open ? root.easeEmph : root.easeStd
                        easing.overshoot: root.open ? root.overshoot : 0
                    }
                }
            }
            Behavior on opacity { NumberAnimation { duration: root.animWindow ? root.dur(root.open ? 200 : 150) : 0; easing.type: root.easeStd } }
            Behavior on scale {
                enabled: root.durMul > 0
                NumberAnimation {
                    duration: root.animWindow ? root.dur(root.open ? 285 : 165) : 0
                    easing.type: root.open ? root.easeEmph : root.easeStd
                    easing.overshoot: root.open ? root.overshoot : 0
                }
            }
            Behavior on color { ColorAnimation { duration: root.dur(300) } }

            // DND corner accent wedges (lazy Loader, 0-VRAM GPU wedges)
            Loader {
                active: root.open && StudentService.dndActive && !root.reduceMotion && !root.perfMode && !StudentService.fxOverrideOff
                anchors.fill: parent
                z: 50
                sourceComponent: StudentInkFx_UI {
                    anchors.fill: parent
                    enabled: false
                    mode: "dndWedges"
                    inkColor: StudentService.dryRunDnd ? root.cWarning : root.cDanger
                    fillColor: root.cBg
                    wedgeLeg: 30
                    suppressed: false
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 16

                // =============================================================
                // LEFT SIDEBAR (Exact Settings.qml design)
                // =============================================================
                Item {
                    Layout.preferredWidth: Math.round(256 * root.densK)
                    Layout.fillHeight: true

                    Rectangle {
                        visible: root.isManga
                        x: 2; y: 2
                        width: parent.width; height: parent.height
                        radius: root.r(20)
                        color: root.hardShadow
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: root.isManga ? root.r(20) : root.r(26)
                        color: root.cardColor
                        border.width: root.isManga ? 1 : root.cardBorderW
                        border.color: root.isManga ? root.inkBorder : root.glass(root.cText, 0.06)
                        clip: true

                        Loader {
                            active: root.open && root.isManga && !root.perfMode && !StudentService.fxOverrideOff
                            anchors.fill: parent
                            z: 0
                            sourceComponent: StudentInkFx_UI {
                                anchors.fill: parent
                                enabled: false
                                mode: "screentone"
                                corner: "bottomRight"
                                baseOpacity: 0.06
                                inkColor: root.cText
                                suppressed: false
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12
                            z: 1

                            // WindowControls_UI + Header Title
                            ColumnLayout {
                                Layout.leftMargin: 8
                                Layout.topMargin: 6
                                Layout.bottomMargin: 6
                                spacing: 4

                                WindowControls_UI {
                                    showWindowControls: root.showWindowControls
                                    windowClass: "devx-student-companion"
                                    windowTitle: "Student Companion"
                                    isMaximized: root.winMaximized
                                    onCloseRequested: StudentService.close()
                                    onMinimizeRequested: StudentService.close()
                                    onMaximizeToggled: root.toggleWinMaximize()
                                }

                                Text {
                                    visible: root.isManga
                                    text: "VOL. 01 // STUDENT DESK"
                                    color: root.cTextDim
                                    opacity: 0.55
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 1.8
                                }

                                Text {
                                    text: "Student"
                                    color: root.cText
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(root.sty.title)
                                    font.bold: true
                                }

                                Text {
                                    text: "DevX · " + root.sty.name
                                    color: root.cTextDim
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(12)
                                }
                            }

                            // Navigation Menu (7 chapters)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.min(navCol.implicitHeight + 12, Math.max(220, container.height - 340))
                                Layout.minimumHeight: 120
                                radius: root.r(20)
                                color: root.isManga ? "transparent" : root.glass(root.cBg, 0.55)
                                clip: true

                                Flickable {
                                    id: navFlick
                                    anchors.fill: parent
                                    anchors.margins: root.isManga ? 2 : 6
                                    contentHeight: navCol.implicitHeight
                                    boundsBehavior: Flickable.StopAtBounds
                                    interactive: contentHeight > height

                                    property bool navAnimReady: false
                                    Component.onCompleted: navReadyTimer.restart()
                                    Timer {
                                        id: navReadyTimer
                                        interval: 40
                                        repeat: false
                                        onTriggered: navFlick.navAnimReady = true
                                    }

                                    // Vertical iOS spring sliding selection pill (GPU Translate)
                                    Item {
                                        id: navSlider
                                        readonly property Item targetItem: (root.currentTab >= 0 && navRep.count > root.currentTab)
                                                                           ? navRep.itemAt(root.currentTab) : null
                                        readonly property real targetY: targetItem ? targetItem.y : 0
                                        z: 0
                                        x: 0
                                        y: 0
                                        width: targetItem ? targetItem.width : navFlick.width
                                        height: targetItem ? targetItem.height : Math.round(56 * root.densK)
                                        visible: targetItem !== null

                                        transform: Translate {
                                            y: navSlider.targetY
                                            Behavior on y {
                                                enabled: !root.reduceMotion && !root.perfMode && navFlick.navAnimReady
                                                NumberAnimation {
                                                    duration: 290
                                                    easing.type: Easing.OutBack
                                                    easing.overshoot: 0.72
                                                }
                                            }
                                        }

                                        Rectangle {
                                            visible: root.isManga
                                            x: 2; y: 2
                                            width: parent.width - 2; height: parent.height - 2
                                            radius: root.r(18)
                                            color: root.hardShadowActive
                                        }

                                        Rectangle {
                                            x: 0; y: 0
                                            width: root.isManga ? parent.width - 2 : parent.width
                                            height: root.isManga ? parent.height - 2 : parent.height
                                            radius: root.r(18)
                                            color: root.selKind === "manga"
                                                   ? Qt.alpha(root.accent, 0.14)
                                                   : (root.selKind === "fill"
                                                      ? root.glass(root.accent, 0.28)
                                                      : ((root.selKind === "indicator" || root.selKind === "outline")
                                                         ? root.glass(root.cText, 0.08)
                                                         : root.glass(root.accent, 0.17)))
                                            border.width: root.isManga ? 1 : (root.selKind === "outline" ? 1.5 : 0)
                                            border.color: root.isManga ? Qt.alpha(root.accent, 0.45) : root.accent

                                            Rectangle {
                                                visible: root.selKind === "indicator" || root.selKind === "manga"
                                                width: 3
                                                height: parent.height * 0.46
                                                radius: 1.5
                                                anchors.left: parent.left
                                                anchors.leftMargin: 3
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: root.accent
                                            }
                                        }
                                    }

                                    Column {
                                        id: navCol
                                        z: 1
                                        width: navFlick.width
                                        spacing: root.isManga ? 5 : 2

                                        Repeater {
                                            id: navRep
                                            model: root.navItems
                                            delegate: Item {
                                                id: navDel
                                                required property var modelData
                                                required property int index
                                                width: navCol.width
                                                height: Math.round(56 * root.densK)
                                                readonly property bool isSel: index === root.currentTab
                                                readonly property bool mangaPanel: root.isManga
                                                readonly property bool mangaSel: root.selKind === "manga"

                                                scale: navM.pressed ? 0.96 : (navM.containsMouse && !navDel.isSel ? 1.015 : 1.0)
                                                transformOrigin: Item.Center
                                                Behavior on scale {
                                                    enabled: !root.reduceMotion
                                                    NumberAnimation {
                                                        duration: navM.pressed ? 95 : 220
                                                        easing.type: navM.pressed ? Easing.OutQuad : Easing.OutBack
                                                        easing.overshoot: 1.12
                                                    }
                                                }

                                                Rectangle {
                                                    visible: navDel.mangaPanel && !navDel.isSel
                                                    x: 2; y: 2
                                                    width: parent.width - 2; height: parent.height - 2
                                                    radius: root.r(18)
                                                    color: root.hardShadow
                                                }

                                                Rectangle {
                                                    id: navFace
                                                    x: 0; y: 0
                                                    width: navDel.mangaPanel ? parent.width - 2 : parent.width
                                                    height: navDel.mangaPanel ? parent.height - 2 : parent.height
                                                    radius: root.r(18)
                                                    clip: true
                                                    color: navDel.isSel
                                                           ? "transparent"
                                                           : (navM.containsMouse
                                                              ? root.glass(root.cText, 0.055)
                                                              : (navDel.mangaPanel ? Qt.alpha(root.cBg, root.solid ? 1.0 : Math.max(0.12, root.panelAlpha * 0.72)) : "transparent"))
                                                    border.width: (navDel.mangaPanel && !navDel.isSel) ? 1 : 0
                                                    border.color: root.inkBorder
                                                    Behavior on color { ColorAnimation { duration: 130 } }

                                                    RowLayout {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: (navDel.mangaSel || root.selKind === "indicator") ? 12 : 10
                                                        anchors.rightMargin: 10
                                                        spacing: 8

                                                        Text {
                                                            visible: navDel.mangaPanel
                                                            text: "CH.0" + (navDel.index + 1)
                                                            color: navDel.isSel ? root.accent : root.cTextDim
                                                            opacity: navDel.isSel ? 0.9 : 0.55
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 10
                                                            font.bold: true
                                                        }

                                                        Rectangle {
                                                            readonly property string k: root.iconKind
                                                            Layout.preferredWidth: 32; Layout.preferredHeight: 32
                                                            radius: k === "circle" ? 16 : (k === "squircle" ? 10 : (k === "square" ? 4 : (k === "manga" ? 7 : 0)))
                                                            color: k === "plain" ? "transparent" : (k === "manga" ? Qt.alpha(navDel.isSel ? root.accent : navDel.modelData.badge, navDel.isSel ? 0.18 : 0.14) : navDel.modelData.badge)
                                                            border.width: k === "manga" ? 1 : 0
                                                            border.color: navDel.isSel ? Qt.alpha(root.accent, 0.45) : root.inkBorder
                                                            rotation: (navDel.mangaSel || k === "manga") && navDel.isSel ? -4 : 0
                                                            Behavior on rotation { NumberAnimation { duration: root.dur(260); easing.type: Easing.OutBack; easing.overshoot: 1.08 } }

                                                            Text {
                                                                anchors.centerIn: parent
                                                                text: navDel.modelData.icon
                                                                color: parent.k === "plain" ? (navDel.isSel ? root.accent : root.cTextDim)
                                                                       : (parent.k === "manga" ? (navDel.isSel ? root.accent : navDel.modelData.badge) : "#ffffff")
                                                                font.family: "JetBrainsMono Nerd Font"
                                                                font.pixelSize: parent.k === "plain" ? 17 : 14
                                                            }
                                                        }

                                                        ColumnLayout {
                                                            Layout.fillWidth: true
                                                            spacing: 1
                                                            Text {
                                                                Layout.fillWidth: true
                                                                text: navDel.modelData.title
                                                                color: navDel.isSel ? ((navDel.mangaSel || root.selKind === "fill") ? root.cText : root.accent) : root.cText
                                                                font.family: root.fontUi
                                                                font.pixelSize: root.fs(14)
                                                                font.bold: navDel.isSel
                                                                elide: Text.ElideRight
                                                            }
                                                            Text {
                                                                Layout.fillWidth: true
                                                                visible: root.density !== "compact"
                                                                text: navDel.modelData.sub
                                                                color: root.cTextDim
                                                                font.family: root.fontUi
                                                                font.pixelSize: root.fs(11)
                                                                elide: Text.ElideRight
                                                            }
                                                        }

                                                        // Live Hourglass badge on Tab 3
                                                        Rectangle {
                                                            visible: navDel.index === 3 && (StudentService.hourglassRunning || root.hourglassPaused)
                                                            Layout.preferredHeight: 22
                                                            Layout.preferredWidth: hgNavBadge.implicitWidth + 12
                                                            radius: navDel.mangaPanel ? 6 : 11
                                                            color: Qt.alpha(StudentService.hourglassRunning ? root.accent : root.cWarning, 0.18)
                                                            Text {
                                                                id: hgNavBadge
                                                                anchors.centerIn: parent
                                                                text: root.hourglassMiniText
                                                                color: StudentService.hourglassRunning ? root.accent : root.cWarning
                                                                font.family: "JetBrainsMono Nerd Font"
                                                                font.pixelSize: 10
                                                                font.bold: true
                                                            }
                                                        }

                                                        // Homework / Alert log count badge on Tab 4
                                                        Rectangle {
                                                            readonly property int badgeCount: StudentService.activeHomeworkCount > 0
                                                                                              ? StudentService.activeHomeworkCount
                                                                                              : StudentService.alertLog.length
                                                            visible: navDel.index === 4 && badgeCount > 0
                                                            Layout.preferredHeight: 20
                                                            Layout.preferredWidth: Math.max(20, logNavBadge.implicitWidth + 10)
                                                            radius: navDel.mangaPanel ? 6 : 10
                                                            color: StudentService.activeHomeworkCount > 0
                                                                   ? Qt.alpha(root.cWarning, 0.22)
                                                                   : Qt.alpha(root.accent, 0.16)
                                                            Text {
                                                                id: logNavBadge
                                                                anchors.centerIn: parent
                                                                text: String(parent.badgeCount)
                                                                color: StudentService.activeHomeworkCount > 0 ? root.cWarning : root.accent
                                                                font.family: "JetBrainsMono Nerd Font"
                                                                font.pixelSize: 10
                                                                font.bold: true
                                                            }
                                                        }

                                                        // Flashcards review count badge on Tab 5
                                                        Rectangle {
                                                            visible: navDel.index === 5 && StudentService.flashcardsReviewCount > 0
                                                            Layout.preferredHeight: 20
                                                            Layout.preferredWidth: Math.max(20, fcNavBadge.implicitWidth + 10)
                                                            radius: navDel.mangaPanel ? 6 : 10
                                                            color: Qt.alpha(root.accent, 0.16)
                                                            Text {
                                                                id: fcNavBadge
                                                                anchors.centerIn: parent
                                                                text: String(StudentService.flashcardsReviewCount)
                                                                color: root.accent
                                                                font.family: "JetBrainsMono Nerd Font"
                                                                font.pixelSize: 10
                                                                font.bold: true
                                                            }
                                                        }

                                                        // GPA badge on Tab 6
                                                        Rectangle {
                                                            visible: navDel.index === 6 && root.sidebarGpaBadge !== ""
                                                            Layout.preferredHeight: 20
                                                            Layout.preferredWidth: Math.max(30, gpaNavBadge.implicitWidth + 10)
                                                            radius: navDel.mangaPanel ? 6 : 10
                                                            color: Qt.alpha("#06b6d4", 0.18)
                                                            Text {
                                                                id: gpaNavBadge
                                                                anchors.centerIn: parent
                                                                text: root.sidebarGpaBadge
                                                                color: root.isDark ? "#22d3ee" : "#0e7490"
                                                                font.family: "JetBrainsMono Nerd Font"
                                                                font.pixelSize: 10
                                                                font.bold: true
                                                            }
                                                        }
                                                    }
                                                }

                                                MouseArea {
                                                    id: navM
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.switchTab(navDel.index)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Bottom Live Clock & Auto-DND Quick Card
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: sysCol.implicitHeight + 20
                                radius: root.r(20)
                                color: Qt.alpha(root.cBg, root.solid ? 1.0 : Math.max(0.12, root.panelAlpha * 0.72))
                                border.width: root.isManga ? 1 : 0
                                border.color: root.inkBorder

                                ColumnLayout {
                                    id: sysCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 10
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        ColumnLayout {
                                            spacing: 0
                                            Text {
                                                text: StudentService.clockText
                                                color: root.cText
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(15)
                                                font.bold: true
                                            }
                                            Text {
                                                text: root.dayShortRu[StudentService.currentWeekday] + " · " + StudentService.todayDateText
                                                color: root.cTextDim
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                            }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            implicitHeight: 22
                                            implicitWidth: dndMiniLbl.implicitWidth + 12
                                            radius: root.r(10)
                                            color: StudentService.dndActive
                                                   ? Qt.alpha(StudentService.dryRunDnd ? root.cWarning : root.cDanger, 0.20)
                                                   : root.glass(root.cText, 0.08)
                                            Text {
                                                id: dndMiniLbl
                                                anchors.centerIn: parent
                                                text: StudentService.dndActive ? (StudentService.dryRunDnd ? "DND DRY" : "DND ON") : "DND OFF"
                                                color: StudentService.dndActive
                                                       ? (StudentService.dryRunDnd ? root.cWarning : root.cDanger)
                                                       : root.cTextDim
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 9
                                                font.bold: true
                                            }
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.glass(root.cText, 0.06) }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            Layout.fillWidth: true
                                            text: "Auto-DND на паре"
                                            color: root.cText
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(12)
                                        }
                                        SettingsKit_UI.SToggle {
                                            ui: root
                                            checked: StudentService.autoDnd
                                            onToggled: (v) => StudentService.setAutoDnd(v)
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            Layout.fillWidth: true
                                            text: "Безопасный Dry-Run"
                                            color: root.cTextDim
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(11)
                                        }
                                        SettingsKit_UI.SToggle {
                                            ui: root
                                            checked: StudentService.dryRunDnd
                                            onToggled: (v) => StudentService.setDryRunDnd(v)
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            Layout.fillWidth: true
                                            text: "Neovim TUI"
                                            color: root.isTui ? root.accent : root.cTextDim
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(11)
                                            font.bold: root.isTui
                                        }
                                        SettingsKit_UI.SToggle {
                                            ui: root
                                            checked: root.tuiQuickToggle
                                            onToggled: (v) => root.tuiQuickToggle = v
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // RIGHT CONTENT AREA (Exact Settings.qml design)
                // =============================================================
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    // Top Header Bar
                    Item {
                        id: headerBar
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        Layout.leftMargin: 6
                        Layout.rightMargin: 4
                        Layout.topMargin: 4
                        clip: true

                        Item {
                            visible: root.isManga && root.slashProg >= 0.0
                            y: -14
                            x: -50
                            width: 28
                            height: headerBar.height + 28
                            rotation: -18
                            z: 20
                            transform: Translate {
                                x: root.slashProg * (headerBar.width + 100)
                            }
                            Rectangle {
                                anchors.fill: parent
                                color: Qt.alpha(root.accent, 0.28)
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 10

                            Text {
                                visible: root.isManga || root.isTui
                                text: root.isTui
                                      ? ("── CH.0" + (root.currentTab + 1) + " // " + root.navItems[root.currentTab].title.toUpperCase() + " ──")
                                      : ("CH.0" + (root.currentTab + 1) + " //")
                                color: root.accent
                                opacity: root.isTui ? 0.90 : 0.72
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(13)
                                font.bold: true
                                font.letterSpacing: root.isTui ? 1.2 : 0
                            }

                            Text {
                                visible: !root.isTui
                                text: root.navItems[root.currentTab].title
                                color: root.cText
                                font.family: root.fontUi
                                font.pixelSize: root.fs(22)
                                font.bold: true
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                visible: StudentService.hourglassRunning || root.hourglassPaused
                                implicitHeight: 30
                                implicitWidth: hgHdrRow.implicitWidth + 22
                                radius: root.r(15)
                                color: Qt.alpha(StudentService.hourglassRunning ? root.accent : root.cWarning, 0.16)
                                border.width: root.isManga ? 1 : 0
                                border.color: Qt.alpha(StudentService.hourglassRunning ? root.accent : root.cWarning, 0.35)
                                scale: hgHdrM.pressed ? 0.93 : (hgHdrM.containsMouse ? 1.03 : 1.0)
                                Behavior on scale {
                                    enabled: !root.reduceMotion
                                    NumberAnimation { duration: hgHdrM.pressed ? 90 : 210; easing.type: hgHdrM.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.2 }
                                }
                                Row {
                                    id: hgHdrRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text { text: "\uf252"; color: StudentService.hourglassRunning ? root.accent : root.cWarning; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    Text { text: root.hourglassMiniText; color: StudentService.hourglassRunning ? root.accent : root.cWarning; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                                }
                                MouseArea { id: hgHdrM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.switchTab(3) }
                            }

                            Rectangle {
                                visible: StudentService.dndActive
                                implicitHeight: 30
                                implicitWidth: dndHdrTxt.implicitWidth + 22
                                radius: root.r(15)
                                color: Qt.alpha(StudentService.dryRunDnd ? root.cWarning : root.cDanger, 0.16)
                                border.width: root.isManga ? 1 : 0
                                border.color: Qt.alpha(StudentService.dryRunDnd ? root.cWarning : root.cDanger, 0.40)
                                scale: dndHdrM.pressed ? 0.93 : (dndHdrM.containsMouse ? 1.03 : 1.0)
                                Behavior on scale {
                                    enabled: !root.reduceMotion
                                    NumberAnimation { duration: dndHdrM.pressed ? 90 : 210; easing.type: dndHdrM.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.2 }
                                }
                                Text {
                                    id: dndHdrTxt
                                    anchors.centerIn: parent
                                    text: StudentService.dryRunDnd ? "DND · Dry-Run" : "Не беспокоить"
                                    color: StudentService.dryRunDnd ? root.cWarning : root.cDanger
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(11)
                                    font.bold: true
                                }
                                MouseArea { id: dndHdrM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.switchTab(4) }
                            }

                            Rectangle {
                                visible: root.statusMsg !== ""
                                implicitHeight: 30
                                implicitWidth: stText.implicitWidth + 24
                                radius: root.r(15)
                                color: root.isManga ? root.accent : root.glass(root.accent, 0.16)
                                border.width: root.isManga ? 1 : 0
                                border.color: Qt.alpha(root.accent, 0.6)
                                Text {
                                    id: stText
                                    anchors.centerIn: parent
                                    text: root.statusMsg
                                    color: root.isManga ? root.onAccent : root.accent
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(12)
                                    font.bold: true
                                }
                            }
                        }
                    }

                    // --- Clean Live Hero Class Card (shown ONLY on Schedule tab) ---
                    Item {
                        visible: root.currentTab === 0
                        Layout.fillWidth: true
                        implicitHeight: heroInnerCol.implicitHeight + 24

                        Rectangle {
                            visible: root.isManga
                            x: 2; y: 2
                            width: parent.width; height: parent.height
                            radius: root.r(20)
                            color: root.tensionLevel >= 2 ? root.hardShadowActive : root.hardShadow
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: root.isManga ? root.r(20) : root.r(26)
                            color: root.cardColor
                            border.width: root.tensionLevel >= 2 ? 1.5 : (root.isManga ? 1 : root.cardBorderW)
                            border.color: root.tensionLevel >= 2 ? Qt.alpha(root.heroAccent, 0.65) : (root.isManga ? root.inkBorder : root.glass(root.cText, 0.07))
                            clip: true

                            // Soft ambient tint
                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Qt.alpha(root.heroAccent, root.isDark ? 0.11 : 0.07) }
                                    GradientStop { position: 0.65; color: "transparent" }
                                    GradientStop { position: 1.0; color: Qt.alpha(root.accent, root.isDark ? 0.06 : 0.04) }
                                }
                            }

                            ColumnLayout {
                                id: heroInnerCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 20
                                anchors.rightMargin: 20
                                spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 14

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3

                                        RowLayout {
                                            spacing: 8
                                            Rectangle {
                                                radius: root.r(10)
                                                color: StudentService.statusState === "in_class"
                                                       ? root.cSuccess
                                                       : Qt.alpha(root.heroAccent, root.isDark ? 0.20 : 0.14)
                                                implicitWidth: heroStatusLbl.implicitWidth + 14
                                                implicitHeight: 20
                                                Text {
                                                    id: heroStatusLbl
                                                    anchors.centerIn: parent
                                                    text: StudentService.statusLabel
                                                    color: StudentService.statusState === "in_class" ? root.onColor(root.cSuccess) : root.heroAccent
                                                    font.family: root.fontUi
                                                    font.pixelSize: root.fs(10)
                                                    font.bold: true
                                                }
                                            }

                                            Text {
                                                visible: StudentService.activeTimeRange !== ""
                                                text: StudentService.activeTimeRange
                                                color: root.cTextDim
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(11)
                                            }

                                            Rectangle {
                                                visible: StudentService.activeType !== ""
                                                radius: root.r(8)
                                                color: root.glass(root.cText, 0.08)
                                                implicitWidth: heroSecLbl.implicitWidth + 10
                                                implicitHeight: 19
                                                Text {
                                                    id: heroSecLbl
                                                    anchors.centerIn: parent
                                                    text: StudentService.activeType
                                                    color: root.cTextDim
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                            }

                                            Rectangle {
                                                visible: root.tensionBadgeText !== ""
                                                radius: root.r(9)
                                                color: root.tensionLevel >= 3 ? root.cDanger : Qt.alpha(root.heroAccent, 0.18)
                                                implicitWidth: tBadgeTxt.implicitWidth + 12
                                                implicitHeight: 19
                                                Text {
                                                    id: tBadgeTxt
                                                    anchors.centerIn: parent
                                                    text: root.tensionBadgeText
                                                    color: root.tensionLevel >= 3 ? root.onColor(root.cDanger) : root.heroAccent
                                                    font.family: root.fontUi
                                                    font.pixelSize: root.fs(10)
                                                    font.bold: true
                                                }
                                            }
                                        }

                                        Text {
                                            text: StudentService.activeSubject
                                            color: root.cText
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(18)
                                            font.bold: true
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: (StudentService.activeRoom !== "—" ? ("Ауд. " + StudentService.activeRoom) : "—")
                                                  + (StudentService.activeTeacher !== "" ? " · " + StudentService.activeTeacher : "")
                                            color: root.cTextDim
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(12)
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                        spacing: 4
                                        Text {
                                            Layout.alignment: Qt.AlignRight
                                            text: StudentService.statusState === "in_class" ? "До конца пары" : (StudentService.statusState === "upcoming" ? "До начала пары" : "Статус")
                                            color: root.cTextDim
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(10)
                                        }
                                        Text {
                                            Layout.alignment: Qt.AlignRight
                                            text: StudentService.countdownText
                                            color: root.tensionLevel >= 3 ? root.cDanger : root.cText
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(28)
                                            font.bold: true
                                        }
                                        StudentIosButton_UX {
                                            visible: StudentService.activeClassId !== ""
                                            Layout.alignment: Qt.AlignRight
                                            ui: root
                                            primary: false
                                            implicitHeight: 30
                                            icon: "\uf249"
                                            text: "Конспект"
                                            onClicked: root.openNotesForClass(StudentService.activeSubject, StudentService.activeClassId)
                                        }
                                    }
                                }

                                // Inset rounded class progress bar (neatly inside card margins)
                                Rectangle {
                                    visible: StudentService.statusState === "in_class"
                                    Layout.fillWidth: true
                                    implicitHeight: 6
                                    radius: 3
                                    color: root.glass(root.cText, 0.10)
                                    clip: true

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: Math.max(radius * 2, Math.round(parent.width * StudentService.activeProgress))
                                        radius: 3
                                        color: root.tensionLevel >= 3
                                               ? root.cDanger
                                               : (root.tensionLevel >= 2 ? root.cWarning : root.cSuccess)
                                        Behavior on width {
                                            enabled: !StudentService.reduceMotion
                                            NumberAnimation { duration: root.dur(300); easing.type: root.easeStd }
                                        }
                                        Behavior on color { ColorAnimation { duration: root.dur(200) } }
                                    }
                                }
                            }
                        }
                    }

                    // --- Live Alert Banner ---
                    Rectangle {
                        visible: StudentService.bannerVisible
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: root.r(16)
                        color: StudentService.bannerUrgency === "critical"
                               ? root.cDanger
                               : Qt.alpha(root.accent, root.isDark ? 0.20 : 0.14)
                        border.width: 1
                        border.color: StudentService.bannerUrgency === "critical" ? root.cDanger : Qt.alpha(root.accent, 0.45)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: StudentService.bannerTitle
                                color: StudentService.bannerUrgency === "critical" ? root.onColor(root.cDanger) : root.accent
                                font.family: root.fontUi
                                font.pixelSize: root.fs(12)
                                font.bold: true
                            }

                            Text {
                                text: "· " + StudentService.bannerBody
                                color: StudentService.bannerUrgency === "critical" ? Qt.alpha(root.onColor(root.cDanger), 0.92) : root.cText
                                font.family: root.fontUi
                                font.pixelSize: root.fs(12)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                implicitWidth: 24
                                implicitHeight: 24
                                radius: root.r(12)
                                color: disM.containsMouse ? Qt.alpha(root.cText, 0.16) : "transparent"
                                scale: disM.pressed ? 0.86 : (disM.containsMouse ? 1.08 : 1.0)
                                Behavior on scale {
                                    enabled: !root.reduceMotion
                                    NumberAnimation { duration: disM.pressed ? 90 : 210; easing.type: disM.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.25 }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    color: StudentService.bannerUrgency === "critical" ? root.onColor(root.cDanger) : root.cText
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                    font.bold: true
                                }
                                MouseArea {
                                    id: disM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: StudentService.dismissBanner()
                                }
                            }
                        }
                    }

                    // =========================================================
                    // ANIMATED TAB HOST (7 lazy-loaded full-width tabs)
                    // =========================================================
                    Item {
                        id: tabHost
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        readonly property real k: 1.0 - root.tabReveal
                        scale: root.tabAnim === "zoom" ? 1.0 - 0.05 * k : 1.0
                        transform: Translate {
                            x: root.tabAnim === "slideX" ? tabHost.k * 42 * root.tabDir : 0
                            y: root.tabAnim === "slideUp" ? tabHost.k * 26 : 0
                        }

                        // TAB 0: FULL-WIDTH WEEKLY UNIVERSITY SCHEDULE
                        Loader {
                            id: scheduleLoader
                            active: root.open && (root.currentTab === 0 || (root.visitedTab0 && !root.perfMode))
                            visible: root.currentTab === 0
                            anchors.fill: parent
                            opacity: root.tabReveal
                            sourceComponent: StudentSchedule_UI {
                                ui: root
                                anchors.fill: parent
                            }
                        }

                        // TAB 1: OBSIDIAN NOTES STUDIO
                        Loader {
                            id: notesLoader
                            active: root.open && (root.currentTab === 1 || (root.visitedTab1 && !root.perfMode))
                            visible: root.currentTab === 1
                            anchors.fill: parent
                            opacity: root.tabReveal
                            onLoaded: {
                                if (root._pendingNoteArgs && item) {
                                    const a = root._pendingNoteArgs;
                                    root._pendingNoteArgs = null;
                                    item.loadNoteFromPath(a.subject, a.absPath);
                                }
                                if (root._pendingClassArgs && item) {
                                    const c = root._pendingClassArgs;
                                    root._pendingClassArgs = null;
                                    item.selectClass(c.subject, c.classId);
                                }
                            }
                            sourceComponent: StudentNotes_UI {
                                ui: root
                                anchors.fill: parent
                            }
                        }

                        // TAB 2: INTERACTIVE OBSIDIAN KNOWLEDGE GRAPH
                        Loader {
                            id: graphLoader
                            active: root.open && (root.currentTab === 2 || (root.visitedTab2 && !root.perfMode))
                            visible: root.currentTab === 2
                            anchors.fill: parent
                            opacity: root.tabReveal
                            sourceComponent: StudentGraph_UI {
                                ui: root
                                anchors.fill: parent
                                onOpenNoteRequested: (subject, absPath) => root.openNoteFromGraph(subject, absPath)
                                onOpenFlashcardsRequested: (subject) => root.openFlashcardsForSubject(subject)
                                onOpenTabRequested: (tabIdx) => root.switchTab(tabIdx)
                            }
                        }

                        // TAB 3: FULL HOURGLASS STUDIO
                        Loader {
                            id: hourglassLoader
                            active: root.open && (root.currentTab === 3 || (root.visitedTab3 && !root.perfMode))
                            visible: root.currentTab === 3
                            anchors.fill: parent
                            opacity: root.tabReveal
                            sourceComponent: StudentHourglass_UI {
                                ui: root
                                compactMode: false
                                anchors.fill: parent
                            }
                        }

                        // TAB 4: HOMEWORK & TASKS + ALERTS & AUTO-DND LOG
                        Loader {
                            id: journalLoader
                            active: root.open && (root.currentTab === 4 || (root.visitedTab4 && !root.perfMode))
                            visible: root.currentTab === 4
                            anchors.fill: parent
                            opacity: root.tabReveal
                            sourceComponent: ColumnLayout {
                                anchors.fill: parent
                                spacing: 12

                                // Homework / Tasks Card (collected from `- [ ] ...` on Push)
                                Rectangle {
                                    id: hwCard
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: StudentService.homeworkList.length === 0
                                                            ? 96
                                                            : Math.min(240, Math.max(128, StudentService.homeworkList.length * 46 + 68))
                                    radius: root.radCard
                                    color: root.cardColor
                                    border.width: root.isManga ? 1 : root.cardBorderW
                                    border.color: root.isManga ? root.inkBorder : root.glassText07
                                    clip: true

                                    readonly property bool hasDone: {
                                        const list = StudentService.homeworkList || [];
                                        for (let i = 0; i < list.length; i++) {
                                            if (list[i] && list[i].done) return true;
                                        }
                                        return false;
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 16
                                        spacing: 10

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8
                                            Text {
                                                text: "Задачи и ДЗ (" + StudentService.activeHomeworkCount + ")"
                                                textFormat: Text.PlainText
                                                color: root.cText
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs(15)
                                                font.bold: true
                                                Layout.fillWidth: true
                                            }
                                            StudentIosButton_UX {
                                                ui: root
                                                primary: false
                                                implicitHeight: 30
                                                enabled: hwCard.hasDone
                                                text: "Очистить выполненные"
                                                onClicked: {
                                                    StudentService.clearDoneHomework();
                                                    root.notify("Выполненные задачи удалены");
                                                }
                                            }
                                        }

                                        ListView {
                                            id: hwList
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.rightMargin: -10
                                            clip: true
                                            reuseItems: true
                                            pixelAligned: true
                                            boundsBehavior: Flickable.StopAtBounds
                                            cacheBuffer: 240
                                            spacing: 6
                                            model: StudentService.homeworkList
                                            ScrollBar.vertical: SScrollBar { ui: root }

                                            delegate: Rectangle {
                                                id: hwRow
                                                required property var modelData
                                                width: ListView.view ? ListView.view.width - 28 : 0
                                                implicitHeight: hwRowLay.implicitHeight + 12
                                                height: implicitHeight
                                                radius: root.rad14
                                                color: root.cSurfaceRow
                                                border.width: root.isManga ? 1 : 0
                                                border.color: root.inkBorder
                                                opacity: hwRow.modelData.done ? 0.60 : 1.0

                                                RowLayout {
                                                    id: hwRowLay
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: 8
                                                    anchors.topMargin: 6
                                                    anchors.bottomMargin: 6
                                                    spacing: 10

                                                    Rectangle {
                                                        implicitWidth: 22
                                                        implicitHeight: 22
                                                        radius: root.r(7)
                                                        color: hwRow.modelData.done ? root.cSuccess : "transparent"
                                                        border.width: 1.5
                                                        border.color: hwRow.modelData.done ? root.cSuccess : Qt.alpha(root.cTextDim, 0.65)
                                                        scale: chkM.pressed ? 0.86 : 1.0
                                                        Behavior on scale {
                                                            enabled: !root.reduceMotion && !root.perfMode
                                                            NumberAnimation { duration: 110; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                                                        }
                                                        Text {
                                                            visible: Boolean(hwRow.modelData.done)
                                                            anchors.centerIn: parent
                                                            text: "✓"
                                                            textFormat: Text.PlainText
                                                            color: root.onColor(root.cSuccess)
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 12
                                                            font.bold: true
                                                        }
                                                        MouseArea {
                                                            id: chkM
                                                            anchors.fill: parent
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: StudentService.toggleHomework(hwRow.modelData.id)
                                                        }
                                                    }

                                                    Rectangle {
                                                        visible: (hwRow.modelData.subject || "") !== ""
                                                        radius: root.r(8)
                                                        color: root.cAccentTint16
                                                        implicitWidth: hwSubjTxt.implicitWidth + 12
                                                        implicitHeight: 20
                                                        Text {
                                                            id: hwSubjTxt
                                                            anchors.centerIn: parent
                                                            text: hwRow.modelData.subject || ""
                                                            textFormat: Text.PlainText
                                                            color: root.accent
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 9
                                                            font.bold: true
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: hwRow.modelData.text || ""
                                                        textFormat: Text.PlainText
                                                        color: hwRow.modelData.done ? root.cTextDim : root.cText
                                                        font.family: root.fontUi
                                                        font.pixelSize: root.fs(12)
                                                        font.strikeout: Boolean(hwRow.modelData.done)
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        visible: (hwRow.modelData.date || "") !== ""
                                                        text: hwRow.modelData.date || ""
                                                        textFormat: Text.PlainText
                                                        color: root.cTextDim
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: root.fs(10)
                                                    }

                                                    Rectangle {
                                                        implicitWidth: 26
                                                        implicitHeight: 26
                                                        radius: root.r(9)
                                                        color: hwDelM.containsMouse ? Qt.alpha(root.cDanger, 0.22) : root.glassText06
                                                        scale: hwDelM.pressed ? 0.86 : (hwDelM.containsMouse ? 1.07 : 1.0)
                                                        Behavior on scale {
                                                            enabled: !root.reduceMotion && !root.perfMode
                                                            NumberAnimation { duration: 110; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                                                        }
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "×"
                                                            textFormat: Text.PlainText
                                                            color: hwDelM.containsMouse ? root.cDanger : root.cTextDim
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 13
                                                            font.bold: true
                                                        }
                                                        MouseArea {
                                                            id: hwDelM
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: StudentService.removeHomework(hwRow.modelData.id)
                                                        }
                                                    }
                                                }
                                            }

                                            Text {
                                                visible: hwList.count === 0
                                                anchors.centerIn: parent
                                                text: "Нет задач — строки «- [ ] ...» автоматически собираются при Push в Obsidian"
                                                textFormat: Text.PlainText
                                                color: root.cTextDim
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs(11)
                                            }
                                        }
                                    }
                                }

                                // Alerts & DND Log Card
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: root.radCard
                                    color: root.cardColor
                                    border.width: root.isManga ? 1 : root.cardBorderW
                                    border.color: root.isManga ? root.inkBorder : root.glassText07
                                    clip: true

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 16
                                        spacing: 10

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                text: "Журнал уведомлений и DND (" + StudentService.alertLog.length + ")"
                                                textFormat: Text.PlainText
                                                color: root.cText
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs(15)
                                                font.bold: true
                                                Layout.fillWidth: true
                                            }
                                            StudentIosButton_UX {
                                                ui: root
                                                primary: false
                                                implicitHeight: 32
                                                text: "Очистить"
                                                onClicked: { StudentService.clearAlertLog(); root.notify("Журнал очищен"); }
                                            }
                                        }

                                        ListView {
                                            id: logList
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.rightMargin: -10
                                            clip: true
                                            reuseItems: true
                                            pixelAligned: true
                                            boundsBehavior: Flickable.StopAtBounds
                                            cacheBuffer: 240
                                            spacing: 8
                                            model: StudentService.alertLog
                                            ScrollBar.vertical: SScrollBar { ui: root }

                                            delegate: Rectangle {
                                                id: logRow
                                                required property var modelData
                                                readonly property bool isCrit: logRow.modelData.urgency === "critical"
                                                width: ListView.view ? ListView.view.width - 28 : 0
                                                implicitHeight: logCol.implicitHeight + 16
                                                radius: root.rad16
                                                color: logRow.isCrit
                                                       ? Qt.alpha(root.cDanger, root.isDark ? 0.14 : 0.09)
                                                       : root.cSurfaceRow
                                                border.width: logRow.isCrit ? 1 : (root.isManga ? 1 : 0)
                                                border.color: logRow.isCrit ? Qt.alpha(root.cDanger, 0.55) : root.inkBorder

                                                Rectangle {
                                                    visible: logRow.isCrit
                                                    anchors.left: parent.left
                                                    anchors.top: parent.top
                                                    anchors.bottom: parent.bottom
                                                    anchors.topMargin: 4
                                                    anchors.bottomMargin: 4
                                                    width: 4
                                                    radius: 2
                                                    color: root.cDanger
                                                }

                                                ColumnLayout {
                                                    id: logCol
                                                    anchors.fill: parent
                                                    anchors.leftMargin: logRow.isCrit ? 14 : 12
                                                    anchors.rightMargin: 12
                                                    anchors.topMargin: 8
                                                    anchors.bottomMargin: 8
                                                    spacing: 2

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 8
                                                        Text {
                                                            text: logRow.modelData.time || ""
                                                            textFormat: Text.PlainText
                                                            color: root.cTextDim
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: root.fs(10)
                                                        }
                                                        Text {
                                                            text: logRow.modelData.title || ""
                                                            textFormat: Text.PlainText
                                                            color: logRow.isCrit ? root.cDanger : root.cText
                                                            font.family: root.fontUi
                                                            font.pixelSize: root.fs(13)
                                                            font.bold: true
                                                            Layout.fillWidth: true
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                    Text {
                                                        text: logRow.modelData.body || ""
                                                        textFormat: Text.PlainText
                                                        color: root.cTextDim
                                                        font.family: root.fontUi
                                                        font.pixelSize: root.fs(11)
                                                        wrapMode: Text.Wrap
                                                        Layout.fillWidth: true
                                                    }
                                                }
                                            }

                                            Text {
                                                visible: logList.count === 0
                                                anchors.centerIn: parent
                                                text: "Событий пока нет — здесь появятся уведомления о парах и Auto-DND"
                                                textFormat: Text.PlainText
                                                color: root.cTextDim
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs(13)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // TAB 5: FLASHCARDS TRAINER
                        Loader {
                            id: flashcardsLoader
                            active: root.open && (root.currentTab === 5 || (root.visitedTab5 && !root.perfMode))
                            visible: root.currentTab === 5
                            anchors.fill: parent
                            opacity: root.tabReveal
                            onLoaded: {
                                if (root._pendingFlashcardsSubj !== "" && item) {
                                    const s = root._pendingFlashcardsSubj;
                                    root._pendingFlashcardsSubj = "";
                                    item.focusSubject(s);
                                }
                            }
                            sourceComponent: StudentFlashcards_UI {
                                ui: root
                                anchors.fill: parent
                                onOpenNotesRequested: root.switchTab(1)
                            }
                        }

                        // TAB 6: GRADES, LABS, ATTENDANCE & GPA TRACKER
                        Loader {
                            id: gradesLoader
                            active: root.open && (root.currentTab === 6 || (root.visitedTab6 && !root.perfMode))
                            visible: root.currentTab === 6
                            anchors.fill: parent
                            opacity: root.tabReveal
                            sourceComponent: StudentGrades_UI {
                                ui: root
                                anchors.fill: parent
                            }
                        }
                    }
                }
            }
        }
    }
}
