pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    // =========================================================================
    // 1. БАЗОВАЯ ПАЛИТРА MATUGEN (colors.json) — ЧИСТАЯ, ДЛЯ ВСЕХ ОКНОВ ПРОЕКТА
    // =========================================================================
    property bool _colorsLoaded: false
    property color _rawBgBase: "#060608"
    property color _rawBgCard: "#0E0E12"
    property color _rawBgElevated: "#17171E"
    property color _rawBorderDefault: "#25252E"
    property color _rawTextPrimary: "#F3F3F6"
    property color _rawTextSecondary: "#8B8B98"
    property color _rawAccentPrimary: "#E11D48"
    property color _rawMatrixOff: "#1E1E26"

    property color bgBase: "#060608"
    property color bgCard: "#0E0E12"
    property color bgElevated: "#17171E"
    property color borderDefault: "#25252E"
    property color borderActive: "#424250"
    property color textPrimary: "#F3F3F6"
    property color textSecondary: "#8B8B98"
    property color accentPrimary: "#E11D48"
    property color matrixOff: "#1E1E26"

    Behavior on bgBase { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on bgCard { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on bgElevated { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on borderDefault { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on borderActive { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on textPrimary { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on textSecondary { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on accentPrimary { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }
    Behavior on matrixOff { enabled: root._colorsLoaded && !root.uiPerfMode; ColorAnimation { duration: root.animNormal } }

    readonly property string fontDisplay: "JetBrainsMono Nerd Font"
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property int radiusOuter: 18
    readonly property int radiusInner: 12
    readonly property int animFast: 160
    readonly property int animNormal: 260

    // =========================================================================
    // 2. ЕДИНЫЙ ЖИВОЙ ДВИЖОК СТИЛЕЙ ИЗ SETTINGS (~/.config/quickshell/devx-ui.json)
    //    100% синхронизирован с 12 стилями ОС, Light/Dark/Auto, акцентом,
    //    радиусами, шрифтами, профилями анимаций и perfMode.
    // =========================================================================
    property string uiStylePreset: "system"
    property string uiColorMode: "dark"
    property int uiAutoDarkFrom: 19
    property int uiAutoDarkTo: 7
    property string uiAccentMode: "preset"
    property color uiCustomAccent: "#3e91ff"
    property bool uiDynamicColor: false
    property real uiRadiusOverride: -1
    property real uiOpacityOverride: -1
    property real uiFontScale: 1.0
    property string uiIconStyleCfg: "preset"
    property string uiSelStyleCfg: "preset"
    property string uiSwitchStyleCfg: "preset"
    property string uiFontOverride: ""
    property bool uiSolidSurfaces: false
    property string uiAnimProfile: "auto"
    property real uiAnimSpeed: 1.0
    property real uiOvershootMul: 1.0
    property bool uiReduceMotion: false
    property bool uiAnimWindow: true
    property bool uiAnimTabs: true
    property bool uiAnimHover: true
    property string uiTabAnimOverride: "auto"
    property bool uiPerfMode: false

    property int _nowHour: new Date().getHours()

    readonly property var _stylePresets: [
        { id: "system",   name: "DevX System",  sub: "Soft Editorial Manga",      accent: "",        r: 0.48, op: 0.95, font: "sans-serif",             icon: "manga",    sel: "manga",     sw: "manga",  anim: "manga",   border: 1, dyn: false,
          dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },
          light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        { id: "oneui",    name: "One UI 8",     sub: "Samsung Galaxy",            accent: "#3e91ff", r: 1.0,  op: 0.96, font: "SamsungOne",             icon: "circle",   sel: "tint",      sw: "oneui",  anim: "oneui",   border: 0, dyn: false,
          dark:  { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" },
          light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        { id: "material", name: "Material You", sub: "Android 16 · M3 Expressive", accent: "#6750a4", r: 1.2,  op: 0.97, font: "Google Sans",            icon: "plain",    sel: "fill",      sw: "m3",     anim: "m3",      border: 0, dyn: true,
          dark:  { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" },
          light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        { id: "coloros",  name: "ColorOS 17",   sub: "OPPO · Aqua Dynamics",      accent: "#1cb36b", r: 1.1,  op: 0.95, font: "OPPO Sans",              icon: "squircle", sel: "tint",      sw: "oneui",  anim: "coloros", border: 0, dyn: false,
          dark:  { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" },
          light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        { id: "hyperos",  name: "HyperOS 3",    sub: "Xiaomi",                    accent: "#3482ff", r: 1.05, op: 0.95, font: "MiSans",                 icon: "squircle", sel: "fill",      sw: "ios",    anim: "hyperos", border: 0, dyn: false,
          dark:  { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" },
          light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        { id: "ios",      name: "iOS 26",       sub: "Liquid Glass",              accent: "#0a84ff", r: 1.1,  op: 0.80, font: "SF Pro Display",         icon: "squircle", sel: "fill",      sw: "ios",    anim: "ios",     border: 1, dyn: false,
          dark:  { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" },
          light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        { id: "nothing",  name: "Nothing OS 3", sub: "Monochrome · Dot",          accent: "#d71921", r: 0.7,  op: 1.0,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   sw: "m3",     anim: "minimal", border: 1, dyn: false,
          dark:  { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" },
          light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        { id: "fluent",   name: "Windows 11",   sub: "Fluent · Mica",             accent: "#4cc2ff", r: 0.32, op: 0.93, font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", sw: "fluent", anim: "fluent",  border: 1, dyn: false,
          dark:  { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" },
          light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        { id: "macos",    name: "macOS Tahoe",  sub: "Apple · Glass",             accent: "#0a84ff", r: 0.55, op: 0.86, font: "SF Pro Text",            icon: "squircle", sel: "fill",      sw: "ios",    anim: "macos",   border: 1, dyn: false,
          dark:  { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" },
          light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        { id: "gnome",    name: "GNOME 49",     sub: "libadwaita",                accent: "#3584e4", r: 0.55, op: 1.0,  font: "Adwaita Sans",           icon: "plain",    sel: "tint",      sw: "ios",    anim: "gnome",   border: 0, dyn: false,
          dark:  { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" },
          light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        { id: "kde",      name: "KDE Plasma 6", sub: "Breeze",                    accent: "#3daee9", r: 0.25, op: 0.96, font: "Noto Sans",              icon: "plain",    sel: "fill",      sw: "fluent", anim: "kde",     border: 1, dyn: false,
          dark:  { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" },
          light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        { id: "lite",     name: "Lite",         sub: "Max FPS · any PC",          accent: "#22c55e", r: 0.35, op: 1.0,  font: "sans-serif",             icon: "square",   sel: "tint",      sw: "fluent", anim: "off",     border: 1, dyn: false,
          dark:  { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" },
          light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    ]

    readonly property var _animProfiles: [
        { id: "manga",   name: "Soft Velocity", sub: "Airy editorial snap",  mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.08, tab: "slideX",  openScale: 0.96, openY: 0 },
        { id: "oneui",   name: "One UI",        sub: "Smooth, soft bounce",  mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.92, openY: 0 },
        { id: "m3",      name: "M3 Expressive", sub: "Spring physics",       mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.70, tab: "slideX",  openScale: 0.86, openY: 0 },
        { id: "coloros", name: "ColorOS Fluid", sub: "Soft zoom & inertia",  mul: 1.20, std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.90, tab: "zoom",    openScale: 0.88, openY: 0 },
        { id: "hyperos", name: "HyperOS",       sub: "Fast start, long tail", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.00, tab: "slideUp", openScale: 0.90, openY: 0 },
        { id: "ios",     name: "iOS Spring",    sub: "Fluid like iPhone",    mul: 1.10, std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.30, tab: "slideX",  openScale: 0.96, openY: 40 },
        { id: "fluent",  name: "Fluent",        sub: "Crisp & responsive",   mul: 0.80, std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.00, tab: "slideUp", openScale: 0.98, openY: 24 },
        { id: "macos",   name: "macOS",         sub: "Calm fades",           mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.60, tab: "fade",    openScale: 0.97, openY: 0 },
        { id: "gnome",   name: "GNOME",         sub: "Ease-out cubic",       mul: 0.90, std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.00, tab: "slideX",  openScale: 0.95, openY: 0 },
        { id: "kde",     name: "KDE",           sub: "Quick & simple",       mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00, tab: "fade",    openScale: 0.96, openY: 0 },
        { id: "playful", name: "Playful",       sub: "Big jelly bounce",     mul: 1.30, std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.40, tab: "zoom",    openScale: 0.70, openY: 0 },
        { id: "minimal", name: "Minimal",       sub: "Short fades only",     mul: 0.60, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00, tab: "fade",    openScale: 1.00, openY: 0 },
        { id: "off",     name: "Off",           sub: "Instant, zero cost",   mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.00, tab: "none",    openScale: 1.00, openY: 0 }
    ]

    readonly property var uiAccentSwatches: [
        "#3e91ff", "#0a84ff", "#6750a4", "#8b5cf6", "#ec4899", "#ef4444", "#f97316",
        "#f59e0b", "#eab308", "#84cc16", "#1cb36b", "#14b8a6", "#06b6d4", "#64748b"
    ]

    readonly property var _presetMap: {
        const m = Object.create(null);
        for (let i = 0; i < _stylePresets.length; i++) m[_stylePresets[i].id] = _stylePresets[i];
        return m;
    }

    readonly property var _animMap: {
        const m = Object.create(null);
        for (let i = 0; i < _animProfiles.length; i++) m[_animProfiles[i].id] = _animProfiles[i];
        return m;
    }

    function _findById(list, id, fallbackIdx) {
        if (list === _stylePresets) return _presetMap[id] || _stylePresets[fallbackIdx];
        if (list === _animProfiles) return _animMap[id] || _animProfiles[fallbackIdx];
        for (let i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
        return list[fallbackIdx];
    }

    function _inRange(h, from, to) {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }

    function _onColor(c) {
        const col = (typeof c === "string") ? Qt.color(c) : c;
        return (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.56 ? "#111216" : "#FAFAFC";
    }

    readonly property var _uiSty: _findById(_stylePresets, uiStylePreset, 0)
    readonly property var _uiMot: _findById(_animProfiles, uiReduceMotion ? "minimal" : (uiAnimProfile === "auto" ? _uiSty.anim : uiAnimProfile), 0)

    readonly property string uiStyleId: _uiSty.id
    readonly property bool uiIsDark: uiColorMode === "dark" || (uiColorMode === "auto" && _inRange(_nowHour, uiAutoDarkFrom, uiAutoDarkTo))
    readonly property bool uiIsManga: uiStyleId === "system" || uiIconStyleCfg === "manga" || uiSelStyleCfg === "manga"
    readonly property bool uiIsGlass: uiStyleId === "ios" || uiStyleId === "macos" || uiStyleId === "fluent"
    readonly property bool uiIsNothing: uiStyleId === "nothing"
    readonly property bool uiIsLite: uiStyleId === "lite"
    readonly property bool _uiUseMatugenDark: uiStyleId === "system" && uiIsDark && !uiDynamicColor

    readonly property string uiIconStyle: uiIconStyleCfg === "preset" ? _uiSty.icon : uiIconStyleCfg
    readonly property string uiSelStyle: uiSelStyleCfg === "preset" ? _uiSty.sel : uiSelStyleCfg
    readonly property string uiSwitchStyle: uiSwitchStyleCfg === "preset" ? _uiSty.sw : uiSwitchStyleCfg

    readonly property color _uiBaseAccent: (uiAccentMode === "system" || (uiAccentMode === "preset" && _uiSty.id === "system"))
                                           ? root.accentPrimary
                                           : (uiAccentMode === "custom" ? uiCustomAccent : _uiSty.accent)

    readonly property color uiAccent: {
        const c = _uiBaseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (uiDynamicColor) return Qt.hsla(h, Math.min(s, 0.72), uiIsDark ? 0.76 : 0.42, 1);
        if (!uiIsDark && l > 0.48) return Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1.0);
        if (_uiSty.id === "system" && uiAccentMode !== "custom") return c;
        if (uiIsDark && l < 0.35) return Qt.hsla(h, s, 0.58, 1);
        return c;
    }

    readonly property var _uiPal: {
        if (uiDynamicColor) {
            const h = Math.max(0, _uiBaseAccent.hslHue);
            return uiIsDark
                ? { bg: Qt.hsla(h, 0.20, 0.075, 1), surface: Qt.hsla(h, 0.22, 0.145, 1), text: Qt.hsla(h, 0.22, 0.93, 1), dim: Qt.hsla(h, 0.12, 0.70, 1) }
                : { bg: Qt.hsla(h, 0.38, 0.965, 1), surface: Qt.hsla(h, 0.34, 0.915, 1), text: Qt.hsla(h, 0.28, 0.12, 1), dim: Qt.hsla(h, 0.14, 0.40, 1) };
        }
        return uiIsDark ? _uiSty.dark : _uiSty.light;
    }

    // --- Вычисляемые поверхности (плавная смена при переключении стиля в Settings) ---
    readonly property color uiBg: _uiUseMatugenDark ? root.bgBase : _uiPal.bg
    readonly property color uiCard: _uiUseMatugenDark ? root.bgCard : _uiPal.surface
    readonly property color uiElevated: _uiUseMatugenDark
                                        ? root.bgElevated
                                        : (uiIsDark ? Qt.lighter(_uiPal.surface, 1.16) : Qt.darker(_uiPal.surface, 1.045))
    readonly property color uiTrackBg: uiIsDark
                                       ? Qt.rgba(1, 1, 1, 0.055)
                                       : Qt.rgba(0, 0, 0, 0.052)
    readonly property color uiText: _uiUseMatugenDark ? root.textPrimary : _uiPal.text
    readonly property color uiTextDim: _uiUseMatugenDark ? root.textSecondary : _uiPal.dim
    readonly property color uiOnAccent: _onColor(uiAccent)
    readonly property color uiMatrixOff: _uiUseMatugenDark
                                         ? root.matrixOff
                                         : Qt.alpha(uiText, uiIsDark ? 0.15 : 0.12)

    readonly property color uiBorder: _uiUseMatugenDark
                                      ? root.borderDefault
                                      : Qt.alpha(uiText, uiIsDark ? 0.13 : 0.11)
    readonly property color uiBorderSubtle: Qt.alpha(uiText, uiIsDark ? 0.07 : 0.07)
    readonly property color uiBorderActive: Qt.alpha(uiAccent, uiIsDark ? 0.62 : 0.68)
    readonly property color uiSpecTop: uiIsDark
                                       ? Qt.rgba(1, 1, 1, uiIsGlass ? 0.16 : 0.09)
                                       : Qt.rgba(1, 1, 1, 0.88)
    readonly property color uiSpecBottom: uiIsDark
                                          ? Qt.rgba(0, 0, 0, 0.42)
                                          : Qt.rgba(0, 0, 0, 0.07)

    // --- Семантические цвета с идеальным контрастом в Light и Dark ---
    readonly property color uiDanger: uiIsDark ? "#FB7185" : "#DC2626"
    readonly property color uiDangerSolid: uiIsDark ? "#F43F5E" : "#E11D48"
    readonly property color uiSuccess: uiIsDark ? "#34D399" : "#15803D"
    readonly property color uiSuccessSolid: uiIsDark ? "#22C55E" : "#16A34A"
    readonly property color uiWarning: uiIsDark ? "#FBBF24" : "#B45309"
    readonly property color uiWarningSolid: uiIsDark ? "#F59E0B" : "#D97706"
    readonly property color uiInfo: uiIsDark ? "#38BDF8" : "#0284C7"

    // --- Стили LockScreen (синхронизируется с Settings devx-ui.json) ---
    property string uiLockStyle: "editorial"

    // --- Список классов окон, где скрываются 3 кнопки управления окном слева ---
    property var uiHiddenWindowControlsClasses: ["TARGET_WINDOW_CLASS"]

    function isWindowControlsHidden(winClass, winTitle) {
        let list = root.uiHiddenWindowControlsClasses;
        if (!Array.isArray(list) || list.length === 0) return false;
        let cls = String(winClass || "").toLowerCase().trim();
        let ttl = String(winTitle || "").toLowerCase().trim();
        for (let i = 0; i < list.length; i++) {
            let entry = String(list[i] || "").toLowerCase().trim();
            if (!entry || entry === "target_window_class") continue;
            if (entry.startsWith("title:")) {
                let pat = entry.slice(6).trim();
                if (pat !== "" && ttl.indexOf(pat) !== -1) return true;
            } else if (cls !== "" && (cls === entry || cls.indexOf(entry) !== -1)) {
                return true;
            }
        }
        return false;
    }

    // --- Геометрия, шрифты, анимации и производительность ---
    readonly property real uiRMul: uiRadiusOverride >= 0 ? uiRadiusOverride : _uiSty.r
    readonly property bool uiSolid: uiSolidSurfaces || uiPerfMode
    readonly property real uiAlpha: uiSolid ? 1.0 : Math.max(0.12, Math.min(1.0, uiOpacityOverride >= 0 ? uiOpacityOverride : _uiSty.op))
    readonly property string uiFontDisplay: uiFontOverride !== "" ? uiFontOverride : (uiStyleId === "system" ? root.fontDisplay : _uiSty.font)
    readonly property string uiFontMono: root.fontMono

    readonly property real uiDurMul: _uiMot.mul * uiAnimSpeed * (uiPerfMode ? 0.55 : 1.0)
    readonly property int uiEaseStd: _uiMot.std
    readonly property int uiEaseEmph: uiPerfMode ? _uiMot.std : _uiMot.emph
    readonly property real uiOvershoot: Math.max(0.0, _uiMot.ov * uiOvershootMul)
    readonly property string uiTabAnim: (!uiAnimTabs || uiPerfMode || uiDurMul <= 0.01) ? "none" : (uiTabAnimOverride !== "auto" ? uiTabAnimOverride : _uiMot.tab)
    readonly property real uiOpenScale: _uiMot.openScale
    readonly property real uiOpenY: _uiMot.openY
    readonly property bool uiFxEnabled: !uiPerfMode && !uiReduceMotion && uiDurMul > 0.01
    readonly property bool uiAllowAnims: !uiPerfMode && !uiReduceMotion && uiDurMul > 0.01

    readonly property int uiRadOuter: Math.max(10, Math.min(24, Math.round(20 * Math.max(0.45, Math.min(1.22, uiRMul)))))
    readonly property int uiRadInner: uiRad(8)

    function uiRad(base) {
        let factor = Math.max(0.38, Math.min(1.25, uiRMul * 1.15));
        return Math.max(2, Math.round(base * factor));
    }

    function uiDur(ms) {
        if (uiReduceMotion || uiDurMul <= 0.01) return 0;
        return Math.max(16, Math.round(ms * uiDurMul));
    }

    // =========================================================================
    // 2.5. PER-COMPONENT VISUAL STYLE OVERRIDES (O(1) CACHE + TARGETED SIGNAL)
    // =========================================================================
    signal componentOverrideChanged(string moduleId)

    property var componentOverrides: ({})
    property var _rawUiCfg: ({})
    property int overridesRev: 0
    property int _globalStyleRev: 0
    readonly property var _resolvedStyleCache: Object.create(null)
    property bool _hasPendingOverrideSave: false
    property bool _uiCfgLoaded: false
    property string _pendingOverridePayload: ""
    property string _lastWrittenUiJson: ""
    property string _lastLoadedUiJson: ""
    property string _lastLoadedColorsJson: ""
    property double _selfWriteUntilMs: 0

    property string styleEditorModuleId: ""
    property string styleEditorTitle: ""
    property bool styleEditorOpen: false

    readonly property string settingsHelperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/settings_helper"

    function _clearStyleCache(moduleId) {
        if (!moduleId || moduleId === "") {
            const ks = Object.keys(root._resolvedStyleCache);
            for (let i = 0; i < ks.length; i++) delete root._resolvedStyleCache[ks[i]];
        } else {
            delete root._resolvedStyleCache[moduleId];
        }
    }

    function _invalidateAllStyles() {
        root._clearStyleCache("");
        root._globalStyleRev = root._globalStyleRev + 1;
        root.componentOverrideChanged("");
    }

    function overrideFor(moduleId: string): var {
        if (!moduleId || !root.componentOverrides || typeof root.componentOverrides !== "object") return null;
        const ov = root.componentOverrides[moduleId];
        return (ov && typeof ov === "object" && ov.enabled === true) ? ov : null;
    }

    function rawOverrideFor(moduleId: string): var {
        if (!moduleId || !root.componentOverrides || typeof root.componentOverrides !== "object") return null;
        const ov = root.componentOverrides[moduleId];
        return (ov && typeof ov === "object") ? ov : null;
    }

    function resolveStyle(moduleId: string): var {
        // Reactive dependency ONLY on global theme changes (NOT single-module edits)
        const _g = root._globalStyleRev;
        const key = moduleId || "";
        const cached = root._resolvedStyleCache[key];
        if (cached !== undefined) return cached;

        const ov = root.overrideFor(key);

        const sPreset = (ov && typeof ov.stylePreset === "string") ? ov.stylePreset : root.uiStylePreset;
        const cMode = (ov && typeof ov.colorMode === "string") ? ov.colorMode : root.uiColorMode;
        const aFrom = (ov && typeof ov.autoDarkFrom === "number") ? ov.autoDarkFrom : root.uiAutoDarkFrom;
        const aTo = (ov && typeof ov.autoDarkTo === "number") ? ov.autoDarkTo : root.uiAutoDarkTo;
        const accMode = (ov && typeof ov.accentMode === "string") ? ov.accentMode : root.uiAccentMode;
        const custAcc = (ov && typeof ov.customAccent === "string" && ov.customAccent.length > 0) ? Qt.color(ov.customAccent) : root.uiCustomAccent;
        const dynCol = (ov && typeof ov.dynamicColor === "boolean") ? ov.dynamicColor : root.uiDynamicColor;
        const radOvr = (ov && typeof ov.radiusOverride === "number") ? ov.radiusOverride : root.uiRadiusOverride;
        const opOvr = (ov && typeof ov.opacityOverride === "number") ? ov.opacityOverride : root.uiOpacityOverride;
        const fScale = (ov && typeof ov.fontScale === "number") ? ov.fontScale : root.uiFontScale;
        const aProf = (ov && typeof ov.animProfile === "string") ? ov.animProfile : root.uiAnimProfile;
        const aSpd = (ov && typeof ov.animSpeed === "number") ? ov.animSpeed : root.uiAnimSpeed;
        const ovMul = (ov && typeof ov.overshootMul === "number") ? ov.overshootMul : root.uiOvershootMul;

        const sty = root._presetMap[sPreset] || root._stylePresets[0];
        const motId = root.uiReduceMotion ? "minimal" : (aProf === "auto" ? sty.anim : aProf);
        const mot = root._animMap[motId] || root._animProfiles[0];
        const isDark = cMode === "dark" || (cMode === "auto" && root._inRange(root._nowHour, aFrom, aTo));
        const isManga = sty.id === "system" || (!ov && root.uiIsManga);
        const isGlass = sty.id === "ios" || sty.id === "macos" || sty.id === "fluent";
        const useMatugenDark = sty.id === "system" && isDark && !dynCol;

        const baseAcc = (accMode === "system" || (accMode === "preset" && sty.id === "system"))
            ? root._rawAccentPrimary
            : (accMode === "custom" ? custAcc : Qt.color(sty.accent));

        let acc = baseAcc;
        const h = Math.max(0, baseAcc.hslHue);
        const s = baseAcc.hslSaturation;
        const l = baseAcc.hslLightness;
        if (dynCol) acc = Qt.hsla(h, Math.min(s, 0.72), isDark ? 0.76 : 0.42, 1.0);
        else if (!isDark && l > 0.48) acc = Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1.0);
        else if (sty.id === "system" && accMode !== "custom") acc = baseAcc;
        else if (isDark && l < 0.35) acc = Qt.hsla(h, s, 0.58, 1.0);

        let bg, card, text, textDim;
        if (useMatugenDark) {
            bg = root._rawBgBase;
            card = root._rawBgCard;
            text = root._rawTextPrimary;
            textDim = root._rawTextSecondary;
        } else if (dynCol) {
            bg = isDark ? Qt.hsla(h, 0.20, 0.075, 1) : Qt.hsla(h, 0.38, 0.965, 1);
            card = isDark ? Qt.hsla(h, 0.22, 0.145, 1) : Qt.hsla(h, 0.34, 0.915, 1);
            text = isDark ? Qt.hsla(h, 0.22, 0.93, 1) : Qt.hsla(h, 0.28, 0.12, 1);
            textDim = isDark ? Qt.hsla(h, 0.12, 0.70, 1) : Qt.hsla(h, 0.14, 0.40, 1);
        } else {
            const pal = isDark ? sty.dark : sty.light;
            bg = Qt.color(pal.bg);
            card = Qt.color(pal.surface);
            text = Qt.color(pal.text);
            textDim = Qt.color(pal.dim);
        }

        const elevated = useMatugenDark
            ? root._rawBgElevated
            : (isDark ? Qt.lighter(card, 1.16) : Qt.darker(card, 1.045));
        const onAccent = root._onColor(acc);
        const trackBg = isDark ? Qt.rgba(1, 1, 1, 0.055) : Qt.rgba(0, 0, 0, 0.052);
        const matrixOff = useMatugenDark ? root._rawMatrixOff : Qt.alpha(text, isDark ? 0.15 : 0.12);
        const border = useMatugenDark ? root._rawBorderDefault : Qt.alpha(text, isDark ? 0.13 : 0.11);
        const borderSubtle = Qt.alpha(text, 0.07);
        const borderActive = Qt.alpha(acc, isDark ? 0.62 : 0.68);
        const specTop = isDark ? Qt.rgba(1, 1, 1, isGlass ? 0.16 : 0.09) : Qt.rgba(1, 1, 1, 0.88);
        const specBottom = isDark ? Qt.rgba(0, 0, 0, 0.42) : Qt.rgba(0, 0, 0, 0.07);

        const rMul = radOvr >= 0 ? radOvr : sty.r;
        const solid = root.uiSolidSurfaces || root.uiPerfMode;
        const alpha = solid ? 1.0 : Math.max(0.12, Math.min(1.0, opOvr >= 0 ? opOvr : sty.op));
        const fontDisplay = root.uiFontOverride !== "" ? root.uiFontOverride : (sty.id === "system" ? root.fontDisplay : sty.font);
        const durMul = mot.mul * aSpd * (root.uiPerfMode ? 0.55 : 1.0);
        const allowAnims = !root.uiPerfMode && !root.uiReduceMotion && durMul > 0.01;
        const radFactor = Math.max(0.38, Math.min(1.25, rMul * 1.15));

        const resolved = {
            hasOverride: ov !== null,
            styleId: sty.id,
            isDark: isDark,
            isManga: isManga,
            isGlass: isGlass,
            selStyle: (!ov && root.uiSelStyle !== "preset") ? root.uiSelStyle : sty.sel,
            iconStyle: (!ov && root.uiIconStyle !== "preset") ? root.uiIconStyle : sty.icon,
            switchStyle: (!ov && root.uiSwitchStyle !== "preset") ? root.uiSwitchStyle : sty.sw,
            bg: bg,
            card: card,
            elevated: elevated,
            trackBg: trackBg,
            text: text,
            textDim: textDim,
            accent: acc,
            onAccent: onAccent,
            matrixOff: matrixOff,
            border: border,
            borderSubtle: borderSubtle,
            borderActive: borderActive,
            specTop: specTop,
            specBottom: specBottom,
            danger: isDark ? "#FB7185" : "#DC2626",
            dangerSolid: isDark ? "#F43F5E" : "#E11D48",
            success: isDark ? "#34D399" : "#15803D",
            successSolid: isDark ? "#22C55E" : "#16A34A",
            warning: isDark ? "#FBBF24" : "#B45309",
            warningSolid: isDark ? "#F59E0B" : "#D97706",
            info: isDark ? "#38BDF8" : "#0284C7",
            rMul: rMul,
            solid: solid,
            alpha: alpha,
            panelAlpha: alpha,
            fontScale: fScale,
            fontDisplay: fontDisplay,
            fontMono: root.fontMono,
            durMul: durMul,
            easeStd: mot.std,
            easeEmph: root.uiPerfMode ? mot.std : mot.emph,
            overshoot: Math.max(0.0, mot.ov * ovMul),
            openScale: mot.openScale,
            openY: mot.openY,
            allowAnims: allowAnims,
            fxEnabled: allowAnims,
            radOuter: Math.max(10, Math.min(24, Math.round(20 * Math.max(0.45, Math.min(1.22, rMul))))),
            radInner: Math.max(2, Math.round(8 * radFactor)),
            rad: function(base) { return Math.max(2, Math.round(base * radFactor)); },
            dur: function(ms) { return (root.uiReduceMotion || durMul <= 0.01) ? 0 : Math.max(16, Math.round(ms * durMul)); },
            fs: function(px) { return Math.max(8, Math.round(px * fScale)); }
        };
        root._resolvedStyleCache[key] = resolved;
        return resolved;
    }

    function openComponentStyle(moduleId: string, title: string): void {
        if (!moduleId || moduleId === "") return;
        root.styleEditorModuleId = moduleId;
        root.styleEditorTitle = (title && title !== "") ? title : moduleId;
        root.styleEditorOpen = true;
    }

    function closeComponentStyle(): void {
        root.flushComponentOverrideSave();
        root.styleEditorOpen = false;
    }

    function _cloneObj(src) {
        const out = {};
        if (src && typeof src === "object") {
            const ks = Object.keys(src);
            for (let i = 0; i < ks.length; i++) out[ks[i]] = src[ks[i]];
        }
        return out;
    }

    function _writeOverridesToDiskNow(): void {
        if (!root._uiCfgLoaded || root.overrideSaveProc.running) {
            root.overrideSaveTimer.restart();
            return;
        }
        if (!root._rawUiCfg || Object.keys(root._rawUiCfg).length === 0) {
            root.overrideSaveTimer.restart();
            return;
        }
        root._hasPendingOverrideSave = false;
        const payload = JSON.stringify(root._rawUiCfg);
        root._lastWrittenUiJson = payload;
        root._lastLoadedUiJson = payload;
        root._selfWriteUntilMs = Date.now() + 650;
        root._pendingOverridePayload = payload;
        root.overrideSaveProc.stdinEnabled = true;
        root.overrideSaveProc.command = [root.settingsHelperPath, "--save-file-stdin", root.uiCfgPath];
        root.overrideSaveProc.running = true;
    }

    function flushComponentOverrideSave(): void {
        if (root._hasPendingOverrideSave || root.overrideSaveTimer.running) {
            root.overrideSaveTimer.stop();
            root._writeOverridesToDiskNow();
        }
    }

    function saveComponentOverride(moduleId: string, patchObj: var): void {
        if (!moduleId || !patchObj || typeof patchObj !== "object") return;
        const nextMap = root._cloneObj(root.componentOverrides);
        const cur = root._cloneObj(nextMap[moduleId]);
        const ks = Object.keys(patchObj);
        for (let i = 0; i < ks.length; i++) {
            const k = ks[i];
            const v = patchObj[k];
            cur[k] = (k === "customAccent" && v !== undefined && v !== null) ? String(v) : v;
        }
        nextMap[moduleId] = cur;
        root.componentOverrides = nextMap;
        const merged = root._cloneObj(root._rawUiCfg);
        merged.componentOverrides = nextMap;
        root._rawUiCfg = merged;
        // Targeted invalidation: ONLY this moduleId recomputes (0 cascade across other modules)
        root._clearStyleCache(moduleId);
        root.componentOverrideChanged(moduleId);
        root._hasPendingOverrideSave = true;
        root.overrideSaveTimer.restart();
    }

    function resetComponentOverride(moduleId: string): void {
        if (!moduleId) return;
        const nextMap = root._cloneObj(root.componentOverrides);
        if (nextMap[moduleId] !== undefined) {
            delete nextMap[moduleId];
            root.componentOverrides = nextMap;
            const merged = root._cloneObj(root._rawUiCfg);
            merged.componentOverrides = nextMap;
            root._rawUiCfg = merged;
            root._clearStyleCache(moduleId);
            root.componentOverrideChanged(moduleId);
            root._hasPendingOverrideSave = true;
            root.overrideSaveTimer.restart();
        }
    }

    property Process overrideSaveProc: Process {
        onStarted: {
            if (root._pendingOverridePayload !== "") {
                write(root._pendingOverridePayload);
                root._pendingOverridePayload = "";
            }
            stdinEnabled = false;
        }
        onExited: {
            root._pendingOverridePayload = "";
            if (root._hasPendingOverrideSave) root.overrideSaveTimer.restart();
        }
    }

    property Timer overrideSaveTimer: Timer {
        interval: 200
        onTriggered: root._writeOverridesToDiskNow()
    }

    // =========================================================================
    // 3. ЧТЕНИЕ ФАЙЛОВ КОНФИГУРАЦИИ (FileView с watchChanges + self-write guard)
    // =========================================================================
    readonly property string colorsPath: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"

    property Timer reloadDebounce: Timer {
        interval: 60
        onTriggered: root.colorsFile.reload()
    }

    property Timer uiCfgDebounce: Timer {
        interval: 45
        onTriggered: root.uiCfgFile.reload()
    }

    property Timer hourSyncTimer: Timer {
        interval: 60000
        repeat: true
        running: {
            const _g = root._globalStyleRev;
            if (root.uiColorMode === "auto") return true;
            const ovs = root.componentOverrides;
            if (ovs && typeof ovs === "object") {
                const ks = Object.keys(ovs);
                for (let i = 0; i < ks.length; i++) {
                    const o = ovs[ks[i]];
                    if (o && o.enabled === true && o.colorMode === "auto") return true;
                }
            }
            return false;
        }
        onTriggered: {
            const h = new Date().getHours();
            if (root._nowHour !== h) {
                root._nowHour = h;
                root._invalidateAllStyles();
            }
        }
    }

    property FileView colorsFile: FileView {
        path: root.colorsPath
        blockLoading: false
        watchChanges: true
        onFileChanged: root.reloadDebounce.restart()
        onLoadFailed: {
            root._colorsLoaded = true;
        }
        onLoaded: {
            let raw = (text() || "").trim();
            if (!raw || raw === root._lastLoadedColorsJson) return;
            root._lastLoadedColorsJson = raw;
            try {
                let c = JSON.parse(raw);
                let changed = false;
                if (c.bgBase && !Qt.colorEqual(root._rawBgBase, c.bgBase)) { root._rawBgBase = c.bgBase; root.bgBase = c.bgBase; changed = true; }
                if (c.bgCard && !Qt.colorEqual(root._rawBgCard, c.bgCard)) { root._rawBgCard = c.bgCard; root.bgCard = c.bgCard; changed = true; }
                if (c.bgElevated && !Qt.colorEqual(root._rawBgElevated, c.bgElevated)) { root._rawBgElevated = c.bgElevated; root.bgElevated = c.bgElevated; changed = true; }
                if (c.borderDefault && !Qt.colorEqual(root._rawBorderDefault, c.borderDefault)) { root._rawBorderDefault = c.borderDefault; root.borderDefault = c.borderDefault; changed = true; }
                if (c.borderActive && !Qt.colorEqual(root.borderActive, c.borderActive)) { root.borderActive = c.borderActive; changed = true; }
                if (c.textPrimary && !Qt.colorEqual(root._rawTextPrimary, c.textPrimary)) { root._rawTextPrimary = c.textPrimary; root.textPrimary = c.textPrimary; changed = true; }
                if (c.textSecondary && !Qt.colorEqual(root._rawTextSecondary, c.textSecondary)) { root._rawTextSecondary = c.textSecondary; root.textSecondary = c.textSecondary; changed = true; }
                if (c.accentPrimary && !Qt.colorEqual(root._rawAccentPrimary, c.accentPrimary)) { root._rawAccentPrimary = c.accentPrimary; root.accentPrimary = c.accentPrimary; changed = true; }
                if (c.matrixOff && !Qt.colorEqual(root._rawMatrixOff, c.matrixOff)) { root._rawMatrixOff = c.matrixOff; root.matrixOff = c.matrixOff; changed = true; }
                root._colorsLoaded = true;
                if (changed) root._invalidateAllStyles();
            } catch (e) {
                console.error("[Theme] Failed to read colors.json:", e);
            }
        }
    }

    property FileView uiCfgFile: FileView {
        path: root.uiCfgPath
        blockLoading: false
        watchChanges: true
        onFileChanged: {
            if (Date.now() < root._selfWriteUntilMs) return;
            root.uiCfgDebounce.restart();
        }
        onLoadFailed: {
            root._uiCfgLoaded = true;
        }
        onLoaded: {
            root._uiCfgLoaded = true;
            let raw = (text() || "").trim();
            if (!raw) return;
            if (raw === root._lastLoadedUiJson || raw === root._lastWrittenUiJson) {
                root._lastLoadedUiJson = raw;
                return;
            }
            root._lastLoadedUiJson = raw;
            try {
                let cfg = JSON.parse(raw);
                root._rawUiCfg = cfg;
                let globalChanged = false;
                function setStr(prop, val) { if (typeof val === "string" && root[prop] !== val) { root[prop] = val; globalChanged = true; } }
                function setNum(prop, val) { if (typeof val === "number" && root[prop] !== val) { root[prop] = val; globalChanged = true; } }
                function setBool(prop, val) { if (typeof val === "boolean" && root[prop] !== val) { root[prop] = val; globalChanged = true; } }

                setStr("uiStylePreset", cfg.stylePreset);
                setStr("uiColorMode", cfg.colorMode);
                setNum("uiAutoDarkFrom", cfg.autoDarkFrom);
                setNum("uiAutoDarkTo", cfg.autoDarkTo);
                setStr("uiAccentMode", cfg.accentMode);
                if (typeof cfg.customAccent === "string" && cfg.customAccent.length > 0 && !Qt.colorEqual(root.uiCustomAccent, cfg.customAccent)) {
                    root.uiCustomAccent = cfg.customAccent;
                    globalChanged = true;
                }
                setBool("uiDynamicColor", cfg.dynamicColor);
                setNum("uiRadiusOverride", cfg.radiusOverride);
                setNum("uiOpacityOverride", cfg.opacityOverride);
                setNum("uiFontScale", cfg.fontScale);
                setStr("uiIconStyleCfg", cfg.iconStyle);
                setStr("uiSelStyleCfg", cfg.selStyle);
                setStr("uiSwitchStyleCfg", cfg.switchStyle);
                setStr("uiFontOverride", cfg.fontOverride);
                setBool("uiSolidSurfaces", cfg.solidSurfaces);
                setStr("uiAnimProfile", cfg.animProfile);
                setNum("uiAnimSpeed", cfg.animSpeed);
                setNum("uiOvershootMul", cfg.overshootMul);
                setBool("uiReduceMotion", cfg.reduceMotion);
                setBool("uiAnimWindow", cfg.animWindow);
                setBool("uiAnimTabs", cfg.animTabs);
                setBool("uiAnimHover", cfg.animHover);
                setStr("uiTabAnimOverride", cfg.tabAnimOverride);
                setBool("uiPerfMode", cfg.perfMode);
                if (typeof cfg.lockStyle === "string" && cfg.lockStyle.length > 0 && root.uiLockStyle !== cfg.lockStyle) {
                    root.uiLockStyle = cfg.lockStyle;
                }
                if (Array.isArray(cfg.hiddenWindowControlsClasses)) root.uiHiddenWindowControlsClasses = cfg.hiddenWindowControlsClasses;

                const prevOvs = (root.componentOverrides && typeof root.componentOverrides === "object") ? root.componentOverrides : ({});
                const nextOvs = (cfg.componentOverrides && typeof cfg.componentOverrides === "object" && !Array.isArray(cfg.componentOverrides))
                    ? cfg.componentOverrides : ({});
                root.componentOverrides = nextOvs;

                if (globalChanged) {
                    root.overridesRev = root.overridesRev + 1;
                    root._invalidateAllStyles();
                } else {
                    const seen = Object.create(null);
                    const pk = Object.keys(prevOvs);
                    for (let i = 0; i < pk.length; i++) seen[pk[i]] = true;
                    const nk = Object.keys(nextOvs);
                    for (let i = 0; i < nk.length; i++) seen[nk[i]] = true;
                    const allIds = Object.keys(seen);
                    for (let i = 0; i < allIds.length; i++) {
                        const mid = allIds[i];
                        if (JSON.stringify(prevOvs[mid] || null) !== JSON.stringify(nextOvs[mid] || null)) {
                            root._clearStyleCache(mid);
                            root.componentOverrideChanged(mid);
                        }
                    }
                }
            } catch (e) {
                console.error("[Theme] Failed to read devx-ui.json:", e);
            }
        }
    }
}
