pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    // =========================================================================
    // 1. БАЗОВАЯ ПАЛИТРА MATUGEN (colors.json) — ЧИСТАЯ, ДЛЯ ВСЕХ ОКНОВ ПРОЕКТА
    // =========================================================================
    property color bgBase: "#060608"
    property color bgCard: "#0E0E12"
    property color bgElevated: "#17171E"
    property color borderDefault: "#25252E"
    property color borderActive: "#424250"
    property color textPrimary: "#F3F3F6"
    property color textSecondary: "#8B8B98"
    property color accentPrimary: "#E11D48"
    property color matrixOff: "#1E1E26"

    Behavior on bgBase { ColorAnimation { duration: root.animNormal } }
    Behavior on bgCard { ColorAnimation { duration: root.animNormal } }
    Behavior on bgElevated { ColorAnimation { duration: root.animNormal } }
    Behavior on borderDefault { ColorAnimation { duration: root.animNormal } }
    Behavior on borderActive { ColorAnimation { duration: root.animNormal } }
    Behavior on textPrimary { ColorAnimation { duration: root.animNormal } }
    Behavior on textSecondary { ColorAnimation { duration: root.animNormal } }
    Behavior on accentPrimary { ColorAnimation { duration: root.animNormal } }
    Behavior on matrixOff { ColorAnimation { duration: root.animNormal } }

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
        { id: "system",   accent: "",        r: 0.48, op: 0.95, font: "sans-serif",             icon: "manga",    sel: "manga",     sw: "manga",  anim: "manga",   border: 1, dyn: false,
          dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },
          light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        { id: "oneui",    accent: "#3e91ff", r: 1.0,  op: 0.96, font: "SamsungOne",             icon: "circle",   sel: "tint",      sw: "oneui",  anim: "oneui",   border: 0, dyn: false,
          dark:  { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" },
          light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        { id: "material", accent: "#6750a4", r: 1.2,  op: 0.97, font: "Google Sans",            icon: "plain",    sel: "fill",      sw: "m3",     anim: "m3",      border: 0, dyn: true,
          dark:  { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" },
          light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        { id: "coloros",  accent: "#1cb36b", r: 1.1,  op: 0.95, font: "OPPO Sans",              icon: "squircle", sel: "tint",      sw: "oneui",  anim: "coloros", border: 0, dyn: false,
          dark:  { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" },
          light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        { id: "hyperos",  accent: "#3482ff", r: 1.05, op: 0.95, font: "MiSans",                 icon: "squircle", sel: "fill",      sw: "ios",    anim: "hyperos", border: 0, dyn: false,
          dark:  { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" },
          light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        { id: "ios",      accent: "#0a84ff", r: 1.1,  op: 0.80, font: "SF Pro Display",         icon: "squircle", sel: "fill",      sw: "ios",    anim: "ios",     border: 1, dyn: false,
          dark:  { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" },
          light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        { id: "nothing",  accent: "#d71921", r: 0.7,  op: 1.0,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   sw: "m3",     anim: "minimal", border: 1, dyn: false,
          dark:  { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" },
          light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        { id: "fluent",   accent: "#4cc2ff", r: 0.32, op: 0.93, font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", sw: "fluent", anim: "fluent",  border: 1, dyn: false,
          dark:  { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" },
          light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        { id: "macos",    accent: "#0a84ff", r: 0.55, op: 0.86, font: "SF Pro Text",            icon: "squircle", sel: "fill",      sw: "ios",    anim: "macos",   border: 1, dyn: false,
          dark:  { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" },
          light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        { id: "gnome",    accent: "#3584e4", r: 0.55, op: 1.0,  font: "Adwaita Sans",           icon: "plain",    sel: "tint",      sw: "ios",    anim: "gnome",   border: 0, dyn: false,
          dark:  { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" },
          light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        { id: "kde",      accent: "#3daee9", r: 0.25, op: 0.96, font: "Noto Sans",              icon: "plain",    sel: "fill",      sw: "fluent", anim: "kde",     border: 1, dyn: false,
          dark:  { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" },
          light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        { id: "lite",     accent: "#22c55e", r: 0.35, op: 1.0,  font: "sans-serif",             icon: "square",   sel: "tint",      sw: "fluent", anim: "off",     border: 1, dyn: false,
          dark:  { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" },
          light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    ]

    readonly property var _animProfiles: [
        { id: "manga",   mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.08, tab: "slideX",  openScale: 0.96, openY: 0 },
        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.92, openY: 0 },
        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.70, tab: "slideX",  openScale: 0.86, openY: 0 },
        { id: "coloros", mul: 1.20, std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.90, tab: "zoom",    openScale: 0.88, openY: 0 },
        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.00, tab: "slideUp", openScale: 0.90, openY: 0 },
        { id: "ios",     mul: 1.10, std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.30, tab: "slideX",  openScale: 0.96, openY: 40 },
        { id: "fluent",  mul: 0.80, std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.00, tab: "slideUp", openScale: 0.98, openY: 24 },
        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.60, tab: "fade",    openScale: 0.97, openY: 0 },
        { id: "gnome",   mul: 0.90, std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.00, tab: "slideX",  openScale: 0.95, openY: 0 },
        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00, tab: "fade",    openScale: 0.96, openY: 0 },
        { id: "playful", mul: 1.30, std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.40, tab: "zoom",    openScale: 0.70, openY: 0 },
        { id: "minimal", mul: 0.60, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00, tab: "fade",    openScale: 1.00, openY: 0 },
        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.00, tab: "none",    openScale: 1.00, openY: 0 }
    ]

    function _findById(list, id, fallbackIdx) {
        for (let i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
        return list[fallbackIdx];
    }

    function _inRange(h, from, to) {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }

    function _onColor(c) {
        const col = Qt.lighter(c, 1.0);
        return (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.60 ? "#111216" : "#FAFAFC";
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
        if (_uiSty.id === "system" && uiAccentMode !== "custom") {
            return (!uiIsDark && l > 0.68) ? Qt.hsla(h, Math.min(0.85, s + 0.08), 0.50, 1) : c;
        }
        if (!uiIsDark && l > 0.62) return Qt.hsla(h, s, 0.46, 1);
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
    // 3. ЧТЕНИЕ ФАЙЛОВ КОНФИГУРАЦИИ (FileView с watchChanges)
    // =========================================================================
    readonly property string colorsPath: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"

    property Timer reloadDebounce: Timer {
        interval: 60
        onTriggered: root.colorsFile.reload()
    }

    property Timer uiCfgDebounce: Timer {
        interval: 40
        onTriggered: root.uiCfgFile.reload()
    }

    property Timer hourSyncTimer: Timer {
        interval: 60000
        repeat: true
        running: root.uiColorMode === "auto"
        onTriggered: root._nowHour = new Date().getHours()
    }

    property FileView colorsFile: FileView {
        path: root.colorsPath
        watchChanges: true
        onFileChanged: root.reloadDebounce.restart()
        onLoaded: {
            let raw = text();
            if (!raw || raw.trim() === "") return;
            try {
                let c = JSON.parse(raw);
                if (c.bgBase) root.bgBase = c.bgBase;
                if (c.bgCard) root.bgCard = c.bgCard;
                if (c.bgElevated) root.bgElevated = c.bgElevated;
                if (c.borderDefault) root.borderDefault = c.borderDefault;
                if (c.borderActive) root.borderActive = c.borderActive;
                if (c.textPrimary) root.textPrimary = c.textPrimary;
                if (c.textSecondary) root.textSecondary = c.textSecondary;
                if (c.accentPrimary) root.accentPrimary = c.accentPrimary;
                if (c.matrixOff) root.matrixOff = c.matrixOff;
            } catch (e) {
                console.error("[Theme] Failed to read colors.json:", e);
            }
        }
    }

    property FileView uiCfgFile: FileView {
        path: root.uiCfgPath
        watchChanges: true
        onFileChanged: root.uiCfgDebounce.restart()
        onLoaded: {
            let raw = text();
            if (!raw || raw.trim() === "") return;
            try {
                let cfg = JSON.parse(raw);
                if (typeof cfg.stylePreset === "string") root.uiStylePreset = cfg.stylePreset;
                if (typeof cfg.colorMode === "string") root.uiColorMode = cfg.colorMode;
                if (typeof cfg.autoDarkFrom === "number") root.uiAutoDarkFrom = cfg.autoDarkFrom;
                if (typeof cfg.autoDarkTo === "number") root.uiAutoDarkTo = cfg.autoDarkTo;
                if (typeof cfg.accentMode === "string") root.uiAccentMode = cfg.accentMode;
                if (typeof cfg.customAccent === "string" && cfg.customAccent.length > 0) root.uiCustomAccent = cfg.customAccent;
                if (typeof cfg.dynamicColor === "boolean") root.uiDynamicColor = cfg.dynamicColor;
                if (typeof cfg.radiusOverride === "number") root.uiRadiusOverride = cfg.radiusOverride;
                if (typeof cfg.opacityOverride === "number") root.uiOpacityOverride = cfg.opacityOverride;
                if (typeof cfg.fontScale === "number") root.uiFontScale = cfg.fontScale;
                if (typeof cfg.iconStyle === "string") root.uiIconStyleCfg = cfg.iconStyle;
                if (typeof cfg.selStyle === "string") root.uiSelStyleCfg = cfg.selStyle;
                if (typeof cfg.switchStyle === "string") root.uiSwitchStyleCfg = cfg.switchStyle;
                if (typeof cfg.fontOverride === "string") root.uiFontOverride = cfg.fontOverride;
                if (typeof cfg.solidSurfaces === "boolean") root.uiSolidSurfaces = cfg.solidSurfaces;
                if (typeof cfg.animProfile === "string") root.uiAnimProfile = cfg.animProfile;
                if (typeof cfg.animSpeed === "number") root.uiAnimSpeed = cfg.animSpeed;
                if (typeof cfg.overshootMul === "number") root.uiOvershootMul = cfg.overshootMul;
                if (typeof cfg.reduceMotion === "boolean") root.uiReduceMotion = cfg.reduceMotion;
                if (typeof cfg.animWindow === "boolean") root.uiAnimWindow = cfg.animWindow;
                if (typeof cfg.animTabs === "boolean") root.uiAnimTabs = cfg.animTabs;
                if (typeof cfg.animHover === "boolean") root.uiAnimHover = cfg.animHover;
                if (typeof cfg.tabAnimOverride === "string") root.uiTabAnimOverride = cfg.tabAnimOverride;
                if (typeof cfg.perfMode === "boolean") root.uiPerfMode = cfg.perfMode;
                if (typeof cfg.lockStyle === "string" && cfg.lockStyle.length > 0) root.uiLockStyle = cfg.lockStyle;
                if (Array.isArray(cfg.hiddenWindowControlsClasses)) root.uiHiddenWindowControlsClasses = cfg.hiddenWindowControlsClasses;
            } catch (e) {
                console.error("[Theme] Failed to read devx-ui.json:", e);
            }
        }
    }
}
