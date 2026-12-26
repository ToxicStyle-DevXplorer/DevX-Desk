pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../theme"
import "../../services"

Scope {
    id: barRoot

    // =========================================================================
    // СИНХРОНИЗАЦИЯ С ДВИЖКОМ СТИЛЕЙ (~/.config/quickshell/devx-ui.json)
    // =========================================================================
    readonly property string uiCfgPath: (Quickshell.env("HOME") || "") + "/.config/quickshell/devx-ui.json"
    readonly property string clipHelperPath: (Quickshell.env("HOME") || "") + "/.config/quickshell/scripts/bar_clip_helper"
    readonly property var cfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode",
        "customAccent", "dynamicColor", "radiusOverride", "opacityOverride",
        "fontScale", "density", "iconStyle", "selStyle", "switchStyle",
        "fontOverride", "solidSurfaces", "animProfile", "animSpeed",
        "overshootMul", "reduceMotion", "animHover", "perfMode"
    ]

    property string stylePreset: "system"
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
    property bool solidSurfaces: false

    property string animProfile: "auto"
    property real animSpeed: 1.0
    property real overshootMul: 1.0
    property bool reduceMotion: false
    property bool animHover: true
    property bool perfMode: false

    property int nowHour: new Date().getHours()

    // O(1) lookup maps for style & animation presets
    readonly property var stylePresetMap: ({
        "system":   { id: "system",   name: "DevX System",  accent: "",        r: 0.48, op: 0.96, card: 1.0,  font: "sans-serif",             icon: "manga",    sel: "manga",     sw: "manga",  anim: "manga",   border: 1, dyn: false,
                      dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },
                      light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        "oneui":    { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             icon: "circle",   sel: "tint",      sw: "oneui",  anim: "oneui",   border: 0, dyn: false,
                      dark:  { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" },
                      light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        "material": { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            icon: "plain",    sel: "fill",      sw: "m3",     anim: "m3",      border: 0, dyn: true,
                      dark:  { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" },
                      light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        "coloros":  { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              icon: "squircle", sel: "tint",      sw: "oneui",  anim: "coloros", border: 0, dyn: false,
                      dark:  { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" },
                      light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        "hyperos":  { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 icon: "squircle", sel: "fill",      sw: "ios",    anim: "hyperos", border: 0, dyn: false,
                      dark:  { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" },
                      light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        "ios":      { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",         icon: "squircle", sel: "fill",      sw: "ios",    anim: "ios",     border: 1, dyn: false,
                      dark:  { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" },
                      light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        "nothing":  { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   sw: "m3",     anim: "minimal", border: 1, dyn: false,
                      dark:  { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" },
                      light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        "fluent":   { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", sw: "fluent", anim: "fluent",  border: 1, dyn: false,
                      dark:  { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" },
                      light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        "macos":    { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",            icon: "squircle", sel: "fill",      sw: "ios",    anim: "macos",   border: 1, dyn: false,
                      dark:  { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" },
                      light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        "gnome":    { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           icon: "plain",    sel: "tint",      sw: "ios",    anim: "gnome",   border: 0, dyn: false,
                      dark:  { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" },
                      light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        "kde":      { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              icon: "plain",    sel: "fill",      sw: "fluent", anim: "kde",     border: 1, dyn: false,
                      dark:  { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" },
                      light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        "lite":     { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             icon: "square",   sel: "tint",      sw: "fluent", anim: "off",     border: 1, dyn: false,
                      dark:  { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" },
                      light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    })

    readonly property var animProfileMap: ({
        "manga":   { id: "manga",   mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.12 },
        "oneui":   { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15 },
        "m3":      { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.70 },
        "coloros": { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.90 },
        "hyperos": { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.00 },
        "ios":     { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.30 },
        "fluent":  { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.00 },
        "macos":   { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.60 },
        "gnome":   { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.00 },
        "kde":     { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00 },
        "playful": { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.20 },
        "minimal": { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00 },
        "off":     { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.00 }
    })

    function inRange(h: int, from: int, to: int): bool {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }

    function onColor(c: color): color {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.56 ? "#08080a" : "#f5f5f7";
    }

    readonly property var sty: stylePresetMap[stylePreset] || stylePresetMap["system"]
    readonly property string _motKey: reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile)
    readonly property var mot: animProfileMap[_motKey] || animProfileMap["manga"]
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property bool isManga: stylePreset === "system" || iconStyle === "manga" || selStyle === "manga"
    readonly property bool useThemeBase: stylePreset === "system" && isDark && !dynamicColor

    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system"))
                                       ? Theme.accentPrimary
                                       : (accentMode === "custom" ? customAccent : sty.accent)

    readonly property color uiAccent: {
        if (useThemeBase && accentMode !== "custom") return Theme.accentPrimary;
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
        return isDark ? sty.dark : sty.light;
    }

    readonly property color uiBg: useThemeBase ? Theme.bgBase : pal.bg
    readonly property color uiSurface: useThemeBase ? Theme.bgElevated : pal.surface
    readonly property color uiCard: useThemeBase ? Theme.bgCard : (isDark ? Qt.lighter(pal.surface, 1.08) : pal.surface)
    readonly property color uiText: useThemeBase ? Theme.textPrimary : pal.text
    readonly property color uiTextDim: useThemeBase ? Theme.textSecondary : pal.dim
    readonly property color uiOnAccent: useThemeBase ? Theme.bgBase : onColor(uiAccent)
    readonly property color uiBorderActive: useThemeBase ? Theme.borderActive : Qt.alpha(uiAccent, isDark ? 0.55 : 0.65)
    readonly property color uiBorderDefault: useThemeBase ? Theme.borderDefault : Qt.alpha(uiText, isDark ? 0.16 : 0.18)

    // Cached alpha colors shared by BarUp_UI & BarDown_UI
    readonly property color cChromaCyan: Qt.alpha("#05d9e8", 0.88)
    readonly property color cChromaPink: Qt.alpha("#ff2a6d", 0.88)
    readonly property color cInnerBg: Qt.alpha(uiBg, uiPanelAlpha)
    readonly property color cPopupBg: Qt.alpha(uiBg, Math.min(1.0, uiPanelAlpha + 0.03))
    readonly property color cInnerBorder: Qt.alpha(uiText, isDark ? 0.10 : 0.14)
    readonly property color cSlashGlow: Qt.alpha(uiAccent, 0.72)
    readonly property color cSheathWhite: Qt.alpha("#ffffff", 0.42)
    readonly property color cScanAccent: Qt.alpha(uiAccent, 0.75)
    readonly property color cPopupMangaShadow: Qt.alpha(uiAccent, 0.25)
    readonly property color cAccentHoverTint: Qt.alpha(uiAccent, 0.20)

    readonly property real uiRMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property bool uiSolid: solidSurfaces || perfMode
    readonly property real uiPanelAlpha: uiSolid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property string uiFontDisplay: fontOverride !== "" ? fontOverride : (stylePreset === "system" ? Theme.fontDisplay : sty.font)
    readonly property string uiFontMono: Theme.fontMono
    readonly property real uiDurMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int uiEaseStd: mot.std
    readonly property int uiEaseEmph: perfMode ? mot.std : mot.emph
    readonly property real uiOvershoot: Math.max(0.0, mot.ov * overshootMul)
    readonly property bool uiKatanaFx: !perfMode && !reduceMotion && uiDurMul > 0

    // Cached font sizes (avoid repeated uiFs() calls in BarUp_UI & BarDown_UI)
    readonly property int fs6: Math.max(6, Math.round(6 * Math.max(0.85, Math.min(1.25, fontScale))))
    readonly property int fs7: uiFs(7)
    readonly property int fs8: uiFs(8)
    readonly property int fs9: uiFs(9)
    readonly property int fs10: uiFs(10)
    readonly property int fs11: uiFs(11)
    readonly property int fs12: uiFs(12)

    function uiDur(ms: int): int {
        if (perfMode || uiDurMul <= 0) return 1;
        return Math.max(16, Math.round(ms * uiDurMul));
    }

    function uiFs(px: real): int {
        return Math.max(7, Math.round(px * Math.max(0.85, Math.min(1.25, fontScale))));
    }

    function uiRad(px: real): int {
        return Math.max(2, Math.round(px * Math.max(0.25, Math.min(1.4, uiRMul))));
    }

    function applyCfg(d: var): void {
        if (!d) return;
        const ov = (d.componentOverrides && d.componentOverrides["bar"] && d.componentOverrides["bar"].enabled === true)
            ? d.componentOverrides["bar"] : null;
        for (let i = 0; i < cfgKeys.length; i++) {
            const k = cfgKeys[i];
            const v = (ov && ov[k] !== undefined && ov[k] !== null) ? ov[k] : d[k];
            if (v !== undefined && v !== null && barRoot[k] !== v) {
                barRoot[k] = v;
            }
        }
    }

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if ((id === "" || id === "bar") && Theme._rawUiCfg && Object.keys(Theme._rawUiCfg).length > 0) {
                barRoot.applyCfg(Theme._rawUiCfg);
            }
        }
    }

    function reloadStyleConfig(): void {
        cfgFileView.reload();
    }

    IpcHandler {
        target: "bar"
        function reloadStyle(): void { barRoot.reloadStyleConfig(); }
    }

    Timer {
        id: cfgReloadDebounce
        interval: 45
        onTriggered: cfgFileView.reload()
    }

    FileView {
        id: cfgFileView
        path: barRoot.uiCfgPath
        blockLoading: false
        watchChanges: true
        property string _lastUiCfgRaw: ""
        onFileChanged: cfgReloadDebounce.restart()
        onLoaded: {
            const raw = (text() || "").trim();
            if (!raw || raw === _lastUiCfgRaw) return;
            _lastUiCfgRaw = raw;
            try {
                barRoot.applyCfg(JSON.parse(raw));
            } catch (e) {}
        }
    }

    Timer {
        id: hourTimer
        interval: 60000
        running: barRoot.colorMode === "auto"
        repeat: true
        onTriggered: barRoot.nowHour = new Date().getHours()
    }

    // =========================================================================
    // БЫСТРЫЙ ОПРЕДЕЛИТЕЛЬ ИКОНОК ПРИЛОЖЕНИЙ (O(1) exact map + 10 grouped RegExp + bounded cache)
    // =========================================================================
    // Plain JS container inside readonly property: mutations never emit QML notify signals (zero binding loops)
    readonly property var _appIconCache: ({ map: ({}), size: 0 })

    readonly property var appExactMap: ({
        "code": { prio: 10, glyph: "\uf121" }, "code-oss": { prio: 10, glyph: "\uf121" },
        "codium": { prio: 10, glyph: "\uf121" }, "vscodium": { prio: 10, glyph: "\uf121" },
        "cursor": { prio: 10, glyph: "\uf121" }, "zed": { prio: 10, glyph: "\uf121" },
        "dev.zed.zed": { prio: 10, glyph: "\uf121" }, "nvim": { prio: 10, glyph: "\ue62b" },
        "neovim": { prio: 10, glyph: "\ue62b" }, "neovide": { prio: 10, glyph: "\ue62b" },
        "vim": { prio: 10, glyph: "\ue62b" }, "emacs": { prio: 10, glyph: "\ue632" },
        "firefox": { prio: 9, glyph: "\uf269" }, "librewolf": { prio: 9, glyph: "\uf269" },
        "zen": { prio: 9, glyph: "\uf0ac" }, "zen-browser": { prio: 9, glyph: "\uf0ac" },
        "google-chrome": { prio: 9, glyph: "\uf268" }, "chromium": { prio: 9, glyph: "\uf268" },
        "brave-browser": { prio: 9, glyph: "\uf0ac" }, "vivaldi-stable": { prio: 9, glyph: "\uf0ac" },
        "org.telegram.desktop": { prio: 8, glyph: "\uf2c6" }, "telegramdesktop": { prio: 8, glyph: "\uf2c6" },
        "ayugramdesktop": { prio: 8, glyph: "\uf2c6" }, "discord": { prio: 8, glyph: "\uf1ff" },
        "vesktop": { prio: 8, glyph: "\uf1ff" }, "slack": { prio: 8, glyph: "\uf198" },
        "spotify": { prio: 7, glyph: "\uf1bc" }, "mpv": { prio: 7, glyph: "\uf008" },
        "vlc": { prio: 7, glyph: "\uf008" }, "steam": { prio: 6, glyph: "\uf1b6" },
        "blender": { prio: 5, glyph: "\uf1b2" }, "gimp": { prio: 5, glyph: "\uf1fc" },
        "obs": { prio: 5, glyph: "\uf03d" }, "com.obsproject.studio": { prio: 5, glyph: "\uf03d" },
        "obsidian": { prio: 4, glyph: "\uf249" }, "zathura": { prio: 4, glyph: "\uf02d" },
        "thunar": { prio: 3, glyph: "\uf07b" }, "dolphin": { prio: 3, glyph: "\uf07b" },
        "org.kde.dolphin": { prio: 3, glyph: "\uf07b" }, "nautilus": { prio: 3, glyph: "\uf07b" },
        "yazi": { prio: 3, glyph: "\uf07b" }, "pavucontrol": { prio: 2, glyph: "\uf028" },
        "kitty": { prio: 1, glyph: "\uf120" }, "ghostty": { prio: 1, glyph: "\uf120" },
        "com.mitchellh.ghostty": { prio: 1, glyph: "\uf120" }, "alacritty": { prio: 1, glyph: "\uf120" },
        "foot": { prio: 1, glyph: "\uf120" }, "wezterm": { prio: 1, glyph: "\uf120" }
    })

    // Compact fallback rules grouped by priority
    readonly property var appRegexRules: [
        { re: /(neovim|nvim|neovide|\bvim\b|gvim)/, prio: 10, glyph: "\ue62b" },
        { re: /(pycharm)/, prio: 10, glyph: "\ue73c" },
        { re: /(goland)/, prio: 10, glyph: "\ue627" },
        { re: /(rustrover)/, prio: 10, glyph: "\ue7a8" },
        { re: /(webstorm)/, prio: 10, glyph: "\ue74e" },
        { re: /(clion)/, prio: 10, glyph: "\ue61d" },
        { re: /(android-studio)/, prio: 10, glyph: "\uf17b" },
        { re: /(emacs)/, prio: 10, glyph: "\ue632" },
        { re: /(vscodium|codium|\bcode\b|code-oss|visual-studio-code|cursor|\bzed\b|dev\.zed\.zed|sublime|jetbrains|intellij|idea|datagrip|rider|phpstorm|rubymine|qtcreator)/, prio: 10, glyph: "\uf121" },
        { re: /(kate|kwrite|lapce|helix|geany|mousepad|gedit|gnome-text-editor|leafpad|featherpad)/, prio: 10, glyph: "\uf15c" },
        { re: /(postman|insomnia|bruno|hoppscotch)/, prio: 10, glyph: "\uf1d8" },
        { re: /(dbeaver|beekeeper|pgadmin)/, prio: 10, glyph: "\uf1c0" },
        { re: /(gitkraken|sublime_merge|gitahead|gitg|meld|kompare)/, prio: 10, glyph: "\uf1d3" },
        { re: /(firefox|librewolf|floorp|waterfox)/, prio: 9, glyph: "\uf269" },
        { re: /(google-chrome|chromium|thorium|ungoogled-chromium)/, prio: 9, glyph: "\uf268" },
        { re: /(\bzen\b|zen-browser|zen_browser|brave|vivaldi|opera|microsoft-edge|\bedge\b|tor-browser|torbrowser|qutebrowser|epiphany|falkon|midori|nyxt)/, prio: 9, glyph: "\uf0ac" },
        { re: /(telegram|ayugram|kotatogram|64gram)/, prio: 8, glyph: "\uf2c6" },
        { re: /(discord|vesktop|armcord|webcord|dorion)/, prio: 8, glyph: "\uf1ff" },
        { re: /(whatsapp|wasistlos|zapzap)/, prio: 8, glyph: "\uf232" },
        { re: /(slack)/, prio: 8, glyph: "\uf198" },
        { re: /(thunderbird|betterbird|geary|evolution|mailspring|kmail|claws-mail)/, prio: 8, glyph: "\uf0e0" },
        { re: /(signal|element|nheko|fractal|cinny|skype|viber|\bteams\b|teams-for-linux|\bzoom\b|mattermost|rocketchat|zulip|hexchat|weechat)/, prio: 8, glyph: "\uf086" },
        { re: /(spotify)/, prio: 7, glyph: "\uf1bc" },
        { re: /(youtube-music|freetube|pear-desktop)/, prio: 7, glyph: "\uf16a" },
        { re: /(vlc|mpv|celluloid|haruna|smplayer|totem|dragon|clapper|stremio|kodi|plex)/, prio: 7, glyph: "\uf008" },
        { re: /(cider|amberol|rhythmbox|elisa|lollypop|strawberry|clementine|audacious|deadbeef|feishin|tauon|audacity|tenacity|ardour|lmms|reaper|bitwig|calf|carla)/, prio: 7, glyph: "\uf001" },
        { re: /(steam)/, prio: 6, glyph: "\uf1b6" },
        { re: /(prismlauncher|minecraft|modrinth|atlauncher|multimc|lutris|heroic|gamescope|osu|bottles|wine|protontricks|retroarch|duckstation|pcsx2|rpcs3|dolphin-emu|yuzu|ryujinx|ppsspp|citra)/, prio: 6, glyph: "\uf11b" },
        { re: /(blender|freecad|openscad|prusaslicer|orcaslicer|cura)/, prio: 5, glyph: "\uf1b2" },
        { re: /(gimp|inkscape|krita|figma|darktable|rawtherapee|digikam|aseprite|libresprite|pinta|mypaint)/, prio: 5, glyph: "\uf1fc" },
        { re: /(\bobs\b|obsproject|kdenlive|resolve|shotcut|openshot|pitivi|handbrake)/, prio: 5, glyph: "\uf03d" },
        { re: /(loupe|gwenview|\beog\b|swayimg|\bfeh\b|\bimv\b|nomacs|ristretto|viewnior)/, prio: 5, glyph: "\uf03e" },
        { re: /(obsidian|logseq|notion|joplin|anytype|appflowy|trilium|standard-notes|xournalpp|rnote|anki)/, prio: 4, glyph: "\uf249" },
        { re: /(zathura|okular|evince|papers|sioyek|mupdf|qpdfview|calibre|foliate|koreader)/, prio: 4, glyph: "\uf02d" },
        { re: /(libreoffice|soffice|swriter|scalc|simpress|onlyoffice|desktopeditors|wps)/, prio: 4, glyph: "\uf15c" },
        { re: /(thunar|dolphin|nautilus|nemo|pcmanfm|caja|spacefm|doublecmd|krusader|yazi|ranger|\blf\b|\bmc\b|vifm|nnn)/, prio: 3, glyph: "\uf07b" },
        { re: /(file-roller|\bark\b|engrampa|xarchiver|peazip)/, prio: 3, glyph: "\uf1c6" },
        { re: /(keepassxc|1password|gnome-keyring|seahorse|bitwarden)/, prio: 2, glyph: "\uf023" },
        { re: /(qbittorrent|transmission|deluge|fragments|motrix|aria2|nicotine)/, prio: 2, glyph: "\uf019" },
        { re: /(docker|podman)/, prio: 2, glyph: "\uf308" },
        { re: /(virt-manager|virtualbox|vmware|qemu|gnome-boxes)/, prio: 2, glyph: "\uf108" },
        { re: /(btop|htop|missioncenter|gnome-system-monitor|ksysguard|plasma-systemmonitor|resources)/, prio: 2, glyph: "\uf080" },
        { re: /(pavucontrol|easyeffects|helvum|qpwgraph|jamesdsp)/, prio: 2, glyph: "\uf028" },
        { re: /(blueman|overskride)/, prio: 2, glyph: "\uf293" },
        { re: /(nm-connection|nm-applet|iwgtk|wireguard|protonvpn|mullvad|openvpn|wireshark)/, prio: 2, glyph: "\uf1eb" },
        { re: /(gparted|gnome-disks|partitionmanager|baobab|qdirstat|filelight|pamac|bauh|octopi|nwg-look|qt5ct|qt6ct|lxappearance|kvantummanager|timeshift|bleachbit|stacer|grub-customizer)/, prio: 2, glyph: "\uf013" },
        { re: /(ghostty|kitty|alacritty|wezterm|foot|konsole|gnome-terminal|ptyxis|tilix|terminator|xterm|urxvt|\bst\b|st-256color|rio|warp)/, prio: 1, glyph: "\uf120" }
    ]

    function matchAppRule(text: string): var {
        if (!text) return null;
        const exact = appExactMap[text];
        if (exact) return exact;
        for (let i = 0; i < appRegexRules.length; i++) {
            if (appRegexRules[i].re.test(text)) {
                return { prio: appRegexRules[i].prio, glyph: appRegexRules[i].glyph };
            }
        }
        return null;
    }

    function clientInfoForWindow(w: var): var {
        if (!w) return { prio: 0, glyph: "" };
        const ipc = w.lastIpcObject;
        const rawCls = ipc ? (ipc["class"] || ipc.initialClass || w.appId || "") : (w.appId || "");
        const cls = String(rawCls).toLowerCase().trim();
        const rawTitle = w.title || (ipc ? ipc.title : "") || "";
        const title = String(rawTitle).toLowerCase().trim();
        const cacheKey = cls !== "" ? ("c:" + cls) : ("t:" + title);

        const cacheMap = _appIconCache.map;
        const cached = cacheMap[cacheKey];
        if (cached) return cached;

        let res = matchAppRule(cls);
        if (!res && title !== "") res = matchAppRule(title);
        if (!res) res = { prio: 0, glyph: "" };

        if (_appIconCache.size >= 256) {
            _appIconCache.map = ({});
            _appIconCache.size = 0;
        }
        _appIconCache.map[cacheKey] = res;
        _appIconCache.size++;
        return res;
    }

    // =========================================================================
    // ЕДИНЫЙ НАТИВНЫЙ C++20 ДВИЖОК БУФЕРА ОБМЕНА (bar_clip_helper)
    // =========================================================================
    property string clipType: "empty"
    property string lastClipLabel: ""
    property string lastClipTarget: ""
    property int clipSeq: 0
    property string _pendingCopyPayload: ""

    signal clipboardFx(string target, string label, bool heavyImpact)

    Component.onDestruction: {
        hourTimer.stop();
        clipRefreshDelay.stop();
        clipPollTimer.stop();
        if (clipProbeProc.running) clipProbeProc.running = false;
        if (clipCopyProc.running) clipCopyProc.running = false;
        if (clipSmartOpenProc.running) clipSmartOpenProc.running = false;
        if (clipShotProc.running) clipShotProc.running = false;
        if (clipInboxProc.running) clipInboxProc.running = false;
        if (clipWipeProc.running) clipWipeProc.running = false;
    }

    function emitClipFx(target: string, label: string, heavyImpact: bool): void {
        lastClipTarget = target;
        lastClipLabel = label;
        clipSeq++;
        clipboardFx(target, label, !!heavyImpact);
    }

    function refreshClipType(): void {
        if (!clipProbeProc.running) {
            clipProbeProc.running = true;
        }
    }

    Timer {
        id: clipRefreshDelay
        interval: 260
        onTriggered: barRoot.refreshClipType()
    }

    FileView {
        id: clipHistoryWatch
        path: (Quickshell.env("HOME") || "") + "/.local/share/quickshell/clipboard/history.json"
        blockLoading: false
        watchChanges: true
        onFileChanged: barRoot.refreshClipType()
    }

    Timer {
        id: clipPollTimer
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: barRoot.refreshClipType()
    }

    Process {
        id: clipProbeProc
        command: [barRoot.clipHelperPath, "probe"]
        stdout: StdioCollector {
            onStreamFinished: {
                const res = (text || "").trim();
                if (res === "image" || res === "link" || res === "text" || res === "empty") {
                    barRoot.clipType = res;
                }
            }
        }
    }

    Process {
        id: clipCopyProc
        command: [barRoot.clipHelperPath, "copy"]
        stdinEnabled: true
        onStarted: {
            write(barRoot._pendingCopyPayload);
            stdinEnabled = false;
        }
        onExited: {
            stdinEnabled = true;
            clipRefreshDelay.restart();
        }
    }

    Process {
        id: clipSmartOpenProc
    }

    Process {
        id: clipShotProc
        command: [barRoot.clipHelperPath, "shot"]
        onExited: function(exitCode) {
            if (exitCode === 0) {
                barRoot.emitClipFx("up", "SHOT", true);
                clipRefreshDelay.restart();
            }
        }
    }

    Process {
        id: clipInboxProc
        command: [barRoot.clipHelperPath, "inbox"]
        onExited: function(exitCode) {
            if (exitCode === 0) {
                barRoot.emitClipFx("down", "SAVED", false);
            }
        }
    }

    Process {
        id: clipWipeProc
        command: [barRoot.clipHelperPath, "wipe"]
        onExited: {
            barRoot.clipType = "empty";
            barRoot.emitClipFx("down", "WIPE", true);
        }
    }

    function copyTextToClipboard(text: string, target: string, label: string, heavyImpact: bool): void {
        if (!text || text === "") return;
        _pendingCopyPayload = String(text);
        if (clipCopyProc.running) clipCopyProc.running = false;
        clipCopyProc.stdinEnabled = true;
        clipCopyProc.running = true;
        emitClipFx(target, label || "COPY", !!heavyImpact);
    }

    function smartPasteAction(target: string): void {
        if (clipSmartOpenProc.running) clipSmartOpenProc.running = false;
        clipSmartOpenProc.command = [clipHelperPath, "smart-open"];
        clipSmartOpenProc.running = true;
        emitClipFx(target || "up", "OPEN", false);
    }

    function captureRegionToClipboard(): void {
        if (clipShotProc.running) clipShotProc.running = false;
        clipShotProc.running = true;
    }

    function searchPrimarySelection(): void {
        if (clipSmartOpenProc.running) clipSmartOpenProc.running = false;
        clipSmartOpenProc.command = [clipHelperPath, "search-primary"];
        clipSmartOpenProc.running = true;
        emitClipFx("down", "FIND", false);
    }

    function appendClipToInbox(): void {
        if (clipInboxProc.running) clipInboxProc.running = false;
        clipInboxProc.running = true;
    }

    function wipeClipboard(): void {
        if (clipWipeProc.running) clipWipeProc.running = false;
        clipWipeProc.running = true;
    }

    // =========================================================================
    // ИНСТАНСЫ ПАНЕЛИ НА КАЖДЫЙ МОНИТОР
    // =========================================================================
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: barWindow
            required property var modelData
            screen: modelData

            // === ЕДИНЫЙ ИСТОЧНИК ИСТИНЫ ГЕОМЕТРИИ ===
            readonly property int islandWidth: 28
            readonly property int islandMargin: 10
            readonly property int islandHiddenX: -(islandWidth + 16) // -44
            readonly property real islandRadius: (barRoot.radiusOverride >= 0)
                                                 ? Math.min(islandWidth / 2, Math.max(3, Math.round((islandWidth / 2) * Math.min(1.0, barRoot.radiusOverride))))
                                                 : (barRoot.sty.r < 0.40 ? Math.max(4, Math.round((islandWidth / 2) * (barRoot.sty.r / 0.45))) : (islandWidth / 2))

            // Прокси стиля и буфера для BarUp_UI / BarDown_UI
            readonly property var ui: barRoot
            readonly property string clipType: barRoot.clipType

            anchors {
                left: true
                top: true
                bottom: true
            }

            implicitWidth: islandMargin + islandWidth + 8
            exclusiveZone: (SystemState.barVisible && !barWindow.effectiveAutoHide)
                           ? (islandMargin + islandWidth)
                           : 0
            color: "transparent"

            // Ноль фантомных зон: Wayland пропускает клики везде, кроме 2 капсул (+4px край в fullscreen)
            mask: Region {
                Region { item: topIsland }
                Region { item: bottomIsland }
                Region {
                    x: 0
                    y: 0
                    width: barWindow.hasFullscreen ? 4 : 0
                    height: barWindow.height
                }
            }

            property bool appeared: false
            property int lastWsBeforeEmpty: -1

            Component.onCompleted: appearTimer.start()

            Timer {
                id: appearTimer
                interval: 60
                repeat: false
                onTriggered: barWindow.appeared = true
            }

            // --- Мультимониторность и фокус монитора ---
            readonly property bool isFocusedMonitor: (!Hyprland.focusedMonitor || !barWindow.screen || Hyprland.focusedMonitor.name === barWindow.screen.name)

            property int _cachedWsId: 1
            readonly property int rawWsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                                           ? Hyprland.focusedWorkspace.id
                                           : -1
            onRawWsIdChanged: {
                if (rawWsId > 0) _cachedWsId = rawWsId;
            }
            readonly property int activeWsId: rawWsId > 0 ? rawWsId : _cachedWsId

            // --- Единый однопроходный агрегатор wsSnapshot (O(1) чтение для всего бара) ---
            readonly property var wsSnapshot: {
                const counts = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
                const bestPrios = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
                const bestGlyphs = ["", "", "", "", "", "", "", "", "", ""];
                let hasFs = false;
                let maxOcc = 4;

                if (Hyprland.toplevels && Hyprland.toplevels.values) {
                    const wins = Hyprland.toplevels.values;
                    const actWs = barWindow.activeWsId;
                    for (let i = 0; i < wins.length; i++) {
                        const w = wins[i];
                        if (!w || !w.workspace) continue;
                        const wid = w.workspace.id;
                        if (wid === actWs && w.fullscreen && w.fullscreen !== 0) {
                            hasFs = true;
                        }
                        if (wid >= 1 && wid <= 9) {
                            counts[wid]++;
                            if (wid > maxOcc) maxOcc = wid;
                            const info = barRoot.clientInfoForWindow(w);
                            if (info.prio > bestPrios[wid]) {
                                bestPrios[wid] = info.prio;
                                bestGlyphs[wid] = info.glyph;
                            }
                        }
                    }
                }
                if (Hyprland.workspaces && Hyprland.workspaces.values) {
                    const list = Hyprland.workspaces.values;
                    for (let i = 0; i < list.length; i++) {
                        const ws = list[i];
                        if (ws && ws.id > maxOcc && ws.id <= 9) {
                            maxOcc = ws.id;
                        }
                    }
                }
                return {
                    counts: counts,
                    hasFullscreen: hasFs,
                    bestGlyphs: bestGlyphs,
                    maxOccupiedWs: maxOcc
                };
            }

            readonly property bool hasFullscreen: wsSnapshot.hasFullscreen
            readonly property int maxVisibleWs: Math.min(9, Math.max(wsSnapshot.maxOccupiedWs, activeWsId))

            readonly property bool edgeRevealed: edgeHoverHandler.hovered || topIsland.containsPointer || bottomIsland.containsPointer
            readonly property bool effectiveAutoHide: hasFullscreen && !edgeRevealed && !SystemState.osdVisible
            readonly property bool shown: barWindow.appeared && SystemState.barVisible && !effectiveAutoHide

            onShownChanged: {
                if (shown && hasFullscreen) {
                    topIsland.triggerSheathGlint();
                    bottomIsland.triggerSheathGlint();
                }
            }

            function wsHasWindows(wsId: int): bool {
                return (wsId >= 1 && wsId <= 9) ? (wsSnapshot.counts[wsId] > 0) : false;
            }

            function wsWindowCount(wsId: int): int {
                return (wsId >= 1 && wsId <= 9) ? wsSnapshot.counts[wsId] : 0;
            }

            function wsBestGlyph(wsId: int): string {
                return (wsId >= 1 && wsId <= 9) ? wsSnapshot.bestGlyphs[wsId] : "";
            }

            function activeWindowMetadata(): string {
                const ws = barWindow.activeWsId;
                const w = Hyprland.focusedToplevel;
                if (!w) return "[WS " + ws + "] Desktop — Empty";
                const ipc = w.lastIpcObject;
                const cls = ipc ? (ipc["class"] || ipc.initialClass || w.appId || "window") : (w.appId || "window");
                const title = w.title || (ipc ? ipc.title : "") || cls;
                return "[WS " + ws + "] " + cls + " — " + title;
            }

            function toggleEmptyWorkspace(): void {
                if (lastWsBeforeEmpty > 0 && lastWsBeforeEmpty !== activeWsId) {
                    const backWs = lastWsBeforeEmpty;
                    lastWsBeforeEmpty = -1;
                    topIsland.hyprWorkspace(backWs);
                    return;
                }
                let emptyWs = -1;
                for (let i = 1; i <= 9; i++) {
                    if (!wsHasWindows(i) && i !== activeWsId) {
                        emptyWs = i;
                        break;
                    }
                }
                if (emptyWs > 0) {
                    lastWsBeforeEmpty = activeWsId;
                    topIsland.hyprWorkspace(emptyWs);
                }
            }

            // Прокси-методы буфера обмена
            function copyActiveWindowMeta(): void {
                barRoot.copyTextToClipboard(activeWindowMetadata(), "up", "WIN", true);
            }
            function copyWorkspaceList(wsId: int, windowsArr: var): void {
                const pad = wsId < 10 ? ("0" + wsId) : String(wsId);
                if (!windowsArr || windowsArr.length === 0) {
                    barRoot.copyTextToClipboard("WS " + pad + ": empty", "up", "LIST", false);
                    return;
                }
                const names = windowsArr.map(function(w) {
                    return w.appClass + (w.title ? (" (" + w.title + ")") : "");
                });
                barRoot.copyTextToClipboard("WS " + pad + ": " + names.join(", "), "up", "LIST", true);
            }
            function smartPaste(target: string): void { barRoot.smartPasteAction(target); }
            function captureRegion(): void { barRoot.captureRegionToClipboard(); }
            function copySystemSnapshot(): void {
                const vol = SystemState.muted ? "MUTE" : (SystemState.volume + "%");
                const bat = SystemState.hasBattery ? (SystemState.batteryPercent + "% (" + SystemState.batteryStatus + ")") : "AC";
                const net = (SystemState.wifiEnabled ? "WiFi:ON" : "WiFi:OFF") + (SystemState.vpnActive ? "+VPN" : "");
                const snap = "WM: Hyprland | Layout: " + SystemState.layout +
                             " | Vol: " + vol +
                             " | Brt: " + SystemState.brightness + "%" +
                             " | Power: " + SystemState.powerProfile +
                             " | Bat: " + bat +
                             " | Net: " + net;
                barRoot.copyTextToClipboard(snap, "down", "SNAP", true);
            }
            function searchPrimary(): void { barRoot.searchPrimarySelection(); }
            function copyAccentHex(): void {
                barRoot.copyTextToClipboard(barRoot.uiAccent.toString().toUpperCase(), "down", "HEX", false);
            }
            function appendClipInbox(): void { barRoot.appendClipToInbox(); }
            function wipeClipboard(): void { barRoot.wipeClipboard(); }

            Connections {
                target: barRoot
                function onClipboardFx(target, label, heavyImpact) {
                    if (target === "up" || target === "both") {
                        topIsland.triggerClipScan(label, heavyImpact);
                    }
                    if (target === "down" || target === "both") {
                        bottomIsland.triggerClipScan(label, heavyImpact);
                    }
                }
            }

            // 4px полоска-триггер у левого края (активна строго при hasFullscreen)
            Item {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 4
                visible: barWindow.hasFullscreen

                HoverHandler {
                    id: edgeHoverHandler
                    enabled: barWindow.hasFullscreen
                }
            }

            Item {
                id: barContent
                anchors.fill: parent
                readonly property var winRef: barWindow
                readonly property real barFitScale: (height - 28 >= topIsland.height + bottomIsland.height)
                                                    ? 1.0
                                                    : Math.max(0.52, (height - 28) / Math.max(1, topIsland.height + bottomIsland.height))
                opacity: barWindow.isFocusedMonitor ? 1.0 : 0.65
                Behavior on opacity {
                    enabled: !barRoot.perfMode
                    NumberAnimation { duration: barRoot.uiDur(220); easing.type: barRoot.uiEaseStd }
                }

                BarUp_UI {
                    id: topIsland
                    barWindow: barContent.winRef
                    scale: barContent.barFitScale
                    transformOrigin: Item.TopLeft
                }

                BarDown_UI {
                    id: bottomIsland
                    barWindow: barContent.winRef
                    scale: barContent.barFitScale
                    transformOrigin: Item.BottomLeft
                }
            }
        }
    }
}
