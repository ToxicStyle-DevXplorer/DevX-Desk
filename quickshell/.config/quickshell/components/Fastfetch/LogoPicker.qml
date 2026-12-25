pragma ComponentBehavior: Bound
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
    readonly property string uiCfgPath: (Quickshell.env("HOME") || "") + "/.config/quickshell/devx-ui.json"
    readonly property string helperBin: (Quickshell.env("HOME") || "") + "/.config/quickshell/scripts/fflogo_helper"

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

    readonly property int nowHour: new Date().getHours()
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

    // O(1) lookup maps (no linear findById scans)
    readonly property var stylePresetMap: ({
        "system":   { id: "system",   name: "DevX System",  accent: "",        r: 1.0,  op: 0.92, card: 1.0,  font: "sans-serif",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, title: 24, dyn: false, dark: null, light: null },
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
        "oneui":   { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, openScale: 0.92, openY: 0 },
        "m3":      { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7,  openScale: 0.86, openY: 0 },
        "coloros": { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  openScale: 0.88, openY: 0 },
        "hyperos": { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  openScale: 0.90, openY: 0 },
        "ios":     { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3,  openScale: 0.96, openY: 40 },
        "fluent":  { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.98, openY: 24 },
        "macos":   { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  openScale: 0.97, openY: 0 },
        "gnome":   { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.95, openY: 0 },
        "kde":     { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 0.96, openY: 0 },
        "playful": { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4,  openScale: 0.70, openY: 0 },
        "minimal": { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 1.0,  openY: 0 },
        "off":     { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  openScale: 1.0,  openY: 0 }
    })

    readonly property var sty: stylePresetMap[stylePreset] || stylePresetMap["oneui"]
    readonly property var mot: animProfileMap[reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile)] || animProfileMap["oneui"]
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? sysAccent
                                       : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color accent: {
        const c = baseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1);
        if (!isDark && l > 0.48) return Qt.hsla(h, Math.min(0.85, Math.max(s, 0.50)), 0.40, 1.0);
        if (sty.id === "system" && accentMode !== "custom") return c;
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
        if (sty.id === "system" || !sty.dark) return { bg: sysBgBase, surface: sysBgCard, text: sysText, dim: sysSubtext };
        return isDark ? sty.dark : sty.light;
    }

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color cOnAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"
    readonly property color cSuccess: "#22c55e"
    readonly property color cGold: "#f59e0b"

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property string fontMono: "JetBrainsMono Nerd Font"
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
    readonly property bool animActive: !perfMode && durMul > 0

    // --- Cached Glass / Alpha Colors (0 per-delegate glass/Qt.alpha calls) ---
    readonly property color cPanelBg: Qt.alpha(cBg, panelAlpha)
    readonly property color cPanelBorder: glass(cText, cardBorderW > 0 ? 0.14 : 0.08)
    readonly property color cGridBg: glass(cSurface, 0.44)
    readonly property color cGridBorder: glass(cText, 0.08)
    readonly property color cCardBg: glass(cSurface, 0.55)
    readonly property color cCardHover: glass(cText, 0.06)
    readonly property color cHighlightBg: glass(accent, 0.16)
    readonly property color cThumbBg: glass(cBg, 0.62)
    readonly property color cBadgeImgBg: glass(cBg, 0.82)
    readonly property color cBadgeIdxBg: glass(cBg, 0.72)
    readonly property color cTermBgMatugen: Qt.alpha(sysBgBase, 0.94)
    readonly property color cTermBorder: glass(accent, 0.32)
    readonly property color cStageInnerDark: Qt.rgba(1, 1, 1, 0.03)
    readonly property color cStageInnerLight: Qt.rgba(0, 0, 0, 0.04)
    readonly property color cAccent15: glass(accent, 0.15)
    readonly property color cAccent16: glass(accent, 0.16)
    readonly property color cAccent18: glass(accent, 0.18)
    readonly property color cAccent20: glass(accent, 0.20)
    readonly property color cAccent22: glass(accent, 0.22)
    readonly property color cAccent25: glass(accent, 0.25)
    readonly property color cAccent35: glass(accent, 0.35)
    readonly property color cAccent45: glass(accent, 0.45)
    readonly property color cAccentScan35: Qt.alpha(accent, 0.35)
    readonly property color cAccentLight: Qt.lighter(accent, 1.08)
    readonly property color cGold22: glass(cGold, 0.22)
    readonly property color cDanger22: glass(cDanger, 0.22)
    readonly property color cPillBg: glass(cSurface, 0.65)
    readonly property color cSearchBg: glass(cSurface, 0.72)
    readonly property color cText06: glass(cText, 0.06)
    readonly property color cText07: glass(cText, 0.07)
    readonly property color cText08: glass(cText, 0.08)
    readonly property color cText10: Qt.alpha(cText, 0.10)
    readonly property color cText16: Qt.alpha(cText, 0.16)

    // --- Cached Radii & Font Sizes ---
    readonly property int rad4: r(4)
    readonly property int rad6: r(6)
    readonly property int rad8: r(8)
    readonly property int rad9: r(9)
    readonly property int rad10: r(10)
    readonly property int rad11: r(11)
    readonly property int rad12: r(12)
    readonly property int rad14: r(14)
    readonly property int rad15: r(15)
    readonly property int rad17: r(17)
    readonly property int rad18: r(18)
    readonly property int rad19: r(19)
    readonly property int rad20: r(20)
    readonly property int rad28: r(28)

    readonly property int fs8: fs(8)
    readonly property int fs9: fs(9)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs13: fs(13)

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
    function formatBytes(b: real): string {
        if (!b || b <= 0) return "—";
        if (b < 1024) return b + " B";
        if (b < 1048576) return (b / 1024).toFixed(1) + " KB";
        return (b / 1048576).toFixed(2) + " MB";
    }
    function applyUiCfg(d: var): void {
        if (!d) return;
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i];
            if (d[k] !== undefined && d[k] !== null && root[k] !== d[k]) {
                root[k] = d[k];
            }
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
        const q = searchQuery.trim().toLowerCase();
        if (filterMode === "all" && q === "" && sortMode === "name") {
            return allLogos;
        }
        const arr = [];
        for (let i = 0; i < allLogos.length; i++) {
            const item = allLogos[i];
            if (filterMode === "anim" && !item.isAnim) continue;
            if (filterMode === "static" && item.isAnim) continue;
            if (q !== "" && item._lowName.indexOf(q) === -1) continue;
            arr.push(item);
        }
        if (sortMode === "newest") {
            arr.sort((a, b) => b.mtime - a.mtime);
        } else if (sortMode === "size") {
            arr.sort((a, b) => b.sizeBytes - a.sizeBytes);
        } else if (arr.length > 1) {
            arr.sort((a, b) => a._lowName < b._lowName ? -1 : (a._lowName > b._lowName ? 1 : 0));
        }
        return arr;
    }

    readonly property var activeItem: {
        if (clipPreviewItem !== null) return clipPreviewItem;
        if (selectedIdx >= 0 && selectedIdx < filteredLogos.length) return filteredLogos[selectedIdx];
        return null;
    }

    readonly property string activeTargetMode: activeItem ? (activeItem.isAnim ? "anim" : "static") : currentMode
    readonly property bool willSwitchMode: activeItem !== null && activeTargetMode !== currentMode

    readonly property string activeDimsText: {
        if (!activeItem) return "—";
        const w = activeItem.isAnim ? logoStage.stageAnimImg.implicitWidth : logoStage.stageStaticImg.implicitWidth;
        const h = activeItem.isAnim ? logoStage.stageAnimImg.implicitHeight : logoStage.stageStaticImg.implicitHeight;
        const dimStr = (w > 0 && h > 0) ? (w + "x" + h + "px · ") : "";
        return dimStr + (activeItem._sizeStr || formatBytes(activeItem.sizeBytes));
    }

    onFilteredLogosChanged: {
        if (pendingSelectPath !== "") {
            for (let i = 0; i < filteredLogos.length; i++) {
                if (filteredLogos[i].path === pendingSelectPath) {
                    selectedIdx = i;
                    pendingSelectPath = "";
                    return;
                }
            }
            pendingSelectPath = "";
        }
        if (selectedIdx >= filteredLogos.length) {
            selectedIdx = Math.max(0, filteredLogos.length - 1);
        }
    }

    onSelectedIdxChanged: {
        clipPreviewItem = null;
        confirmTrash = false;
        triggerStageTransition();
    }

    onWillSwitchModeChanged: {
        if (fxHeavy && willSwitchMode) modePulseAnim.restart();
    }

    function showToast(msg: string, isErr: bool): void {
        toastText = msg;
        toastIsError = Boolean(isErr);
        toastTimer.restart();
    }

    function triggerStageTransition(): void {
        if (!fxHeavy) return;
        stageTransitionAnim.restart();
    }

    function rescanLogos(selectPathAfter: string): void {
        if (selectPathAfter) pendingSelectPath = selectPathAfter;
        scanProc.running = false;
        scanProc.running = true;
    }

    function applyLogo(item: var): void {
        if (!item || applying) return;
        if (clipPreviewItem !== null && item.path === clipPreviewItem.path) {
            saveClipPreviewToLogos(true);
            return;
        }
        applying = true;
        applyProc.targetPath = item.path;
        if (fxHeavy) {
            applyScanAnim.restart();
        } else {
            applyProc.running = true;
        }
    }

    function handleGlobalKey(event: var, fromSearchInput: bool): bool {
        const ctrl = Boolean(event.modifiers & Qt.ControlModifier);
        const shift = Boolean(event.modifiers & Qt.ShiftModifier);
        const alt = Boolean(event.modifiers & Qt.AltModifier);

        if (event.key === Qt.Key_Escape) {
            if (root.confirmTrash) { root.confirmTrash = false; event.accepted = true; return true; }
            if (root.clipPreviewItem !== null) { root.clipPreviewItem = null; event.accepted = true; return true; }
            if (root.searchQuery !== "") { root.searchQuery = ""; event.accepted = true; return true; }
            Qt.quit();
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_F5 || (ctrl && event.key === Qt.Key_R)) {
            root.rescanLogos("");
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_Slash && !fromSearchInput) {
            logoTopBar.searchBox.forceActiveFocus();
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_Tab) {
            root.filterMode = root.filterMode === "all" ? "static" : (root.filterMode === "static" ? "anim" : "all");
            root.selectedIdx = 0;
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_Delete && (!fromSearchInput || logoTopBar.searchBox.text === "")) {
            if (root.activeItem && root.clipPreviewItem === null) {
                if (root.confirmTrash) root.trashSelectedLogo();
                else {
                    root.confirmTrash = true;
                    root.showToast("Press Delete again to confirm Trash", true);
                }
            }
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_S && ctrl) {
            if (root.clipPreviewItem !== null) root.saveClipPreviewToLogos(false);
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_C && ctrl && shift) {
            root.copyPath(false);
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_C && ctrl && alt) {
            root.copyFileUri();
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_B && ctrl && shift) {
            root.copyBase64Uri();
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_F && ctrl && shift) {
            root.copyFastfetchCmd();
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_A && ctrl && shift) {
            root.copyApplyCmd();
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_C && alt) {
            root.copyPath(true);
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_C && ctrl && (!fromSearchInput || logoTopBar.searchBox.selectedText === "")) {
            root.copyImageBinary();
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_V && ctrl && shift) {
            root.previewClipboardLive();
            event.accepted = true;
            return true;
        } else if (event.key === Qt.Key_V && ctrl && (!fromSearchInput || logoTopBar.searchBox.text === "")) {
            root.smartPasteIntoLogos();
            event.accepted = true;
            return true;
        } else if (alt && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            const target = event.key - Qt.Key_1;
            if (target < root.filteredLogos.length) root.selectedIdx = target;
            event.accepted = true;
            return true;
        }
        return false;
    }

    // --- 10 ОПЕРАЦИЙ БУФЕРА ОБМЕНА (через нативный C++20 fflogo_helper) ---
    function copyImageBinary(): void {
        if (!activeItem) return;
        runClipOp([helperBin, "copy-image", activeItem.path]);
    }

    function copyPath(onlyName: bool): void {
        if (!activeItem) return;
        const val = onlyName ? activeItem.name : activeItem.path;
        runClipOp([helperBin, "copy-text", val, "Copied: " + val]);
    }

    function copyFileUri(): void {
        if (!activeItem) return;
        runClipOp([helperBin, "copy-uri", activeItem.path]);
    }

    function copyBase64Uri(): void {
        if (!activeItem) return;
        runClipOp([helperBin, "copy-base64", activeItem.path]);
    }

    function shellQuote(s: string): string {
        return "'" + String(s || "").replace(/'/g, "'\\''") + "'";
    }

    function copyFastfetchCmd(): void {
        if (!activeItem) return;
        const cmd = "fastfetch --logo " + shellQuote(activeItem.path);
        runClipOp([helperBin, "copy-text", cmd, "Copied fastfetch CLI command"]);
    }

    function copyApplyCmd(): void {
        if (!activeItem) return;
        const cmd = shellQuote(root.applyBin) + " " + shellQuote(activeItem.path);
        runClipOp([helperBin, "copy-text", cmd, "Copied fflogo-apply command"]);
    }

    function copyHexColor(hexStr: string): void {
        runClipOp([helperBin, "copy-text", hexStr, "Copied color " + hexStr]);
    }

    function smartPasteIntoLogos(): void {
        pasteProc.previewOnly = false;
        pasteProc.running = false;
        pasteProc.running = true;
    }

    function previewClipboardLive(): void {
        pasteProc.previewOnly = true;
        pasteProc.running = false;
        pasteProc.running = true;
    }

    function saveClipPreviewToLogos(applyAfter: bool): void {
        if (!clipPreviewItem) return;
        saveClipProc.applyAfter = Boolean(applyAfter);
        saveClipProc.srcPath = clipPreviewItem.path;
        saveClipProc.isAnim = Boolean(clipPreviewItem.isAnim);
        saveClipProc.running = false;
        saveClipProc.running = true;
    }

    function trashSelectedLogo(): void {
        if (!activeItem || clipPreviewItem !== null) return;
        trashProc.targetPath = activeItem.path;
        trashProc.running = false;
        trashProc.running = true;
    }

    function runClipOp(cmdArr: var): void {
        clipOpProc.command = cmdArr;
        clipOpProc.running = false;
        clipOpProc.running = true;
    }

    Component.onCompleted: {
        sysInfoProc.running = true;
        scanProc.running = true;
        Qt.callLater(() => { root.animShown = true; });
    }

    Component.onDestruction: {
        sysInfoProc.running = false;
        scanProc.running = false;
        applyProc.running = false;
        clipOpProc.running = false;
        pasteProc.running = false;
        saveClipProc.running = false;
        trashProc.running = false;
        toastTimer.stop();
        stageTransitionAnim.stop();
        modePulseAnim.stop();
        applyScanAnim.stop();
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
                applyProc.running = true;
            }
        }
    }

    Timer {
        id: toastTimer
        interval: 2300
        onTriggered: root.toastText = ""
    }

    // --- ФАЙЛЫ (async blockLoading: false) И ПРОЦЕССЫ ---
    FileView {
        id: uiCfgFile
        path: root.uiCfgPath
        blockLoading: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.applyUiCfg(JSON.parse((text() || "").trim() || "{}")); } catch (e) {}
        }
    }

    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
        blockLoading: false
        onLoaded: {
            try {
                const d = JSON.parse((text() || "").trim() || "{}");
                const c = d.colors || d;
                const bg = c.surface || c.bgBase || c.background;
                if (bg && root.sysBgBase !== bg) root.sysBgBase = bg;
                const card = c.surface_container || c.bgCard;
                if (card && root.sysBgCard !== card) root.sysBgCard = card;
                const acc = c.primary || c.accentPrimary;
                if (acc && root.sysAccent !== acc) root.sysAccent = acc;
                if (c.secondary && root.sysAccent2 !== c.secondary) root.sysAccent2 = c.secondary;
                if (c.tertiary && root.sysAccent3 !== c.tertiary) root.sysAccent3 = c.tertiary;
                if (c.primary_fixed_dim && root.sysAccent4 !== c.primary_fixed_dim) root.sysAccent4 = c.primary_fixed_dim;
                if (c.error && root.sysAccent5 !== c.error) root.sysAccent5 = c.error;
                const tx = c.on_surface || c.textPrimary;
                if (tx && root.sysText !== tx) root.sysText = tx;
                const stx = c.on_surface_variant || c.textSecondary;
                if (stx && root.sysSubtext !== stx) root.sysSubtext = stx;
            } catch (e) {}
        }
    }

    FileView {
        id: modeFile
        path: root.ffDir + "/.mode"
        blockLoading: false
        onLoaded: root.currentMode = (text() || "").trim() || "static"
    }

    Process {
        id: sysInfoProc
        command: [root.helperBin, "sysinfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = (this.text || "").trim().split("\n");
                if (lines.length >= 1 && lines[0]) root.sysOs = lines[0];
                if (lines.length >= 2 && lines[1]) root.sysKernel = lines[1];
                if (lines.length >= 3 && lines[2]) root.sysUserHost = (Quickshell.env("USER") || "devx") + "@" + lines[2];
                if (lines.length >= 4 && lines[3]) root.sysCpu = lines[3];
            }
        }
    }

    Process {
        id: scanProc
        command: [root.helperBin, "scan", root.logosDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (this.text || "").trim();
                if (raw === "") { root.allLogos = []; return; }
                const lines = raw.split("\n");
                const arr = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (line === "") continue;
                    const parts = line.split("\t");
                    const p = parts[0];
                    const sz = parts.length > 1 ? (parseInt(parts[1], 10) || 0) : 0;
                    const mt = parts.length > 2 ? (parseFloat(parts[2]) || 0) : 0;
                    const slash = p.lastIndexOf("/");
                    const name = slash >= 0 ? p.slice(slash + 1) : p;
                    const lowName = name.toLowerCase();
                    const isAnim = lowName.endsWith(".gif");
                    arr.push({
                        path: p,
                        name: name,
                        _lowName: lowName,
                        _fileUrl: "file://" + p.replace(/#/g, "%23"),
                        _sizeStr: root.formatBytes(sz),
                        isAnim: isAnim,
                        sizeBytes: sz,
                        mtime: mt
                    });
                }
                root.allLogos = arr;
            }
        }
    }

    Process {
        id: applyProc
        property string targetPath: ""
        command: [root.applyBin, targetPath, "--no-fetch"]
        onExited: (code) => {
            if (code === 0) {
                Qt.quit();
            } else {
                root.applying = false;
                root.applyScanY = -1.0;
                root.showToast("Apply failed", true);
            }
        }
    }

    Process {
        id: clipOpProc
        stdout: StdioCollector {
            onStreamFinished: {
                const msg = (this.text || "").trim();
                if (msg !== "") root.showToast(msg, false);
            }
        }
        onExited: (code) => {
            if (code !== 0) root.showToast("Clipboard action failed", true);
        }
    }

    Process {
        id: pasteProc
        property bool previewOnly: false
        command: [root.helperBin, "paste", root.logosDir, previewOnly ? "1" : "0"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = (this.text || "").trim();
                if (out.startsWith("SAVED:")) {
                    const p = out.slice(6);
                    root.clipPreviewItem = null;
                    root.showToast("Saved to logos: " + p.split("/").pop(), false);
                    root.rescanLogos(p);
                } else if (out.startsWith("PREVIEW:")) {
                    const p = out.slice(8);
                    const isAnim = p.toLowerCase().endsWith(".gif");
                    root.clipPreviewItem = {
                        path: p,
                        name: "Clipboard Preview",
                        _lowName: "clipboard preview",
                        _fileUrl: "file://" + p.replace(/#/g, "%23"),
                        _sizeStr: "—",
                        isAnim: isAnim,
                        sizeBytes: 0,
                        mtime: Date.now() / 1000
                    };
                    root.triggerStageTransition();
                    root.showToast("Live clipboard preview (Ctrl+S to save)", false);
                } else if (out.startsWith("ERR:")) {
                    root.showToast(out.slice(4), true);
                }
            }
        }
    }

    Process {
        id: saveClipProc
        property string srcPath: ""
        property bool isAnim: false
        property bool applyAfter: false
        command: [root.helperBin, "save-clip", srcPath, root.logosDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const savedPath = (this.text || "").trim();
                if (savedPath !== "") {
                    root.clipPreviewItem = null;
                    if (saveClipProc.applyAfter) {
                        root.applyLogo({ path: savedPath, name: savedPath.split("/").pop(), isAnim: saveClipProc.isAnim });
                    } else {
                        root.showToast("Saved: " + savedPath.split("/").pop(), false);
                        root.rescanLogos(savedPath);
                    }
                }
            }
        }
    }

    Process {
        id: trashProc
        property string targetPath: ""
        command: [root.helperBin, "trash", targetPath]
        onExited: (code) => {
            root.confirmTrash = false;
            if (code === 0) {
                root.showToast("Moved logo to Trash", false);
                root.rescanLogos("");
            } else {
                root.showToast("Failed to move to Trash", true);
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
        color: "transparent"

        // GPU-friendly opacity backdrop (replaces ColorAnimation on PanelWindow.color)
        Rectangle {
            anchors.fill: parent
            color: "#05070d"
            opacity: root.animShown ? 0.65 : 0.0
            visible: opacity > 0.001
            Behavior on opacity { enabled: root.animActive; NumberAnimation { duration: root.dur(200); easing.type: root.easeStd } }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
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
                root.handleGlobalKey(event, false);
            }

            Rectangle {
                id: windowCard
                anchors.fill: parent
                radius: root.rad28
                color: root.cPanelBg
                border.width: 1
                border.color: root.cPanelBorder
                layer.enabled: winOpacityAnim.running || winScaleAnim.running
                layer.smooth: true

                opacity: root.animShown ? 1.0 : 0.0
                scale: ((!root.animWindow || root.animShown) ? 1.0 : root.mot.openScale) * root.applyImpactScale
                transform: Translate {
                    y: (!root.animWindow || root.animShown) ? 0 : root.mot.openY
                    Behavior on y { enabled: root.animActive; NumberAnimation { duration: root.dur(280); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                }
                Behavior on opacity { enabled: root.animActive; NumberAnimation { id: winOpacityAnim; duration: root.dur(200); easing.type: root.easeStd } }
                Behavior on scale {
                    enabled: root.animActive && !applyScanAnim.running
                    NumberAnimation { id: winScaleAnim; duration: root.dur(300); easing.type: root.easeEmph; easing.overshoot: root.overshoot }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(18 * root.densK)
                    spacing: Math.round(14 * root.densK)

                    LogoTopBar_UI {
                        id: logoTopBar
                        host: root
                        gridCols: (logoStage && logoStage.logoGrid) ? Math.max(1, logoStage.logoGrid.cols) : 3
                    }

                    LogoSplitStage_UX { id: logoStage; host: root }
                }

                // Floating Toast
                Rectangle {
                    id: floatingToast
                    visible: opacity > 0.01
                    opacity: root.toastText !== "" ? 1.0 : 0.0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 24
                    width: Math.round(Math.min(parent.width - 80, toastLbl.implicitWidth + 30))
                    height: 34
                    radius: root.rad17
                    color: root.toastIsError ? root.cDanger : root.cSurface
                    border.width: 1.5
                    border.color: root.toastIsError ? "#ffffff" : root.accent
                    z: 60

                    transform: Translate {
                        y: root.toastText !== "" ? 0 : 12
                        Behavior on y { enabled: root.animActive; NumberAnimation { duration: root.dur(180); easing.type: root.easeEmph } }
                    }
                    Behavior on opacity { enabled: root.animActive; NumberAnimation { duration: root.dur(160) } }

                    Text {
                        id: toastLbl
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: root.toastText
                        textFormat: Text.PlainText
                        font.family: root.fontUi
                        font.pixelSize: root.fs11
                        font.bold: true
                        color: root.toastIsError ? "#ffffff" : root.cText
                    }
                }
            }
        }
    }
}
