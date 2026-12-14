import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

PanelWindow {
    id: ovWindow

    property bool instantHide: false
    visible: (SystemState.overviewOpen || container.opacity > 0.01) && !instantHide
    color: "transparent"

    WlrLayershell.namespace: "devx-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: SystemState.overviewOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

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
    property bool animHover: true
    property bool perfMode: false

    property real userOpacityOverride: -1
    property real nowMs: Date.now()
    property bool animShown: false
    property real bootScanProgress: 0.0

    readonly property var uiCfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle",
        "fontOverride", "winScale", "solidSurfaces",
        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animHover", "perfMode"
    ]

    readonly property var stylePresets: [
        { id: "system",   name: "DevX System",  accent: "",        r: 1.0,  op: 0.92, card: 1.0,  font: "sans-serif",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, title: 24, dyn: false, dark: null, light: null },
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
        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, openScale: 0.92, openY: 0 },
        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7,  openScale: 0.86, openY: 0 },
        { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  openScale: 0.88, openY: 0 },
        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  openScale: 0.90, openY: 0 },
        { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3,  openScale: 0.96, openY: 40 },
        { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.98, openY: 24 },
        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  openScale: 0.97, openY: 0 },
        { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.95, openY: 0 },
        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 0.96, openY: 0 },
        { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4,  openScale: 0.70, openY: 0 },
        { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 1.0,  openY: 0 },
        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  openScale: 1.0,  openY: 0 }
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
        if (sty.id === "system" || !sty.dark) return { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary }
        return isDark ? sty.dark : sty.light
    }

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"
    readonly property color cSuccess: "#22c55e"

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : sty.r
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real effectivePanelAlpha: userOpacityOverride >= 0 ? Math.max(0.15, Math.min(1.0, userOpacityOverride)) : panelAlpha
    readonly property real effectiveDimAlpha: userOpacityOverride >= 0
        ? Math.max(0.12, Math.min(0.92, userOpacityOverride * (isDark ? 0.74 : 0.48)))
        : (solid ? 0.85 : (isDark ? 0.68 : 0.42))
    readonly property real densK: density === "compact" ? 0.86 : (density === "comfy" ? 1.14 : 1.0)
    readonly property string iconKind: iconStyle !== "preset" ? iconStyle : sty.icon
    readonly property string selKind: selStyle !== "preset" ? selStyle : sty.sel
    readonly property int cardBorderW: sty.border

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property bool fxHeavy: !perfMode && !reduceMotion
    readonly property bool hoverFx: animHover && fxHeavy && durMul > 0

    // =====================================================================
    // ===  TOKYO METRO LINES & appIconRules (10..1, БЕЗ CJK)  =============
    // =====================================================================
    readonly property var metroLines: ({
        10: { code: "JY", name: "Yamanote",   shortLabel: "Dev",   jp: "DEV // STUDIO",   color: "#80C241", tag: "dev" },
        9:  { code: "G",  name: "Ginza",      shortLabel: "Web",   jp: "WEB // GATE",     color: "#FF9500", tag: "web" },
        8:  { code: "T",  name: "Tozai",      shortLabel: "Chat",  jp: "COMMS // LINK",   color: "#009BBF", tag: "chat" },
        7:  { code: "M",  name: "Marunouchi", shortLabel: "Media", jp: "MEDIA // DECK",   color: "#F62E36", tag: "media" },
        6:  { code: "Z",  name: "Hanzomon",   shortLabel: "Games", jp: "GAMES // ARENA",  color: "#8F76D6", tag: "games" },
        5:  { code: "F",  name: "Fukutoshin", shortLabel: "Art",   jp: "ART // CANVAS",   color: "#FF5E99", tag: "art" },
        4:  { code: "C",  name: "Chiyoda",    shortLabel: "Docs",  jp: "DOCS // ARCHIVE", color: "#00BB85", tag: "docs" },
        3:  { code: "Y",  name: "Yurakucho",  shortLabel: "Files", jp: "FILES // VAULT",  color: "#C1A470", tag: "files" },
        2:  { code: "N",  name: "Namboku",    shortLabel: "Sys",   jp: "SYS // CORE",     color: "#00AC9B", tag: "sys" },
        1:  { code: "S",  name: "Shinjuku",   shortLabel: "Term",  jp: "TERM // SHELL",   color: "#6CBB5A", tag: "term" },
        0:  { code: "EX", name: "Express",    shortLabel: "Other", jp: "STANDBY // IDLE", color: "",        tag: "other" }
    })

    // Команды запуска основных приложений с цепочками fallback
    readonly property string cmdTerminal: "kitty || foot || alacritty || ghostty"
    readonly property string cmdBrowser: "zen-browser || zen || firefox"
    readonly property string cmdFiles: "dolphin || nautilus || thunar"

    readonly property var appIconRules: [
        // --- 10: IDE, редакторы кода и инструменты разработки ---
        { re: /(vscodium|codium)/, prio: 10, glyph: "\uf121" },
        { re: /(\bcode\b|code-oss|visual-studio-code|cursor)/, prio: 10, glyph: "\uf121" },
        { re: /(\bzed\b|dev\.zed\.zed|zeditor)/, prio: 10, glyph: "\uf121" },
        { re: /(neovim|nvim|neovide)/, prio: 10, glyph: "\uf121" },
        { re: /(\bvim\b|gvim)/, prio: 10, glyph: "\uf121" },
        { re: /(emacs)/, prio: 10, glyph: "\uf121" },
        { re: /(sublime_text|sublime)/, prio: 10, glyph: "\uf121" },
        { re: /(pycharm)/, prio: 10, glyph: "\uf121" },
        { re: /(goland)/, prio: 10, glyph: "\uf121" },
        { re: /(rustrover)/, prio: 10, glyph: "\uf121" },
        { re: /(webstorm)/, prio: 10, glyph: "\uf121" },
        { re: /(clion)/, prio: 10, glyph: "\uf121" },
        { re: /(android-studio)/, prio: 10, glyph: "\uf121" },
        { re: /(jetbrains|intellij|idea|datagrip|rider|phpstorm|rubymine)/, prio: 10, glyph: "\uf121" },
        { re: /(qtcreator)/, prio: 10, glyph: "\uf121" },
        { re: /(kate|kwrite)/, prio: 10, glyph: "\uf121" },
        { re: /(lapce|helix)/, prio: 10, glyph: "\uf121" },
        { re: /(geany|mousepad|gedit|gnome-text-editor|leafpad|featherpad)/, prio: 10, glyph: "\uf15c" },
        { re: /(postman|insomnia|bruno|hoppscotch)/, prio: 10, glyph: "\uf1e6" },
        { re: /(dbeaver|beekeeper|pgadmin)/, prio: 10, glyph: "\uf1c0" },
        { re: /(gitkraken|sublime_merge|gitahead|gitg)/, prio: 10, glyph: "\uf1d3" },
        { re: /(meld|kompare)/, prio: 10, glyph: "\uf1d3" },

        // --- 9: Браузеры ---
        { re: /(firefox|librewolf|floorp|waterfox)/, prio: 9, glyph: "\uf269" },
        { re: /(\bzen\b|zen-browser|zen_browser)/, prio: 9, glyph: "\uf0ac" },
        { re: /(google-chrome|chromium|thorium|ungoogled-chromium)/, prio: 9, glyph: "\uf268" },
        { re: /(brave)/, prio: 9, glyph: "\uf0ac" },
        { re: /(vivaldi)/, prio: 9, glyph: "\uf0ac" },
        { re: /(opera)/, prio: 9, glyph: "\uf26a" },
        { re: /(microsoft-edge|\bedge\b)/, prio: 9, glyph: "\uf282" },
        { re: /(tor-browser|torbrowser)/, prio: 9, glyph: "\uf0ac" },
        { re: /(qutebrowser|epiphany|falkon|midori|nyxt)/, prio: 9, glyph: "\uf0ac" },

        // --- 8: Мессенджеры, соцсети и почта ---
        { re: /(telegram|ayugram|kotatogram|64gram)/, prio: 8, glyph: "\uf2c6" },
        { re: /(discord|vesktop|armcord|webcord|dorion)/, prio: 8, glyph: "\uf1d8" },
        { re: /(whatsapp|wasistlos|zapzap)/, prio: 8, glyph: "\uf232" },
        { re: /(slack)/, prio: 8, glyph: "\uf198" },
        { re: /(signal)/, prio: 8, glyph: "\uf075" },
        { re: /(element|nheko|fractal|cinny)/, prio: 8, glyph: "\uf086" },
        { re: /(skype)/, prio: 8, glyph: "\uf17e" },
        { re: /(viber)/, prio: 8, glyph: "\uf095" },
        { re: /(\bteams\b|teams-for-linux)/, prio: 8, glyph: "\uf0c0" },
        { re: /(\bzoom\b)/, prio: 8, glyph: "\uf03d" },
        { re: /(thunderbird|betterbird)/, prio: 8, glyph: "\uf0e0" },
        { re: /(geary|evolution|mailspring|kmail|claws-mail)/, prio: 8, glyph: "\uf0e0" },
        { re: /(mattermost|rocketchat|zulip|hexchat|weechat)/, prio: 8, glyph: "\uf086" },

        // --- 7: Музыка, видео и аудио ---
        { re: /(spotify)/, prio: 7, glyph: "\uf1bc" },
        { re: /(youtube-music|freetube|pear-desktop)/, prio: 7, glyph: "\uf16a" },
        { re: /(vlc)/, prio: 7, glyph: "\uf008" },
        { re: /(mpv)/, prio: 7, glyph: "\uf144" },
        { re: /(celluloid|haruna|smplayer|totem|dragon|clapper)/, prio: 7, glyph: "\uf008" },
        { re: /(stremio|kodi|plex)/, prio: 7, glyph: "\uf26c" },
        { re: /(cider|amberol|rhythmbox|elisa|lollypop|strawberry|clementine|audacious|deadbeef|feishin|tauon)/, prio: 7, glyph: "\uf001" },
        { re: /(audacity|tenacity)/, prio: 7, glyph: "\uf1de" },
        { re: /(ardour|lmms|reaper|bitwig|calf|carla)/, prio: 7, glyph: "\uf1de" },

        // --- 6: Игры и лаунчеры ---
        { re: /(steam)/, prio: 6, glyph: "\uf1b6" },
        { re: /(prismlauncher|minecraft|modrinth|atlauncher|multimc)/, prio: 6, glyph: "\uf1b2" },
        { re: /(lutris|heroic|gamescope|osu)/, prio: 6, glyph: "\uf11b" },
        { re: /(bottles|wine|protontricks)/, prio: 6, glyph: "\uf11b" },
        { re: /(retroarch|duckstation|pcsx2|rpcs3|dolphin-emu|yuzu|ryujinx|ppsspp|citra)/, prio: 6, glyph: "\uf11b" },

        // --- 5: Графика, 3D, видеомонтаж и стриминг ---
        { re: /(blender)/, prio: 5, glyph: "\uf1b2" },
        { re: /(gimp)/, prio: 5, glyph: "\uf1fc" },
        { re: /(inkscape)/, prio: 5, glyph: "\uf1fc" },
        { re: /(krita)/, prio: 5, glyph: "\uf1fc" },
        { re: /(figma)/, prio: 5, glyph: "\uf1fc" },
        { re: /(\bobs\b|obsproject)/, prio: 5, glyph: "\uf03d" },
        { re: /(kdenlive)/, prio: 5, glyph: "\uf008" },
        { re: /(resolve|shotcut|openshot|pitivi|handbrake)/, prio: 5, glyph: "\uf008" },
        { re: /(darktable|rawtherapee|digikam)/, prio: 5, glyph: "\uf030" },
        { re: /(aseprite|libresprite|pinta|mypaint)/, prio: 5, glyph: "\uf1fc" },
        { re: /(freecad|openscad|prusaslicer|orcaslicer|cura)/, prio: 5, glyph: "\uf1b2" },
        { re: /(loupe|gwenview|\beog\b|swayimg|\bfeh\b|\bimv\b|nomacs|ristretto|viewnior)/, prio: 5, glyph: "\uf03e" },

        // --- 4: Заметки, PDF, книги и офис ---
        { re: /(obsidian)/, prio: 4, glyph: "\uf249" },
        { re: /(logseq)/, prio: 4, glyph: "\uf249" },
        { re: /(notion|joplin|anytype|appflowy|trilium|standard-notes|xournalpp|rnote)/, prio: 4, glyph: "\uf249" },
        { re: /(zathura|okular|evince|papers|sioyek|mupdf|qpdfview)/, prio: 4, glyph: "\uf1c1" },
        { re: /(calibre|foliate|koreader)/, prio: 4, glyph: "\uf02d" },
        { re: /(libreoffice-writer|swriter)/, prio: 4, glyph: "\uf1c2" },
        { re: /(libreoffice-calc|scalc)/, prio: 4, glyph: "\uf1c3" },
        { re: /(libreoffice-impress|simpress)/, prio: 4, glyph: "\uf1c4" },
        { re: /(libreoffice|soffice)/, prio: 4, glyph: "\uf15c" },
        { re: /(onlyoffice|desktopeditors|wps)/, prio: 4, glyph: "\uf15c" },
        { re: /(anki)/, prio: 4, glyph: "\uf02d" },

        // --- 3: Файловые менеджеры и архиваторы ---
        { re: /(thunar|dolphin|nautilus|nemo|pcmanfm|caja|spacefm|doublecmd|krusader)/, prio: 3, glyph: "\uf07b" },
        { re: /(yazi|ranger|\blf\b|\bmc\b|vifm|nnn)/, prio: 3, glyph: "\uf07b" },
        { re: /(file-roller|\bark\b|engrampa|xarchiver|peazip)/, prio: 3, glyph: "\uf1c6" },

        // --- 2: Безопасность, торренты, виртуализация и система ---
        { re: /(keepassxc|1password|gnome-keyring|seahorse)/, prio: 2, glyph: "\uf023" },
        { re: /(bitwarden)/, prio: 2, glyph: "\uf023" },
        { re: /(qbittorrent|transmission|deluge|fragments|motrix|aria2|nicotine)/, prio: 2, glyph: "\uf019" },
        { re: /(docker|podman)/, prio: 2, glyph: "\uf233" },
        { re: /(virt-manager|virtualbox|vmware|qemu|gnome-boxes)/, prio: 2, glyph: "\uf108" },
        { re: /(btop|htop|missioncenter|gnome-system-monitor|ksysguard|plasma-systemmonitor|resources)/, prio: 2, glyph: "\uf080" },
        { re: /(pavucontrol|easyeffects|helvum|qpwgraph|jamesdsp)/, prio: 2, glyph: "\uf028" },
        { re: /(blueman|overskride)/, prio: 2, glyph: "\uf293" },
        { re: /(nm-connection|nm-applet|iwgtk)/, prio: 2, glyph: "\uf1eb" },
        { re: /(wireguard|protonvpn|mullvad|openvpn)/, prio: 2, glyph: "\uf023" },
        { re: /(wireshark)/, prio: 2, glyph: "\uf1eb" },
        { re: /(gparted|gnome-disks|partitionmanager|baobab|qdirstat|filelight)/, prio: 2, glyph: "\uf0a0" },
        { re: /(pamac|bauh|octopi)/, prio: 2, glyph: "\uf187" },
        { re: /(nwg-look|qt5ct|qt6ct|lxappearance|kvantummanager)/, prio: 2, glyph: "\uf1fc" },
        { re: /(timeshift|bleachbit|stacer|grub-customizer)/, prio: 2, glyph: "\uf0ad" },

        // --- 1: Терминалы ---
        { re: /(ghostty)/, prio: 1, glyph: "\uf120" },
        { re: /(kitty|alacritty|wezterm|foot|konsole|gnome-terminal|ptyxis|tilix|terminator|xterm|urxvt|\bst\b|st-256color|rio|warp)/, prio: 1, glyph: "\uf120" }
    ]

    function lineMeta(prio) {
        const m = metroLines[prio] || metroLines[0]
        return {
            prio: prio,
            code: m.code,
            name: m.name,
            shortLabel: m.shortLabel,
            jp: m.jp,
            color: m.color !== "" ? m.color : String(ovWindow.accent),
            tag: m.tag
        }
    }

    function matchAppRule(clsLower, titleLower) {
        let best = null
        for (let i = 0; i < appIconRules.length; i++) {
            const rule = appIconRules[i]
            if (rule.re.test(clsLower)) {
                if (!best || rule.prio > best.prio) best = rule
            }
        }
        if (!best && titleLower) {
            for (let i = 0; i < appIconRules.length; i++) {
                const rule = appIconRules[i]
                if (rule.re.test(titleLower)) {
                    if (!best || rule.prio > best.prio) best = rule
                }
            }
        }
        const prio = best ? best.prio : 0
        const lm = lineMeta(prio)
        return {
            prio: prio,
            glyph: (best && best.glyph !== "") ? best.glyph : "\uf2d0",
            lineCode: lm.code,
            lineName: lm.name,
            lineColor: lm.color,
            lineJp: lm.jp,
            lineTag: lm.tag
        }
    }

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
    function iconRadius(sz) {
        if (iconKind === "circle") return sz / 2
        if (iconKind === "squircle") return Math.round(sz * 0.28)
        if (iconKind === "square") return Math.max(3, Math.round(sz * 0.14))
        return 0
    }

    function applyUiCfg(d) {
        if (!d) return
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i]
            if (d[k] !== undefined && d[k] !== null) ovWindow[k] = d[k]
        }
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ HYPRLAND, ТРАНЗИТНЫХ МАРШРУТОВ И SOFT-BODY DRAG  ======
    // =====================================================================
    property var clientsList: []
    property var monitorsMap: ({})
    property var wsWallMap: ({})
    property string defaultWall: ""
    property int thumbRevision: 0

    property string searchQuery: ""
    property int activeLineFilter: -1
    property int selectedWindowIdx: 0
    property int activeWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    property bool quickPeekActive: false
    property real expressPulse: 0.0

    // Состояние перетаскивания (из сетки и из правого списка DEPARTURES)
    property string draggedAddress: ""
    property string draggedAddrClean: ""
    property var draggedClientData: null
    property int dragSourceWsId: -1
    property string dragOrigin: ""          // "grid" | "sidebar"
    property int hoveredWsId: -1
    property string hoveredTargetAddr: ""
    property var hoveredTargetClient: null
    property var transitWaypoints: []       // [1, 5, 9]
    property var pinnedWaypoints: []        // зафиксированные контрольные станции
    property bool transitHoldMode: false    // режим «Транзитной серии» (кнопка TRANSIT)
    property bool ctrlPressedDuringDrag: false
    property bool shiftPressedDuringDrag: false

    // Координаты и мгновенная скорость (vx, vy) для Soft-Body Wobble
    property real dragCursorX: 0
    property real dragCursorY: 0
    property real _prevFrameDragX: 0
    property real _prevFrameDragY: 0
    property real dragVelX: 0
    property real dragVelY: 0

    // Реестр живых плиток winTile для точного дропа окна на окно
    property var tileRegistry: ({})

    property var filteredClients: []
    property var clientsByWs: ({})
    property var indexByAddr: ({})
    property var waylandByAddr: ({})
    property var activeLinePrios: []

    readonly property var currentSelectedClient: (filteredClients.length > 0 && selectedWindowIdx >= 0 && selectedWindowIdx < filteredClients.length)
        ? filteredClients[selectedWindowIdx] : null

    function registerWinTile(addrClean, tileItem) {
        if (!addrClean) return
        tileRegistry[addrClean] = tileItem
    }

    function unregisterWinTile(addrClean, tileItem) {
        if (!addrClean) return
        if (tileRegistry[addrClean] === tileItem) {
            delete tileRegistry[addrClean]
        }
    }

    function isWaypointPinned(wsId) {
        return pinnedWaypoints.indexOf(wsId) !== -1
    }

    function pinCurrentWaypoint() {
        if (draggedAddress === "" || hoveredWsId <= 0) return
        const ws = hoveredWsId
        const nextWp = transitWaypoints.slice()
        if (nextWp.length === 0 || nextWp[nextWp.length - 1] !== ws) {
            nextWp.push(ws)
            transitWaypoints = nextWp
        }
        if (pinnedWaypoints.indexOf(ws) === -1) {
            const nextPin = pinnedWaypoints.slice()
            nextPin.push(ws)
            pinnedWaypoints = nextPin
        }
        transitCanvas.requestPaint()
    }

    function recordTransitWaypoint(wsId) {
        if (wsId <= 0) return
        const wp = transitWaypoints.slice()
        if (wp.length === 0) {
            wp.push(wsId)
            transitWaypoints = wp
            return
        }
        const last = wp[wp.length - 1]
        if (last === wsId) return

        // Если вернулись на предыдущую станцию и последняя не была зафиксирована — откатываем шаг
        if (wp.length >= 2 && wp[wp.length - 2] === wsId && !isWaypointPinned(last)) {
            wp.pop()
            transitWaypoints = wp
            return
        }

        wp.push(wsId)
        if (wp.length > 14) wp.shift()
        transitWaypoints = wp
    }

    function resolveDropTargets(containerX, containerY) {
        if (draggedAddress === "") return
        const pt = container.mapToItem(gridStage, containerX, containerY)
        if (pt.x < 0 || pt.x > gridStage.width || pt.y < 0 || pt.y > gridStage.height) {
            if (hoveredWsId !== -1 || hoveredTargetAddr !== "") {
                hoveredWsId = -1
                hoveredTargetAddr = ""
                hoveredTargetClient = null
                transitCanvas.requestPaint()
            }
            return
        }

        const colGap = 12
        const rowGap = 12
        const cw = (gridStage.width - colGap * 2) / 3
        const ch = (gridStage.height - rowGap * 2) / 3
        const col = Math.max(0, Math.min(2, Math.floor(pt.x / (cw + colGap))))
        const row = Math.max(0, Math.min(2, Math.floor(pt.y / (ch + rowGap))))
        const wsId = row * 3 + col + 1

        if (hoveredWsId !== wsId) {
            hoveredWsId = wsId
            recordTransitWaypoint(wsId)
        }

        // Проверяем пересечение центра перетаскиваемого окна с другими плитками winTile
        let matchedClient = null
        let bestFocusOrder = 999999
        for (let addrKey in tileRegistry) {
            if (addrKey === draggedAddrClean) continue
            const tile = tileRegistry[addrKey]
            if (!tile || !tile.visible || !tile.parent || !tile.modelData) continue
            const topLeft = tile.parent.mapToItem(gridStage, tile.homeX, tile.homeY)
            if (pt.x >= topLeft.x && pt.x <= topLeft.x + tile.width &&
                pt.y >= topLeft.y && pt.y <= topLeft.y + tile.height) {
                const fOrder = (tile.modelData.focusHistoryID !== undefined) ? tile.modelData.focusHistoryID : 0
                if (fOrder <= bestFocusOrder) {
                    bestFocusOrder = fOrder
                    matchedClient = tile.modelData
                }
            }
        }

        const nextTargetAddr = matchedClient ? matchedClient._addrClean : ""
        if (hoveredTargetAddr !== nextTargetAddr) {
            hoveredTargetAddr = nextTargetAddr
            hoveredTargetClient = matchedClient
        }
        transitCanvas.requestPaint()
    }

    function beginDrag(client, sourceWsId, origin, containerX, containerY) {
        if (!client) return
        quickPeekActive = false
        draggedAddress = String(client.address || "")
        draggedAddrClean = String(client._addrClean || "")
        draggedClientData = client
        dragSourceWsId = sourceWsId
        dragOrigin = origin
        dragCursorX = containerX
        dragCursorY = containerY
        _prevFrameDragX = containerX
        _prevFrameDragY = containerY
        dragVelX = 0
        dragVelY = 0
        hoveredWsId = sourceWsId
        hoveredTargetAddr = ""
        hoveredTargetClient = null
        transitWaypoints = sourceWsId > 0 ? [sourceWsId] : []
        pinnedWaypoints = []
        transitCanvas.requestPaint()
    }

    function updateDrag(containerX, containerY, modifiers) {
        if (draggedAddress === "") return
        dragCursorX = containerX
        dragCursorY = containerY
        if (modifiers !== undefined) {
            ctrlPressedDuringDrag = !!(modifiers & Qt.ControlModifier)
            shiftPressedDuringDrag = !!(modifiers & Qt.ShiftModifier)
        }
        resolveDropTargets(containerX, containerY)
    }

    function resetDragState() {
        draggedAddress = ""
        draggedAddrClean = ""
        draggedClientData = null
        dragSourceWsId = -1
        dragOrigin = ""
        hoveredWsId = -1
        hoveredTargetAddr = ""
        hoveredTargetClient = null
        transitWaypoints = []
        pinnedWaypoints = []
        ctrlPressedDuringDrag = false
        shiftPressedDuringDrag = false
        dragVelX = 0
        dragVelY = 0
        transitCanvas.requestPaint()
    }

    function finishDrag(modifiers) {
        if (draggedAddress === "") {
            resetDragState()
            return
        }
        const addr = draggedAddress
        const targetClient = hoveredTargetClient
        const targetWs = hoveredWsId
        const srcWs = dragSourceWsId
        const ctrlHeld = !!(modifiers & Qt.ControlModifier) || ctrlPressedDuringDrag
        const holdSeries = transitHoldMode || !!(modifiers & Qt.ShiftModifier) || shiftPressedDuringDrag

        resetDragState()

        if (targetClient && !holdSeries) {
            // Требование 4: дроп окна непосредственно поверх другого окна -> перенос + раскрытие
            dropWindowOntoWindow(addr, targetClient, ctrlHeld)
        } else if (targetWs > 0 && targetWs !== srcWs) {
            // Перенос на целевую станцию (при TRANSIT HOLD / Shift схема обновляется мгновенно без закрытия)
            moveWindowToWorkspace(addr, targetWs)
        }
    }

    function rebuildWaylandIndex() {
        let map = {}
        let hyprTops = modelToArray(Hyprland.toplevels)
        for (let i = 0; i < hyprTops.length; i++) {
            let ht = hyprTops[i]
            if (!ht || !ht.wayland) continue
            let addr = String(ht.address || "").replace(/^0x/i, "").toLowerCase()
            if (addr !== "") map[addr] = ht.wayland
        }
        waylandByAddr = map
    }

    function matchesSearchTokens(c, q) {
        if (q === "") return true
        const tokens = q.split(/\s+/)
        for (let i = 0; i < tokens.length; i++) {
            const tok = tokens[i]
            if (tok === "") continue
            if (tok.startsWith("@")) {
                const wsNum = parseInt(tok.slice(1))
                if (!isNaN(wsNum) && c._wsId !== wsNum) return false
            } else if (tok.startsWith("#")) {
                const tag = tok.slice(1)
                if (tag !== "" && c._lineTag !== tag && c._lineCode.toLowerCase() !== tag) return false
            } else if (tok === ":float") {
                if (!c.floating) return false
            } else if (tok === ":xwayland") {
                if (!c.xwayland) return false
            } else if (tok === ":pin") {
                if (!c.pinned) return false
            } else if (tok.startsWith(":")) {
                const pidStr = tok.slice(1)
                if (pidStr !== "" && String(c.pid || "").indexOf(pidStr) === -1) return false
            } else {
                if (c._searchText.indexOf(tok) === -1) return false
            }
        }
        return true
    }

    function rebuildFilteredState() {
        const q = searchQuery.trim().toLowerCase()
        const list = []
        const byWs = { 1: [], 2: [], 3: [], 4: [], 5: [], 6: [], 7: [], 8: [], 9: [] }
        const idxMap = {}
        const seenPrios = {}

        for (let i = 0; i < clientsList.length; i++) {
            const c = clientsList[i]
            if (!c) continue
            seenPrios[c._prio] = true
            if (activeLineFilter !== -1 && c._prio !== activeLineFilter) continue
            if (!matchesSearchTokens(c, q)) continue
            const idx = list.length
            list.push(c)
            idxMap[c._addrClean] = idx
            if (byWs[c._wsId]) byWs[c._wsId].push(c)
        }

        const prios = []
        for (let p = 10; p >= 0; p--) {
            if (seenPrios[p]) prios.push(p)
        }
        activeLinePrios = prios
        filteredClients = list
        clientsByWs = byWs
        indexByAddr = idxMap
        if (selectedWindowIdx >= list.length) {
            selectedWindowIdx = Math.max(0, list.length - 1)
        }
        transitCanvas.requestPaint()
    }

    onSearchQueryChanged: rebuildFilteredState()
    onActiveLineFilterChanged: rebuildFilteredState()

    function initOverview() {
        instantHide = false
        nowMs = Date.now()
        searchQuery = ""
        activeLineFilter = -1
        selectedWindowIdx = 0
        resetDragState()
        quickPeekActive = false
        bootScanProgress = 0.0
        uiCfgFile.reload()
        wsWallFile.reload()
        rebuildWaylandIndex()
        refreshHyprState()
        Qt.callLater(() => {
            animShown = true
            if (fxHeavy) bootScanAnim.restart()
            searchInput.forceActiveFocus()
        })
    }

    Component.onCompleted: {
        if (SystemState.overviewOpen) initOverview()
        else uiCfgFile.reload()
    }

    Connections {
        target: SystemState
        function onOverviewOpenChanged() {
            if (SystemState.overviewOpen) {
                ovWindow.initOverview()
            } else {
                ovWindow.animShown = false
                ovWindow.resetDragState()
                ovWindow.quickPeekActive = false
            }
        }
    }

    function luaStr(val) {
        return "'" + String(val).replace(/\\/g, "\\\\").replace(/'/g, "\\'") + "'"
    }

    function hyprWorkspace(wsArg) {
        const arg = luaStr(wsArg)
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local w = d.workspace; " +
            "if type(w) == 'function' or (getmetatable(w) and getmetatable(w).__call) then hl.dispatch(w(" + arg + ")) " +
            "elseif type(w) == 'table' then local fn = w.focus or w['goto'] or w.switch or w.open or w.set; if fn then hl.dispatch(fn(" + arg + ")) end " +
            "elseif d.workspace_focus then hl.dispatch(d.workspace_focus(" + arg + ")) end " +
            "end"
        )
    }

    function hyprFocusWindow(addr, fallbackWs) {
        const arg = luaStr(addr)
        const ws = (fallbackWs && fallbackWs > 0) ? luaStr(fallbackWs) : ""
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.focus then hl.dispatch(win.focus(" + arg + ")) " +
            "elseif d.focuswindow then hl.dispatch(d.focuswindow(" + arg + ")) " +
            (ws !== "" ? "elseif type(d.workspace) == 'function' or (getmetatable(d.workspace) and getmetatable(d.workspace).__call) then hl.dispatch(d.workspace(" + ws + ")) " : "") +
            "end end"
        )
    }

    function hyprCloseWindow(addr) {
        const arg = luaStr(addr)
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.close then hl.dispatch(win.close(" + arg + ")) " +
            "elseif d.closewindow then hl.dispatch(d.closewindow(" + arg + ")) end " +
            "end"
        )
    }

    function closeOverview() {
        quickPeekActive = false
        SystemState.overviewOpen = false
    }

    function refreshHyprState() {
        if (!hyprQueryProc.running) hyprQueryProc.running = true
    }

    function focusClient(client) {
        if (!client) return
        const rawAddr = String(client.address || "")
        const targetWs = client._wsId || -1
        const waylandWin = waylandByAddr[client._addrClean] || null

        ovWindow.instantHide = true
        closeOverview()

        Qt.callLater(() => {
            if (rawAddr !== "") {
                const addr = rawAddr.startsWith("0x") ? rawAddr : ("0x" + rawAddr)
                ovWindow.hyprFocusWindow("address:" + addr, targetWs)
            } else if (targetWs > 0) {
                ovWindow.hyprWorkspace(targetWs)
            }
            if (waylandWin && typeof waylandWin.activate === "function") {
                waylandWin.activate()
            }
        })
    }

    function closeWindow(rawAddr) {
        if (!rawAddr) return
        const addr = String(rawAddr).startsWith("0x") ? String(rawAddr) : ("0x" + String(rawAddr))
        hyprCloseWindow("address:" + addr)
        refreshDelayTimer.restart()
    }

    function forceKillWindow(pid, rawAddr) {
        if (pid && pid > 0) {
            Quickshell.execDetached(["kill", "-9", String(pid)])
            refreshDelayTimer.restart()
        } else if (rawAddr) {
            closeWindow(rawAddr)
        }
    }

    function switchWorkspace(wsId) {
        if (wsId < 1) return
        ovWindow.instantHide = true
        closeOverview()
        Qt.callLater(() => ovWindow.hyprWorkspace(wsId))
    }

    function moveWindowToWorkspace(rawAddr, wsId) {
        if (!rawAddr || wsId < 1) return
        const addr = String(rawAddr).startsWith("0x") ? String(rawAddr) : ("0x" + String(rawAddr))
        const clean = addr.replace(/^0x/i, "").toLowerCase()

        // Мгновенное оптимистичное обновление схемы без задержки
        const nextList = clientsList.slice()
        for (let i = 0; i < nextList.length; i++) {
            if (nextList[i] && nextList[i]._addrClean === clean) {
                nextList[i]._wsId = wsId
                if (nextList[i].workspace) nextList[i].workspace.id = wsId
                break
            }
        }
        clientsList = nextList
        rebuildFilteredState()

        Quickshell.execDetached(["hyprctl", "dispatch", "movetoworkspacesilent", String(wsId) + ",address:" + addr])
        refreshDelayTimer.restart()
    }

    function dropWindowOntoWindow(draggedRawAddr, targetClient, ctrlHeld) {
        if (!draggedRawAddr || !targetClient) return
        const dAddr = String(draggedRawAddr).startsWith("0x") ? String(draggedRawAddr) : ("0x" + String(draggedRawAddr))
        const tAddr = String(targetClient.address || "").startsWith("0x") ? String(targetClient.address) : ("0x" + String(targetClient.address))
        const targetWs = targetClient._wsId || 1
        const waylandWin = waylandByAddr[dAddr.replace(/^0x/i, "").toLowerCase()] || null

        ovWindow.instantHide = true
        closeOverview()

        const cmd = ctrlHeld
            ? ("hyprctl dispatch movetoworkspace '" + String(targetWs) + ",address:" + dAddr + "' && " +
               "hyprctl dispatch focuswindow 'address:" + tAddr + "' && " +
               "hyprctl dispatch focuswindow 'address:" + dAddr + "'")
            : ("hyprctl dispatch movetoworkspace '" + String(targetWs) + ",address:" + dAddr + "' && " +
               "hyprctl dispatch focuswindow 'address:" + dAddr + "' && " +
               "hyprctl dispatch fullscreen 1")

        Qt.callLater(() => {
            Quickshell.execDetached(["sh", "-c", cmd])
            if (waylandWin && typeof waylandWin.activate === "function") {
                waylandWin.activate()
            }
        })
    }

    function dispatchAppOnWorkspace(wsId, cmd) {
        if (!cmd || cmd.trim() === "") return
        const targetWs = (wsId && wsId > 0) ? wsId : ovWindow.activeWsId
        const esc = String(cmd).replace(/'/g, "'\\''")
        Quickshell.execDetached([
            "sh", "-c",
            "hyprctl dispatch exec \"[workspace " + String(targetWs) + " silent] sh -c '" + esc + "'\""
        ])
        refreshDelayTimer.restart()
        postLaunchRefreshTimer.restart()
    }

    function runPrivilegedCmd(cmd) {
        if (!cmd || cmd.trim() === "") return
        const esc = String(cmd).replace(/'/g, "'\\''")
        const runner =
            "if command -v pkexec >/dev/null 2>&1; then " +
            "  pkexec sh -c '" + esc + "' & " +
            "elif [ -n \"$SUDO_ASKPASS\" ] && command -v sudo >/dev/null 2>&1; then " +
            "  sudo -A sh -c '" + esc + "' & " +
            "else " +
            "  for t in \"$TERMINAL\" kitty foot alacritty ghostty; do " +
            "    [ -n \"$t\" ] && command -v \"$t\" >/dev/null 2>&1 || continue; " +
            "    if [ \"$t\" = \"foot\" ]; then exec foot sudo sh -c '" + esc + "'; " +
            "    else exec \"$t\" -e sudo sh -c '" + esc + "'; fi; " +
            "  done; " +
            "fi"
        Quickshell.execDetached(["sh", "-c", runner])
    }

    function swapWorkspaces(wsA, wsB) {
        if (wsA < 1 || wsB < 1 || wsA === wsB) return
        const listA = clientsByWs[wsA] || []
        const listB = clientsByWs[wsB] || []
        for (let i = 0; i < listA.length; i++) {
            const addr = String(listA[i].address).startsWith("0x") ? String(listA[i].address) : ("0x" + String(listA[i].address))
            Quickshell.execDetached(["hyprctl", "dispatch", "movetoworkspacesilent", String(wsB) + ",address:" + addr])
        }
        for (let j = 0; j < listB.length; j++) {
            const addr = String(listB[j].address).startsWith("0x") ? String(listB[j].address) : ("0x" + String(listB[j].address))
            Quickshell.execDetached(["hyprctl", "dispatch", "movetoworkspacesilent", String(wsA) + ",address:" + addr])
        }
        refreshDelayTimer.restart()
    }

    function clearWorkspace(wsId) {
        const list = clientsByWs[wsId] || []
        for (let i = 0; i < list.length; i++) {
            const addr = String(list[i].address).startsWith("0x") ? String(list[i].address) : ("0x" + String(list[i].address))
            hyprCloseWindow("address:" + addr)
        }
        refreshDelayTimer.restart()
    }

    function applyWindowModifier(rawAddr, dispatcher) {
        if (!rawAddr) return
        const addr = String(rawAddr).startsWith("0x") ? String(rawAddr) : ("0x" + String(rawAddr))
        Quickshell.execDetached(["sh", "-c", "hyprctl dispatch focuswindow 'address:" + addr + "' && hyprctl dispatch " + dispatcher])
        refreshDelayTimer.restart()
    }

    function cycleOpacityPreset() {
        if (userOpacityOverride < 0) userOpacityOverride = 0.35
        else if (userOpacityOverride < 0.55) userOpacityOverride = 0.72
        else if (userOpacityOverride < 0.88) userOpacityOverride = 0.96
        else userOpacityOverride = -1
    }

    function isVideoPath(p) {
        return /\.(mp4|mkv|webm|mov|avi|gif)$/i.test(p || "")
    }

    function videoThumbPath(p) {
        let base = (p || "").split("/").pop().replace(/[^a-zA-Z0-9._-]/g, "_")
        return Quickshell.env("HOME") + "/.cache/devx-wall-thumbs/" + base + ".jpg"
    }

    function extractMissingVideoThumbs() {
        let paths = []
        if (isVideoPath(defaultWall)) paths.push(defaultWall)
        for (let k in wsWallMap) {
            let v = wsWallMap[k]
            if (isVideoPath(v) && paths.indexOf(v) === -1) paths.push(v)
        }
        if (paths.length === 0) return

        let thumbDir = Quickshell.env("HOME") + "/.cache/devx-wall-thumbs"
        let cmds = ["mkdir -p '" + thumbDir.replace(/'/g, "'\\''") + "'"]
        for (let vp of paths) {
            let tp = videoThumbPath(vp)
            let escV = vp.replace(/'/g, "'\\''")
            let escT = tp.replace(/'/g, "'\\''")
            cmds.push("[ -s '" + escT + "' ] || ffmpeg -loglevel error -y -ss 00:00:00.1 -i '" + escV + "' -frames:v 1 -q:v 4 '" + escT + "'")
        }
        thumbExtractProc.command = ["sh", "-c", cmds.join(" && ")]
        if (!thumbExtractProc.running) thumbExtractProc.running = true
    }

    function wallForWorkspace(wsId) {
        let rev = thumbRevision
        let p = wsWallMap[String(wsId)] || defaultWall || ""
        if (isVideoPath(p)) p = videoThumbPath(p)
        if (!p) p = Quickshell.env("HOME") + "/.cache/devx-current-wall.img"
        return p.startsWith("file://") ? p : ("file://" + p)
    }

    function modelToArray(m) {
        if (!m) return []
        if (m.values !== undefined) return m.values
        let arr = []
        if (typeof m.count === "number" && typeof m.get === "function") {
            for (let i = 0; i < m.count; i++) arr.push(m.get(i))
        }
        return arr
    }

    // =====================================================================
    // ===  ПРОЦЕССЫ, ТАЙМЕРЫ И ПОКАДРОВЫЙ ТРЕКИНГ СКОРОСТИ WOBBLE  =========
    // =====================================================================
    FileView {
        id: uiCfgFile
        path: ovWindow.uiCfgPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                ovWindow.applyUiCfg(JSON.parse(text().trim() || "{}"))
            } catch (e) {}
        }
    }

    FileView {
        id: wsWallFile
        path: Quickshell.env("HOME") + "/.cache/devx-wall-ws.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                let parsed = JSON.parse(text().trim() || "{}")
                ovWindow.defaultWall = parsed.defaultWall || ""
                ovWindow.wsWallMap = parsed.workspaces || {}
                ovWindow.extractMissingVideoThumbs()
            } catch (e) {}
        }
    }

    Timer {
        id: refreshDelayTimer
        interval: 120
        onTriggered: ovWindow.refreshHyprState()
    }

    Timer {
        id: postLaunchRefreshTimer
        interval: 680
        onTriggered: ovWindow.refreshHyprState()
    }

    // Покадровое вычисление (vx, vy) по дельте координат курсора за кадр
    FrameAnimation {
        id: softBodyFrameAnim
        running: ovWindow.draggedAddress !== "" && ovWindow.fxHeavy
        onTriggered: {
            const dx = ovWindow.dragCursorX - ovWindow._prevFrameDragX
            const dy = ovWindow.dragCursorY - ovWindow._prevFrameDragY
            ovWindow._prevFrameDragX = ovWindow.dragCursorX
            ovWindow._prevFrameDragY = ovWindow.dragCursorY
            ovWindow.dragVelX = dx
            ovWindow.dragVelY = dy
        }
    }

    NumberAnimation {
        id: bootScanAnim
        target: ovWindow
        property: "bootScanProgress"
        from: 0.0
        to: 1.0
        duration: 520
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: expressPulseAnim
        target: ovWindow
        property: "expressPulse"
        from: 0.0
        to: 1.0
        duration: 680
        loops: Animation.Infinite
        running: ovWindow.fxHeavy && ovWindow.draggedAddress !== "" &&
                 (ovWindow.transitWaypoints.length > 1 || (ovWindow.hoveredWsId > 0 && ovWindow.hoveredWsId !== ovWindow.dragSourceWsId))
        onRunningChanged: if (running) transitCanvas.requestPaint()
    }

    onExpressPulseChanged: if (draggedAddress !== "") transitCanvas.requestPaint()

    Process {
        id: thumbExtractProc
        onExited: ovWindow.thumbRevision++
    }

    Process {
        id: hyprQueryProc
        command: ["sh", "-c", "printf '{\"clients\":'; hyprctl -j clients; printf ',\"monitors\":'; hyprctl -j monitors; printf ',\"active\":'; hyprctl -j activeworkspace; printf '}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim() || "{}")
                    const mMap = {}
                    for (let m of (data.monitors || [])) {
                        mMap[m.id] = {
                            x: m.x || 0,
                            y: m.y || 0,
                            w: Math.max(1, m.width || 1920),
                            h: Math.max(1, m.height || 1080)
                        }
                    }
                    ovWindow.monitorsMap = mMap

                    const normalized = []
                    for (let c of (data.clients || [])) {
                        if (!c || !c.mapped || c.hidden || !c.workspace || c.workspace.id <= 0) continue
                        const clsLower = (c.class || "").toLowerCase()
                        const titleLower = (c.title || "").toLowerCase()
                        const wsId = c.workspace.id
                        const rule = ovWindow.matchAppRule(clsLower, titleLower)
                        c._wsId = wsId
                        c._addrClean = String(c.address || "").replace(/^0x/i, "").toLowerCase()
                        c._prio = rule.prio
                        c._glyph = rule.glyph
                        c._accent = rule.lineColor
                        c._lineCode = rule.lineCode
                        c._lineName = rule.lineName
                        c._lineJp = rule.lineJp
                        c._lineTag = rule.lineTag
                        c._searchText = titleLower + "\n" + clsLower + "\nws " + wsId + "\n" + rule.lineCode.toLowerCase() + "\n" + rule.lineTag
                        normalized.push(c)
                    }
                    normalized.sort((a, b) => (a._wsId - b._wsId) || (a.focusHistoryID - b.focusHistoryID))

                    ovWindow.clientsList = normalized
                    if (data.active && data.active.id) {
                        ovWindow.activeWsId = data.active.id
                    }
                    ovWindow.rebuildFilteredState()
                } catch (e) {
                    console.warn("Overview hyprctl parse failed:", e)
                }
            }
        }
    }

    // =====================================================================
    // ===  ФОНОВЫЙ ЗАТЕМНИТЕЛЬ И ГЛАВНОЕ ОКНО BLUEPRINT  ==================
    // =====================================================================
    Rectangle {
        id: backdropDimmer
        anchors.fill: parent
        color: Qt.alpha(ovWindow.cBg, ovWindow.effectiveDimAlpha)
        opacity: ovWindow.animShown ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: ovWindow.animWindow ? ovWindow.dur(200) : 0; easing.type: ovWindow.easeStd } }

        MouseArea {
            anchors.fill: parent
            onClicked: ovWindow.closeOverview()
        }
    }

    FocusScope {
        id: containerBox
        anchors.centerIn: parent
        width: Math.min(parent.width - 56, Math.round(1320 * ovWindow.winScale))
        height: Math.min(parent.height - 72, Math.round(810 * ovWindow.winScale))
        focus: true

        Keys.onReturnPressed: {
            if (ovWindow.currentSelectedClient) ovWindow.focusClient(ovWindow.currentSelectedClient)
        }
        Keys.onEnterPressed: {
            if (ovWindow.currentSelectedClient) ovWindow.focusClient(ovWindow.currentSelectedClient)
        }
        Keys.onEscapePressed: {
            if (ovWindow.draggedAddress !== "") ovWindow.resetDragState()
            else if (ovWindow.quickPeekActive) ovWindow.quickPeekActive = false
            else ovWindow.closeOverview()
        }
        Keys.onPressed: (event) => {
            ovWindow.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
            ovWindow.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)

            if (ovWindow.draggedAddress !== "" && (event.key === Qt.Key_Space || event.key === Qt.Key_T) && !event.isAutoRepeat) {
                ovWindow.pinCurrentWaypoint()
                event.accepted = true
                return
            }

            if (event.key === Qt.Key_Space && !event.isAutoRepeat && !searchInput.activeFocus && ovWindow.currentSelectedClient) {
                ovWindow.quickPeekActive = true
                event.accepted = true
            } else if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F9) {
                ovWindow.switchWorkspace(event.key - Qt.Key_F1 + 1)
                event.accepted = true
            } else if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                ovWindow.switchWorkspace(event.key - Qt.Key_0)
                event.accepted = true
            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_F && ovWindow.currentSelectedClient) {
                ovWindow.applyWindowModifier(ovWindow.currentSelectedClient.address, "togglefloating")
                event.accepted = true
            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_P && ovWindow.currentSelectedClient) {
                ovWindow.applyWindowModifier(ovWindow.currentSelectedClient.address, "pin")
                event.accepted = true
            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_M && ovWindow.currentSelectedClient) {
                ovWindow.applyWindowModifier(ovWindow.currentSelectedClient.address, "fullscreen 1")
                event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_J && ovWindow.filteredClients.length > 0) {
                ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K && ovWindow.filteredClients.length > 0) {
                ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length
                event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_W && ovWindow.currentSelectedClient) {
                ovWindow.forceKillWindow(ovWindow.currentSelectedClient.pid, ovWindow.currentSelectedClient.address)
                event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_W && ovWindow.currentSelectedClient) {
                ovWindow.closeWindow(ovWindow.currentSelectedClient.address)
                event.accepted = true
            }
        }
        Keys.onReleased: (event) => {
            ovWindow.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
            ovWindow.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)

            if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                ovWindow.quickPeekActive = false
                event.accepted = true
            }
        }

        Rectangle {
            id: container
            anchors.fill: parent
            radius: ovWindow.r(30)
            color: Qt.alpha(ovWindow.cBg, ovWindow.effectivePanelAlpha)
            border.width: 1.5
            border.color: ovWindow.glass(ovWindow.accent, 0.22)
            clip: true

            opacity: ovWindow.animShown ? 1.0 : 0.0
            scale: (ovWindow.animShown || !ovWindow.animWindow) ? 1.0 : ovWindow.mot.openScale
            transform: Translate {
                y: (ovWindow.animShown || !ovWindow.animWindow) ? 0 : ovWindow.mot.openY
                Behavior on y { NumberAnimation { duration: ovWindow.animWindow ? ovWindow.dur(380) : 0; easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }
            }
            Behavior on opacity { NumberAnimation { duration: ovWindow.animWindow ? ovWindow.dur(220) : 0; easing.type: ovWindow.easeStd } }
            Behavior on scale { NumberAnimation { duration: ovWindow.animWindow ? ovWindow.dur(340) : 0; easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }

            MouseArea {
                anchors.fill: parent
                onClicked: containerBox.forceActiveFocus()
            }

            // =========================================================
            // ИНЖЕНЕРНАЯ СЕТКА ЧЕРТЕЖА (BlueprintGridCanvas)
            // =========================================================
            Canvas {
                id: blueprintGridCanvas
                anchors.fill: parent
                z: 0

                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Connections {
                    target: ovWindow
                    function onIsDarkChanged() { blueprintGridCanvas.requestPaint() }
                    function onAccentChanged() { blueprintGridCanvas.requestPaint() }
                    function onCTextChanged() { blueprintGridCanvas.requestPaint() }
                }

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    const minor = 24
                    const major = 120
                    const baseCol = ovWindow.cText

                    ctx.lineWidth = 1
                    ctx.strokeStyle = Qt.alpha(baseCol, 0.045)
                    ctx.beginPath()
                    for (let x = 0; x < width; x += minor) {
                        ctx.moveTo(x + 0.5, 0)
                        ctx.lineTo(x + 0.5, height)
                    }
                    for (let y = 0; y < height; y += minor) {
                        ctx.moveTo(0, y + 0.5)
                        ctx.lineTo(width, y + 0.5)
                    }
                    ctx.stroke()

                    ctx.strokeStyle = Qt.alpha(baseCol, 0.09)
                    ctx.beginPath()
                    for (let x2 = 0; x2 < width; x2 += major) {
                        ctx.moveTo(x2 + 0.5, 0)
                        ctx.lineTo(x2 + 0.5, height)
                    }
                    for (let y2 = 0; y2 < height; y2 += major) {
                        ctx.moveTo(0, y2 + 0.5)
                        ctx.lineTo(width, y2 + 0.5)
                    }
                    ctx.stroke()

                    // Угловые перекрестия калибровки (+)
                    ctx.strokeStyle = Qt.alpha(ovWindow.accent, 0.28)
                    ctx.lineWidth = 1.2
                    const pts = [[18, 18], [width - 18, 18], [18, height - 18], [width - 18, height - 18]]
                    for (let i = 0; i < pts.length; i++) {
                        const px = pts[i][0], py = pts[i][1]
                        ctx.beginPath()
                        ctx.moveTo(px - 6, py); ctx.lineTo(px + 6, py)
                        ctx.moveTo(px, py - 6); ctx.lineTo(px, py + 6)
                        ctx.stroke()
                    }
                }
            }

            // Сканирующий луч при открытии
            Rectangle {
                visible: ovWindow.fxHeavy && ovWindow.bootScanProgress > 0.01 && ovWindow.bootScanProgress < 0.99
                x: container.width * ovWindow.bootScanProgress - width / 2
                y: 0
                width: 90
                height: container.height
                z: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.alpha(ovWindow.accent, 0.14) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Инженерные метки по углам чертежа (без CJK)
            Text {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 22
                anchors.bottomMargin: 6
                text: ovWindow.draggedAddress !== ""
                    ? "DRAG: RMB / SPACE / T PIN VIA   ·   SHIFT: HOLD OVERVIEW   ·   CTRL+DROP ON WIN: TILE SPLIT"
                    : "SEC-A1 // GRID 1:100   ·   SPACE: QUICK PEEK   ·   ALT+1..9: JUMP"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 9
                color: ovWindow.draggedAddress !== "" ? "#80C241" : Qt.alpha(ovWindow.cTextDim, 0.65)
                z: 1
            }
            Text {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 22
                anchors.bottomMargin: 6
                text: "YAMANOTE RING // TRANSIT CONTROL"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 9
                font.bold: true
                color: Qt.alpha("#80C241", 0.85)
                z: 1
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                anchors.bottomMargin: 22
                spacing: 12
                z: 3

                // =========================================================
                // ВЕРХНЯЯ ПАНЕЛЬ: ШТАМП + ПОИСК + QUICK LAUNCH + TRANSIT + STYLE
                // =========================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    Layout.rightMargin: 2
                    spacing: 10

                    ColumnLayout {
                        spacing: 1
                        RowLayout {
                            spacing: 8
                            Rectangle {
                                width: 22; height: 22; radius: 11
                                color: "#80C241"
                                Text {
                                    anchors.centerIn: parent
                                    text: "JY"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: "#101114"
                                }
                            }
                            Text {
                                text: "YAMANOTE // OVERVIEW"
                                color: ovWindow.cText
                                font.family: ovWindow.fontUi
                                font.pixelSize: ovWindow.fs(Math.min(21, ovWindow.sty.title))
                                font.bold: true
                            }
                        }
                        Text {
                            text: ovWindow.filteredClients.length + (ovWindow.filteredClients.length === 1 ? " train" : " trains") + " · JY-0" + ovWindow.activeWsId + " · " + ovWindow.sty.name
                            color: ovWindow.cTextDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: ovWindow.fs(10)
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(38 * ovWindow.densK)
                        radius: ovWindow.r(19)
                        color: ovWindow.glass(ovWindow.cSurface, 0.76)
                        border.width: searchInput.activeFocus ? 1.5 : 1
                        border.color: searchInput.activeFocus ? "#80C241" : ovWindow.glass(ovWindow.cText, 0.1)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: "\uf002"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: ovWindow.fs(12)
                                color: searchInput.activeFocus ? "#80C241" : ovWindow.cTextDim
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                text: ovWindow.searchQuery
                                font.family: ovWindow.fontUi
                                font.pixelSize: ovWindow.fs(12)
                                color: ovWindow.cText
                                clip: true
                                selectByMouse: true
                                onTextChanged: ovWindow.searchQuery = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Search windows, @ws, #line (#dev, #web), :float..."
                                    font.family: ovWindow.fontUi
                                    font.pixelSize: ovWindow.fs(11)
                                    color: ovWindow.cTextDim
                                    visible: searchInput.text === ""
                                }

                                Keys.onEscapePressed: {
                                    if (ovWindow.draggedAddress !== "") ovWindow.resetDragState()
                                    else if (ovWindow.searchQuery !== "") ovWindow.searchQuery = ""
                                    else ovWindow.closeOverview()
                                }
                                Keys.onReturnPressed: (event) => {
                                    if (ovWindow.currentSelectedClient) ovWindow.focusClient(ovWindow.currentSelectedClient)
                                    event.accepted = true
                                }
                                Keys.onEnterPressed: (event) => {
                                    if (ovWindow.currentSelectedClient) ovWindow.focusClient(ovWindow.currentSelectedClient)
                                    event.accepted = true
                                }
                                Keys.onDownPressed: {
                                    if (ovWindow.filteredClients.length > 0) ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                }
                                Keys.onUpPressed: {
                                    if (ovWindow.filteredClients.length > 0) ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length
                                }
                                Keys.onRightPressed: (event) => {
                                    if (searchInput.text === "" && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                        event.accepted = true
                                    }
                                }
                                Keys.onLeftPressed: (event) => {
                                    if (searchInput.text === "" && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length
                                        event.accepted = true
                                    }
                                }
                                Keys.onTabPressed: {
                                    if (ovWindow.filteredClients.length > 0) ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                }
                                Keys.onPressed: (event) => {
                                    ovWindow.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
                                    ovWindow.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)

                                    if (ovWindow.draggedAddress !== "" && (event.key === Qt.Key_Space || event.key === Qt.Key_T) && !event.isAutoRepeat) {
                                        ovWindow.pinCurrentWaypoint()
                                        event.accepted = true
                                        return
                                    }
                                    if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && ((event.modifiers & Qt.AltModifier) || searchInput.text === "")) {
                                        ovWindow.switchWorkspace(event.key - Qt.Key_0)
                                        event.accepted = true
                                    } else if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F9) {
                                        ovWindow.switchWorkspace(event.key - Qt.Key_F1 + 1)
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_J && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx + 1) % ovWindow.filteredClients.length
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K && ovWindow.filteredClients.length > 0) {
                                        ovWindow.selectedWindowIdx = (ovWindow.selectedWindowIdx - 1 + ovWindow.filteredClients.length) % ovWindow.filteredClients.length
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_W && ovWindow.currentSelectedClient) {
                                        ovWindow.forceKillWindow(ovWindow.currentSelectedClient.pid, ovWindow.currentSelectedClient.address)
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_W && ovWindow.currentSelectedClient) {
                                        ovWindow.closeWindow(ovWindow.currentSelectedClient.address)
                                        event.accepted = true
                                    }
                                }
                                Keys.onReleased: (event) => {
                                    ovWindow.ctrlPressedDuringDrag = !!(event.modifiers & Qt.ControlModifier)
                                    ovWindow.shiftPressedDuringDrag = !!(event.modifiers & Qt.ShiftModifier)
                                }
                            }

                            Rectangle {
                                visible: ovWindow.searchQuery !== ""
                                width: 20; height: 20; radius: 10
                                color: clrM.containsMouse ? ovWindow.glass(ovWindow.cText, 0.14) : ovWindow.glass(ovWindow.cText, 0.06)
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    color: ovWindow.cTextDim
                                }
                                MouseArea {
                                    id: clrM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ovWindow.searchQuery = ""
                                }
                            }
                        }
                    }

                    // Компактный блок быстрого запуска приложений (+ Term, + Zen, + Dolphin)
                    Rectangle {
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: quickLaunchRow.implicitWidth + 12
                        radius: ovWindow.r(18)
                        color: ovWindow.glass(ovWindow.cSurface, 0.76)
                        border.width: 1
                        border.color: ovWindow.glass(ovWindow.cText, 0.1)

                        Row {
                            id: quickLaunchRow
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: [
                                    { label: "+ Term",    cmd: ovWindow.cmdTerminal, col: "#6CBB5A" },
                                    { label: "+ Zen",     cmd: ovWindow.cmdBrowser,  col: "#FF9500" },
                                    { label: "+ Dolphin", cmd: ovWindow.cmdFiles,    col: "#C1A470" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: qlTxt.implicitWidth + 14
                                    height: 26
                                    radius: 13
                                    color: qlMa.containsMouse ? Qt.alpha(modelData.col, 0.24) : ovWindow.glass(ovWindow.cBg, 0.65)
                                    border.width: 1
                                    border.color: qlMa.containsMouse ? modelData.col : ovWindow.glass(ovWindow.cText, 0.12)
                                    scale: qlMa.pressed ? 0.94 : 1.0
                                    Behavior on scale { NumberAnimation { duration: ovWindow.dur(120) } }

                                    Text {
                                        id: qlTxt
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: qlMa.containsMouse ? modelData.col : ovWindow.cText
                                    }

                                    MouseArea {
                                        id: qlMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ovWindow.dispatchAppOnWorkspace(ovWindow.activeWsId, modelData.cmd)
                                    }
                                }
                            }
                        }
                    }

                    // Кнопка-переключатель «TRANSIT HOLD» (пакетное перекладывание без закрытия Overview)
                    Rectangle {
                        id: transitHoldBtn
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: trHoldRow.implicitWidth + 18
                        radius: ovWindow.r(18)
                        color: ovWindow.transitHoldMode ? Qt.alpha("#80C241", 0.26) : (trHoldMa.containsMouse ? ovWindow.glass(ovWindow.cText, 0.1) : ovWindow.glass(ovWindow.cSurface, 0.76))
                        border.width: ovWindow.transitHoldMode ? 1.5 : 1
                        border.color: ovWindow.transitHoldMode ? "#80C241" : ovWindow.glass(ovWindow.cText, 0.12)
                        scale: trHoldMa.pressed ? 0.95 : 1.0
                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(140) } }

                        Row {
                            id: trHoldRow
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                width: 7; height: 7; radius: 3.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: ovWindow.transitHoldMode ? "#80C241" : ovWindow.cTextDim
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "TRANSIT"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: ovWindow.transitHoldMode ? "#80C241" : ovWindow.cText
                            }
                        }

                        MouseArea {
                            id: trHoldMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ovWindow.transitHoldMode = !ovWindow.transitHoldMode
                        }
                    }

                    // Пилл-слайдер прозрачности фона (15% .. 100%)
                    Rectangle {
                        id: opacityPill
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: 146
                        radius: ovWindow.r(18)
                        color: ovWindow.glass(ovWindow.cSurface, 0.78)
                        border.width: 1
                        border.color: ovWindow.userOpacityOverride >= 0 ? "#80C241" : ovWindow.glass(ovWindow.cText, 0.1)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            spacing: 5

                            Rectangle {
                                width: 20; height: 20; radius: 10
                                color: opIconMa.containsMouse ? Qt.alpha("#80C241", 0.25) : Qt.alpha(ovWindow.cText, 0.08)
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf06e"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    color: ovWindow.userOpacityOverride >= 0 ? "#80C241" : ovWindow.cText
                                }
                                MouseArea {
                                    id: opIconMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ovWindow.cycleOpacityPreset()
                                }
                            }

                            Item {
                                id: opTrack
                                Layout.fillWidth: true
                                height: 20

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 4
                                    radius: 2
                                    color: Qt.alpha(ovWindow.cText, 0.16)

                                    Rectangle {
                                        height: 4
                                        radius: 2
                                        width: Math.max(4, parent.width * ((ovWindow.effectivePanelAlpha - 0.15) / 0.85))
                                        color: "#80C241"
                                    }
                                }

                                Rectangle {
                                    width: 10; height: 10; radius: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * ((ovWindow.effectivePanelAlpha - 0.15) / 0.85)))
                                    color: "#ffffff"
                                    border.width: 2
                                    border.color: "#80C241"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    function updateFromX(mx) {
                                        const ratio = Math.max(0, Math.min(1, mx / width))
                                        ovWindow.userOpacityOverride = Math.round((0.15 + ratio * 0.85) * 100) / 100
                                    }
                                    onPressed: (mouse) => updateFromX(mouse.x)
                                    onPositionChanged: (mouse) => { if (pressed) updateFromX(mouse.x) }
                                }
                            }

                            Text {
                                text: Math.round(ovWindow.effectivePanelAlpha * 100) + "%"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                color: ovWindow.userOpacityOverride >= 0 ? "#80C241" : ovWindow.cTextDim
                                Layout.preferredWidth: 30
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        WheelHandler {
                            onWheel: (event) => {
                                const base = ovWindow.userOpacityOverride >= 0 ? ovWindow.userOpacityOverride : ovWindow.panelAlpha
                                const delta = event.angleDelta.y > 0 ? 0.05 : -0.05
                                ovWindow.userOpacityOverride = Math.max(0.15, Math.min(1.0, Math.round((base + delta) * 100) / 100))
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 36
                        Layout.preferredWidth: stBtnRow.implicitWidth + 18
                        radius: ovWindow.r(18)
                        color: stBtnM.containsMouse ? ovWindow.glass(ovWindow.accent, 0.22) : ovWindow.glass(ovWindow.cSurface, 0.74)
                        scale: stBtnM.pressed ? 0.95 : ((stBtnM.containsMouse && ovWindow.hoverFx) ? 1.03 : 1.0)
                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(180); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }

                        Row {
                            id: stBtnRow
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf1fc"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                color: ovWindow.accent
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Style"
                                font.family: ovWindow.fontUi
                                font.pixelSize: ovWindow.fs(11)
                                font.bold: true
                                color: ovWindow.cText
                            }
                        }

                        MouseArea {
                            id: stBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ovWindow.instantHide = true
                                SystemState.openSettingsTab("appearance")
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: ovWindow.r(18)
                        color: closeMa.containsMouse ? Qt.rgba(0.95, 0.35, 0.45, 0.22) : ovWindow.glass(ovWindow.cSurface, 0.74)
                        scale: closeMa.pressed ? 0.94 : 1.0
                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(160); easing.type: ovWindow.easeEmph } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf00d"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: ovWindow.fs(13)
                            color: closeMa.containsMouse ? ovWindow.cDanger : ovWindow.cText
                        }

                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ovWindow.closeOverview()
                        }
                    }
                }

                // =========================================================
                // ОСНОВНАЯ ОБЛАСТЬ: СХЕМА СТАНЦИЙ + ТАБЛО ОТПРАВЛЕНИЯ
                // =========================================================
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    Item {
                        id: gridStage
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // СЕТЬ МАРШРУТОВ МЕТРО И ТРАНЗИТНАЯ ТРАССА (TransitNetworkCanvas)
                        Canvas {
                            id: transitCanvas
                            anchors.fill: parent
                            z: 0

                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()

                            function stationCenter(wsId) {
                                const col = (wsId - 1) % 3
                                const row = Math.floor((wsId - 1) / 3)
                                const cw = (width - 24) / 3
                                const ch = (height - 24) / 3
                                return {
                                    x: col * (cw + 12) + cw / 2,
                                    y: row * (ch + 12) + ch / 2
                                }
                            }

                            function drawOctilinear(ctx, p1, p2, offset) {
                                const dx = p2.x - p1.x
                                const dy = p2.y - p1.y
                                const sx = dx >= 0 ? 1 : -1
                                const sy = dy >= 0 ? 1 : -1
                                const ax = Math.abs(dx)
                                const ay = Math.abs(dy)
                                const ox = offset * (ay > ax ? 1 : 0.5)
                                const oy = offset * (ax >= ay ? 1 : 0.5)

                                ctx.beginPath()
                                ctx.moveTo(p1.x + ox, p1.y + oy)
                                if (ax > 4 && ay > 4) {
                                    const diag = Math.min(ax, ay) * 0.45
                                    ctx.lineTo(p1.x + ox + sx * diag, p1.y + oy + sy * diag)
                                    ctx.lineTo(p2.x + ox - sx * diag * 0.3, p2.y + oy - sy * diag * 0.3)
                                }
                                ctx.lineTo(p2.x + ox, p2.y + oy)
                                ctx.stroke()
                            }

                            function drawWaypointBadge(ctx, cx, cy, text, isPinned) {
                                ctx.font = "bold 9px 'JetBrainsMono Nerd Font'"
                                const tw = ctx.measureText(text).width
                                const bw = tw + 12
                                const bh = 16
                                const bx = Math.max(4, Math.min(width - bw - 4, cx - bw / 2))
                                const by = Math.max(4, Math.min(height - bh - 4, cy + 12))

                                ctx.fillStyle = isPinned ? "#FF9500" : "#101318"
                                ctx.beginPath()
                                ctx.roundRect(bx, by, bw, bh, 5)
                                ctx.fill()

                                ctx.lineWidth = 1.2
                                ctx.strokeStyle = isPinned ? "#ffffff" : "#80C241"
                                ctx.stroke()

                                ctx.fillStyle = isPinned ? "#101114" : "#80C241"
                                ctx.textAlign = "center"
                                ctx.textBaseline = "middle"
                                ctx.fillText(text, bx + bw / 2, by + bh / 2 + 0.5)
                            }

                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                if (width < 40 || height < 40) return

                                const nodes = []
                                for (let prio = 10; prio >= 1; prio--) {
                                    if (ovWindow.activeLineFilter !== -1 && ovWindow.activeLineFilter !== prio) continue
                                    const wsWithLine = []
                                    for (let ws = 1; ws <= 9; ws++) {
                                        const arr = ovWindow.clientsByWs[ws] || []
                                        let has = false
                                        for (let k = 0; k < arr.length; k++) {
                                            if (arr[k]._prio === prio) { has = true; break }
                                        }
                                        if (has) wsWithLine.push(ws)
                                    }
                                    if (wsWithLine.length < 2) continue
                                    const lm = ovWindow.lineMeta(prio)
                                    const offset = (prio - 5) * 3.5
                                    ctx.strokeStyle = Qt.alpha(lm.color, 0.72)
                                    ctx.lineWidth = 3.2
                                    ctx.lineCap = "round"
                                    ctx.lineJoin = "round"
                                    for (let i = 0; i < wsWithLine.length - 1; i++) {
                                        const a = stationCenter(wsWithLine[i])
                                        const b = stationCenter(wsWithLine[i + 1])
                                        drawOctilinear(ctx, a, b, offset)
                                        nodes.push({ pt: a, ox: offset, oy: offset, color: lm.color })
                                        nodes.push({ pt: b, ox: offset, oy: offset, color: lm.color })
                                    }
                                }

                                // Пересадочные узлы
                                for (let n = 0; n < nodes.length; n++) {
                                    const nd = nodes[n]
                                    const nx = nd.pt.x + (Math.abs(nd.ox) > 0 ? nd.ox * 0.5 : 0)
                                    const ny = nd.pt.y + (Math.abs(nd.oy) > 0 ? nd.oy * 0.5 : 0)
                                    ctx.beginPath()
                                    ctx.arc(nx, ny, 4.5, 0, Math.PI * 2)
                                    ctx.fillStyle = "#ffffff"
                                    ctx.fill()
                                    ctx.lineWidth = 2
                                    ctx.strokeStyle = nd.color
                                    ctx.stroke()
                                }

                                // Транзитная трасса через промежуточные станции (transitWaypoints) + бегущий импульс
                                if (ovWindow.draggedAddress !== "") {
                                    const route = ovWindow.transitWaypoints.slice()
                                    if (ovWindow.hoveredWsId > 0 && (route.length === 0 || route[route.length - 1] !== ovWindow.hoveredWsId)) {
                                        route.push(ovWindow.hoveredWsId)
                                    }

                                    if (route.length >= 2) {
                                        const pts = []
                                        for (let rIdx = 0; rIdx < route.length; rIdx++) {
                                            pts.push(stationCenter(route[rIdx]))
                                        }

                                        // Внешнее свечение трассы
                                        ctx.strokeStyle = Qt.alpha("#80C241", 0.26)
                                        ctx.lineWidth = 9
                                        ctx.lineCap = "round"
                                        ctx.lineJoin = "round"
                                        for (let s = 0; s < pts.length - 1; s++) {
                                            drawOctilinear(ctx, pts[s], pts[s + 1], 0)
                                        }

                                        // Основная магистраль транзита
                                        ctx.strokeStyle = Qt.alpha("#80C241", 0.95)
                                        ctx.lineWidth = 3.8
                                        for (let s2 = 0; s2 < pts.length - 1; s2++) {
                                            drawOctilinear(ctx, pts[s2], pts[s2 + 1], 0)
                                        }

                                        // Пульсирующие точки пересадки VIA JY-0X
                                        const pulseR = 7 + 3 * Math.sin(ovWindow.expressPulse * Math.PI * 2)
                                        for (let w = 0; w < pts.length; w++) {
                                            const wsNum = route[w]
                                            const p = pts[w]
                                            const pinned = ovWindow.isWaypointPinned(wsNum)
                                            const isMid = (w > 0 && w < pts.length - 1) || pinned

                                            if (isMid) {
                                                ctx.beginPath()
                                                ctx.arc(p.x, p.y, pulseR, 0, Math.PI * 2)
                                                ctx.fillStyle = Qt.alpha(pinned ? "#FF9500" : "#80C241", 0.28)
                                                ctx.fill()
                                            }

                                            ctx.beginPath()
                                            ctx.arc(p.x, p.y, isMid ? 6 : 5, 0, Math.PI * 2)
                                            ctx.fillStyle = "#ffffff"
                                            ctx.fill()
                                            ctx.lineWidth = 2.5
                                            ctx.strokeStyle = pinned ? "#FF9500" : "#80C241"
                                            ctx.stroke()

                                            if (isMid) {
                                                drawWaypointBadge(ctx, p.x, p.y, (pinned ? "PIN // " : "") + "VIA JY-0" + wsNum, pinned)
                                            }
                                        }

                                        // Бегущий световой импульс экспресса вдоль всей транзитной трассы
                                        let totalLen = 0
                                        const segLens = []
                                        for (let g = 0; g < pts.length - 1; g++) {
                                            const d = Math.hypot(pts[g + 1].x - pts[g].x, pts[g + 1].y - pts[g].y)
                                            segLens.push(d)
                                            totalLen += d
                                        }
                                        if (totalLen > 1) {
                                            let targetDist = ovWindow.expressPulse * totalLen
                                            for (let g2 = 0; g2 < segLens.length; g2++) {
                                                if (targetDist <= segLens[g2] || g2 === segLens.length - 1) {
                                                    const localT = segLens[g2] > 0 ? Math.max(0, Math.min(1, targetDist / segLens[g2])) : 0
                                                    const px = pts[g2].x + (pts[g2 + 1].x - pts[g2].x) * localT
                                                    const py = pts[g2].y + (pts[g2 + 1].y - pts[g2].y) * localT

                                                    ctx.beginPath()
                                                    ctx.arc(px, py, 11, 0, Math.PI * 2)
                                                    ctx.fillStyle = Qt.alpha("#80C241", 0.32)
                                                    ctx.fill()

                                                    ctx.beginPath()
                                                    ctx.arc(px, py, 6.5, 0, Math.PI * 2)
                                                    ctx.fillStyle = "#ffffff"
                                                    ctx.fill()
                                                    ctx.lineWidth = 3
                                                    ctx.strokeStyle = "#80C241"
                                                    ctx.stroke()
                                                    break
                                                }
                                                targetDist -= segLens[g2]
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        GridLayout {
                            anchors.fill: parent
                            columns: 3
                            rowSpacing: 12
                            columnSpacing: 12
                            z: 1

                            Repeater {
                                model: 9

                                delegate: Rectangle {
                                    id: wsCard
                                    required property int index
                                    readonly property int wsId: index + 1
                                    readonly property bool isActiveWs: wsId === ovWindow.activeWsId
                                    readonly property bool isDropTarget: ovWindow.hoveredWsId === wsId && ovWindow.draggedAddress !== ""
                                    readonly property bool isTransitVia: ovWindow.draggedAddress !== "" && !isDropTarget && ovWindow.transitWaypoints.indexOf(wsId) !== -1 && wsId !== ovWindow.dragSourceWsId
                                    readonly property string bgWallSource: ovWindow.wallForWorkspace(wsId)
                                    readonly property var wsClients: ovWindow.clientsByWs[wsId] || []
                                    readonly property bool dimmedBySearch: (ovWindow.searchQuery.trim() !== "" || ovWindow.activeLineFilter !== -1) && wsClients.length === 0
                                    readonly property real radialDist: Math.hypot((index % 3) - 1, Math.floor(index / 3) - 1)
                                    readonly property int dominantPrio: {
                                        if (wsClients.length === 0) return 0
                                        let best = 0
                                        for (let i = 0; i < wsClients.length; i++) {
                                            if (wsClients[i]._prio > best) best = wsClients[i]._prio
                                        }
                                        return best
                                    }
                                    readonly property var stationLine: ovWindow.lineMeta(dominantPrio)
                                    property bool hasDraggingChild: false
                                    property bool cardHovered: false

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: ovWindow.r(22)
                                    color: ovWindow.glass(ovWindow.cSurface, 0.56)
                                    border.width: (isDropTarget || isActiveWs || isTransitVia) ? 2 : Math.max(1, ovWindow.cardBorderW)
                                    border.color: isDropTarget ? "#80C241" : (isTransitVia ? "#FF9500" : (isActiveWs ? ovWindow.accent : ovWindow.glass(ovWindow.cText, 0.1)))
                                    opacity: ovWindow.animShown ? (dimmedBySearch ? 0.32 : 1.0) : 0.0
                                    scale: (ovWindow.animShown || !ovWindow.fxHeavy) ? 1.0 : 0.86
                                    z: hasDraggingChild ? 100 : (isDropTarget ? 12 : (isTransitVia ? 6 : 1))

                                    Behavior on opacity { NumberAnimation { duration: ovWindow.fxHeavy ? 200 + Math.round(wsCard.radialDist * 70) : 0; easing.type: Easing.OutCubic } }
                                    Behavior on scale { NumberAnimation { duration: ovWindow.fxHeavy ? 220 + Math.round(wsCard.radialDist * 75) : 0; easing.type: Easing.OutBack } }

                                    onWidthChanged: wallMaskSource.scheduleUpdate()
                                    onHeightChanged: wallMaskSource.scheduleUpdate()
                                    onRadiusChanged: wallMaskSource.scheduleUpdate()

                                    // Внешнее неоновое свечение для активной станции и цели перетаскивания
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: -3
                                        radius: wsCard.radius + 3
                                        color: "transparent"
                                        border.width: 2
                                        border.color: wsCard.isDropTarget ? Qt.alpha("#80C241", 0.55) : (wsCard.isTransitVia ? Qt.alpha("#FF9500", 0.45) : Qt.alpha(ovWindow.accent, 0.35))
                                        visible: ovWindow.fxHeavy && (wsCard.isActiveWs || wsCard.isDropTarget || wsCard.isTransitVia)
                                        z: -1
                                    }

                                    ShaderEffectSource {
                                        id: wallMaskSource
                                        hideSource: true
                                        live: false
                                        Component.onCompleted: scheduleUpdate()
                                        sourceItem: Rectangle {
                                            width: Math.max(1, wsCard.width - 2)
                                            height: Math.max(1, wsCard.height - 2)
                                            radius: Math.max(0, wsCard.radius - 1)
                                            color: "#ffffff"
                                        }
                                    }

                                    Image {
                                        id: wsBgImage
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        source: wsCard.bgWallSource
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        sourceSize: Qt.size(384, 240)
                                        visible: false
                                    }

                                    MultiEffect {
                                        anchors.fill: wsBgImage
                                        source: wsBgImage
                                        maskEnabled: true
                                        maskSource: wallMaskSource
                                        maskThresholdMin: 0.5
                                        maskSpreadAtMin: 1.0
                                        visible: !ovWindow.perfMode && wsBgImage.status === Image.Ready
                                        opacity: ovWindow.isDark ? 0.45 : 0.32
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        radius: Math.max(0, wsCard.radius - 1)
                                        color: ovWindow.isDark ? Qt.alpha(ovWindow.cBg, 0.34) : Qt.alpha(ovWindow.cBg, 0.24)
                                    }

                                    HoverHandler {
                                        onHoveredChanged: wsCard.cardHovered = hovered
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ovWindow.switchWorkspace(wsCard.wsId)
                                    }

                                    DropArea {
                                        anchors.fill: parent
                                        onEntered: {
                                            if (ovWindow.draggedAddress !== "" && ovWindow.hoveredWsId !== wsCard.wsId) {
                                                ovWindow.hoveredWsId = wsCard.wsId
                                                ovWindow.recordTransitWaypoint(wsCard.wsId)
                                                transitCanvas.requestPaint()
                                            }
                                        }
                                    }

                                    // ШАПКА СТАНЦИИ
                                    RowLayout {
                                        id: wsCardHeader
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 10
                                        height: 24
                                        spacing: 6
                                        z: 10

                                        Rectangle {
                                            width: wsBadgeRow.implicitWidth + 14
                                            height: 22
                                            radius: 11
                                            color: wsCard.isActiveWs ? wsCard.stationLine.color : ovWindow.glass(ovWindow.cBg, 0.85)
                                            border.width: 1.5
                                            border.color: wsCard.stationLine.color

                                            Row {
                                                id: wsBadgeRow
                                                anchors.centerIn: parent
                                                spacing: 5
                                                Rectangle {
                                                    width: 7; height: 7; radius: 3.5
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    color: wsCard.isActiveWs ? "#ffffff" : wsCard.stationLine.color
                                                }
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "JY-0" + wsCard.wsId
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: ovWindow.fs(10)
                                                    font.bold: true
                                                    color: wsCard.isActiveWs ? "#101114" : ovWindow.cText
                                                }
                                            }
                                        }

                                        Text {
                                            text: wsCard.stationLine.jp
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: ovWindow.fs(9)
                                            color: ovWindow.cTextDim
                                            elide: Text.ElideRight
                                            Layout.maximumWidth: 116
                                        }

                                        Rectangle {
                                            visible: wsCard.isActiveWs
                                            width: liveLbl.implicitWidth + 10
                                            height: 16
                                            radius: 8
                                            color: Qt.alpha("#80C241", 0.22)
                                            border.width: 1
                                            border.color: "#80C241"
                                            Text {
                                                id: liveLbl
                                                anchors.centerIn: parent
                                                text: "LIVE"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: "#80C241"
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        // Station Control Bar (при наведении на занятую станцию)
                                        Row {
                                            visible: wsCard.wsClients.length > 0 && wsCard.cardHovered
                                            spacing: 4
                                            Rectangle {
                                                width: 20; height: 20; radius: 10
                                                color: colMa.containsMouse ? ovWindow.accent : ovWindow.glass(ovWindow.cBg, 0.85)
                                                Text { anchors.centerIn: parent; text: "\uf063"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; color: colMa.containsMouse ? "#ffffff" : ovWindow.cText }
                                                MouseArea {
                                                    id: colMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (ovWindow.currentSelectedClient) ovWindow.moveWindowToWorkspace(ovWindow.currentSelectedClient.address, wsCard.wsId)
                                                    }
                                                }
                                            }
                                            Rectangle {
                                                visible: !wsCard.isActiveWs
                                                width: 20; height: 20; radius: 10
                                                color: swpMa.containsMouse ? "#FF9500" : ovWindow.glass(ovWindow.cBg, 0.85)
                                                Text { anchors.centerIn: parent; text: "\uf0ec"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; color: swpMa.containsMouse ? "#101114" : ovWindow.cText }
                                                MouseArea {
                                                    id: swpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: ovWindow.swapWorkspaces(ovWindow.activeWsId, wsCard.wsId)
                                                }
                                            }
                                            Rectangle {
                                                width: 20; height: 20; radius: 10
                                                color: clrWsMa.containsMouse ? ovWindow.cDanger : ovWindow.glass(ovWindow.cBg, 0.85)
                                                Text { anchors.centerIn: parent; text: "\uf1f8"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; color: clrWsMa.containsMouse ? "#ffffff" : ovWindow.cDanger }
                                                MouseArea {
                                                    id: clrWsMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: ovWindow.clearWorkspace(wsCard.wsId)
                                                }
                                            }
                                        }

                                        Rectangle {
                                            visible: wsCard.wsClients.length > 0 && !wsCard.cardHovered
                                            width: wsCntTxt.implicitWidth + 12
                                            height: 18
                                            radius: 9
                                            color: ovWindow.glass(ovWindow.cBg, 0.72)

                                            Text {
                                                id: wsCntTxt
                                                anchors.centerIn: parent
                                                text: wsCard.wsClients.length
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: ovWindow.cTextDim
                                            }
                                        }
                                    }

                                    // Бейдж промежуточной транзитной точки VIA JY-0X
                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 10
                                        z: 28
                                        width: viaBadgeTxt.implicitWidth + 14
                                        height: 20
                                        radius: 6
                                        color: ovWindow.isWaypointPinned(wsCard.wsId) ? "#FF9500" : ovWindow.glass(ovWindow.cBg, 0.9)
                                        border.width: 1
                                        border.color: ovWindow.isWaypointPinned(wsCard.wsId) ? "#ffffff" : "#80C241"
                                        visible: wsCard.isTransitVia
                                        Text {
                                            id: viaBadgeTxt
                                            anchors.centerIn: parent
                                            text: "VIA JY-0" + wsCard.wsId
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: ovWindow.isWaypointPinned(wsCard.wsId) ? "#101114" : "#80C241"
                                        }
                                    }

                                    // Штамп пересадки TRANSFER // REROUTE (без CJK)
                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 10
                                        z: 30
                                        width: trTxt.implicitWidth + 16
                                        height: 22
                                        radius: 6
                                        color: "#80C241"
                                        visible: wsCard.isDropTarget && ovWindow.hoveredTargetAddr === ""
                                        scale: visible ? 1.0 : 0.7
                                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(220); easing.type: Easing.OutBack } }
                                        Text {
                                            id: trTxt
                                            anchors.centerIn: parent
                                            text: "TRANSFER // REROUTE"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: "#101114"
                                        }
                                    }

                                    Item {
                                        id: stageCanvas
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: wsCardHeader.bottom
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 10
                                        anchors.topMargin: 6
                                        z: wsCard.hasDraggingChild ? 20 : 2

                                        // Пунктирный контур посадки при перетаскивании
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: parent.width * 0.74
                                            height: parent.height * 0.72
                                            radius: 10
                                            color: Qt.alpha("#80C241", 0.08)
                                            border.width: 1.5
                                            border.color: "#80C241"
                                            visible: wsCard.isDropTarget && ovWindow.hoveredTargetAddr === ""
                                            Text {
                                                anchors.centerIn: parent
                                                text: "TRACK READY"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 9
                                                color: "#80C241"
                                            }
                                        }

                                        // 3 кнопки быстрого запуска на пустых воркспейсах: Term, Zen, Dolphin
                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 6
                                            visible: wsCard.wsClients.length === 0 && !wsCard.isDropTarget

                                            Repeater {
                                                model: [
                                                    { label: "\uf120 Term",    cmd: ovWindow.cmdTerminal, col: "#6CBB5A" },
                                                    { label: "\uf0ac Zen",     cmd: ovWindow.cmdBrowser,  col: "#FF9500" },
                                                    { label: "\uf07b Dolphin", cmd: ovWindow.cmdFiles,    col: "#C1A470" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    width: spLbl.implicitWidth + 12
                                                    height: 24
                                                    radius: 8
                                                    color: spMa.containsMouse ? Qt.alpha(modelData.col, 0.25) : ovWindow.glass(ovWindow.cBg, 0.68)
                                                    border.width: 1
                                                    border.color: spMa.containsMouse ? modelData.col : ovWindow.glass(ovWindow.cText, 0.14)
                                                    scale: spMa.pressed ? 0.94 : 1.0
                                                    Behavior on scale { NumberAnimation { duration: ovWindow.dur(120) } }

                                                    Text {
                                                        id: spLbl
                                                        anchors.centerIn: parent
                                                        text: modelData.label
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 9
                                                        font.bold: true
                                                        color: spMa.containsMouse ? ovWindow.cText : ovWindow.cTextDim
                                                    }
                                                    MouseArea {
                                                        id: spMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: ovWindow.dispatchAppOnWorkspace(wsCard.wsId, modelData.cmd)
                                                    }
                                                }
                                            }
                                        }

                                        Repeater {
                                            model: wsCard.wsClients

                                            delegate: Item {
                                                id: winTile
                                                required property var modelData
                                                required property int index
                                                readonly property var mon: ovWindow.monitorsMap[modelData.monitor] || { x: 0, y: 0, w: 1920, h: 1080 }
                                                readonly property real relX: Math.max(0, Math.min(0.85, ((modelData.at ? modelData.at[0] : 0) - mon.x) / mon.w))
                                                readonly property real relY: Math.max(0, Math.min(0.85, ((modelData.at ? modelData.at[1] : 0) - mon.y) / mon.h))
                                                readonly property real relW: Math.max(0.18, Math.min(1.0 - relX, (modelData.size ? modelData.size[0] : 600) / mon.w))
                                                readonly property real relH: Math.max(0.22, Math.min(1.0 - relY, (modelData.size ? modelData.size[1] : 400) / mon.h))
                                                readonly property bool fanActive: ovWindow.fxHeavy && wsCard.cardHovered && wsCard.wsClients.length > 1 && !winDragMa.drag.active
                                                readonly property real fanOffset: index - (wsCard.wsClients.length - 1) / 2.0
                                                readonly property int homeX: Math.round(relX * stageCanvas.width) + 2 + (fanActive ? Math.round(fanOffset * 10) : 0)
                                                readonly property int homeY: Math.round(relY * stageCanvas.height) + 2 + (fanActive ? Math.round(Math.abs(fanOffset) * 5) : 0)
                                                readonly property var waylandToplevel: ovWindow.waylandByAddr[modelData._addrClean] || null
                                                readonly property color itemAccent: modelData._accent !== "" ? modelData._accent : ovWindow.accent
                                                readonly property bool isGlobalSelected: ovWindow.filteredClients.length > 0
                                                                                       && ovWindow.filteredClients[ovWindow.selectedWindowIdx]
                                                                                       && ovWindow.filteredClients[ovWindow.selectedWindowIdx]._addrClean === modelData._addrClean
                                                readonly property bool isDragged: winDragMa.drag.active
                                                readonly property bool isWindowDropTarget: ovWindow.draggedAddress !== ""
                                                                                         && ovWindow.hoveredTargetAddr === modelData._addrClean
                                                                                         && ovWindow.draggedAddrClean !== modelData._addrClean

                                                // Soft-Body Wobble параметры (Matrix4x4 Shear + Squash & Stretch)
                                                readonly property bool wobbleActive: isDragged && ovWindow.fxHeavy
                                                readonly property real targetSkewX: wobbleActive ? Math.max(-0.24, Math.min(0.24, -ovWindow.dragVelX * 0.011)) : 0.0
                                                readonly property real targetSkewY: wobbleActive ? Math.max(-0.24, Math.min(0.24, -ovWindow.dragVelY * 0.011)) : 0.0
                                                property real animSkewX: targetSkewX
                                                property real animSkewY: targetSkewY
                                                Behavior on animSkewX { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                                                Behavior on animSkewY { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }

                                                readonly property real velMag: wobbleActive ? Math.hypot(ovWindow.dragVelX, ovWindow.dragVelY) : 0.0
                                                readonly property real axisBias: (velMag > 0.4) ? ((Math.abs(ovWindow.dragVelX) - Math.abs(ovWindow.dragVelY)) / velMag) : 0.0
                                                readonly property real stretchAmt: wobbleActive ? Math.min(0.16, velMag * 0.0065) : 0.0
                                                readonly property real targetScaleX: wobbleActive ? (1.0 + axisBias * stretchAmt) : 1.0
                                                readonly property real targetScaleY: wobbleActive ? (1.0 - axisBias * stretchAmt * 0.72) : 1.0
                                                property real animScaleX: targetScaleX
                                                property real animScaleY: targetScaleY
                                                Behavior on animScaleX { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                                                Behavior on animScaleY { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }

                                                Component.onCompleted: ovWindow.registerWinTile(modelData._addrClean, winTile)
                                                Component.onDestruction: ovWindow.unregisterWinTile(modelData._addrClean, winTile)

                                                x: homeX
                                                y: homeY
                                                width: Math.max(46, Math.round(relW * stageCanvas.width) - 4)
                                                height: Math.max(34, Math.round(relH * stageCanvas.height) - 4)
                                                z: isDragged ? 80 : (isWindowDropTarget ? 35 : ((isGlobalSelected || winDragMa.containsMouse) ? 10 : 2))
                                                rotation: (!isDragged && fanActive) ? fanOffset * 2.5 : 0
                                                scale: isDragged ? 1.04 : ((winDragMa.containsMouse && ovWindow.hoverFx) ? 1.02 : 1.0)
                                                Behavior on x { enabled: !winDragMa.drag.active && ovWindow.fxHeavy; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                Behavior on y { enabled: !winDragMa.drag.active && ovWindow.fxHeavy; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                Behavior on rotation { enabled: ovWindow.fxHeavy; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                                Behavior on scale { NumberAnimation { duration: ovWindow.dur(150); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }

                                                transform: [
                                                    Matrix4x4 {
                                                        matrix: Qt.matrix4x4(
                                                            1, winTile.animSkewX, 0, -winTile.animSkewX * winTile.height * 0.5,
                                                            winTile.animSkewY, 1, 0, -winTile.animSkewY * winTile.width * 0.5,
                                                            0, 0, 1, 0,
                                                            0, 0, 0, 1
                                                        )
                                                    },
                                                    Scale {
                                                        origin.x: winTile.width / 2
                                                        origin.y: winTile.height / 2
                                                        xScale: winTile.animScaleX
                                                        yScale: winTile.animScaleY
                                                    }
                                                ]

                                                Drag.active: winDragMa.drag.active
                                                Drag.hotSpot.x: width / 2
                                                Drag.hotSpot.y: height / 2

                                                // 3. Запаздывающий эластичный внешний контур (jellyEdgeFrame)
                                                Rectangle {
                                                    id: jellyEdgeFrame
                                                    visible: winTile.isDragged && ovWindow.fxHeavy
                                                    readonly property real lagX: winTile.isDragged ? Math.max(-20, Math.min(20, -ovWindow.dragVelX * 0.55)) : 0
                                                    readonly property real lagY: winTile.isDragged ? Math.max(-20, Math.min(20, -ovWindow.dragVelY * 0.55)) : 0
                                                    readonly property real morphR: ovWindow.r(12) + (winTile.isDragged ? Math.min(12, Math.hypot(ovWindow.dragVelX, ovWindow.dragVelY) * 0.35) : 0)

                                                    x: -4 + lagX
                                                    y: -4 + lagY
                                                    width: parent.width + 8
                                                    height: parent.height + 8
                                                    radius: morphR
                                                    color: Qt.alpha(winTile.itemAccent, 0.14)
                                                    border.width: 2
                                                    border.color: Qt.alpha(winTile.itemAccent, 0.82)
                                                    z: -1

                                                    Behavior on x { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                                                    Behavior on y { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                                                    Behavior on radius { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                                                }

                                                // Неоновая подсветка цели при наведении окна на окно (Requirement 4)
                                                Rectangle {
                                                    anchors.fill: parent
                                                    anchors.margins: -3
                                                    radius: ovWindow.r(14)
                                                    color: Qt.alpha("#00F5D4", 0.16)
                                                    border.width: 2.5
                                                    border.color: "#00F5D4"
                                                    visible: winTile.isWindowDropTarget
                                                    z: 20
                                                }

                                                Rectangle {
                                                    id: tileFrame
                                                    anchors.fill: parent
                                                    radius: ovWindow.r(12)
                                                    clip: true
                                                    color: winTile.isWindowDropTarget
                                                        ? ovWindow.glass("#00F5D4", 0.24)
                                                        : (winTile.isGlobalSelected ? ovWindow.glass(winTile.itemAccent, 0.24) : ovWindow.glass(ovWindow.cBg, 0.88))
                                                    border.width: winTile.isWindowDropTarget ? 2.2 : ((winTile.isGlobalSelected || winDragMa.containsMouse) ? 1.8 : 1)
                                                    border.color: winTile.isWindowDropTarget ? "#00F5D4" : ((winTile.isGlobalSelected || winDragMa.containsMouse) ? winTile.itemAccent : ovWindow.glass(ovWindow.cText, 0.16))

                                                    ScreencopyView {
                                                        id: liveWindowCapture
                                                        anchors.fill: parent
                                                        anchors.margins: 1
                                                        anchors.topMargin: 21
                                                        captureSource: winTile.waylandToplevel
                                                        live: SystemState.overviewOpen && !ovWindow.perfMode && (wsCard.isActiveWs || winDragMa.containsMouse)
                                                        paintCursor: false
                                                        constraintSize: Qt.size(Math.max(1, Math.round(width)), Math.max(1, Math.round(height)))
                                                        visible: hasContent
                                                    }

                                                    ColumnLayout {
                                                        anchors.fill: parent
                                                        anchors.margins: 6
                                                        anchors.topMargin: 23
                                                        spacing: 2
                                                        visible: !liveWindowCapture.hasContent

                                                        Text {
                                                            Layout.fillWidth: true
                                                            Layout.fillHeight: true
                                                            text: modelData.title || modelData.class || ""
                                                            font.family: ovWindow.fontUi
                                                            font.pixelSize: ovWindow.fs(9)
                                                            color: ovWindow.cTextDim
                                                            wrapMode: Text.Wrap
                                                            elide: Text.ElideRight
                                                            visible: winTile.height >= 44
                                                        }
                                                    }

                                                    Rectangle {
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.top: parent.top
                                                        anchors.margins: 1
                                                        height: 20
                                                        radius: Math.max(0, tileFrame.radius - 2)
                                                        color: ovWindow.glass(ovWindow.cSurface, 0.94)

                                                        RowLayout {
                                                            anchors.fill: parent
                                                            anchors.leftMargin: 5
                                                            anchors.rightMargin: 22
                                                            spacing: 4

                                                            Rectangle {
                                                                width: 13; height: 13
                                                                radius: ovWindow.iconKind === "plain" ? 0 : ovWindow.iconRadius(13)
                                                                color: ovWindow.iconKind === "plain" ? "transparent" : winTile.itemAccent
                                                                Text {
                                                                    anchors.centerIn: parent
                                                                    text: modelData._glyph
                                                                    font.family: "JetBrainsMono Nerd Font"
                                                                    font.pixelSize: ovWindow.iconKind === "plain" ? 10 : 7
                                                                    color: ovWindow.iconKind === "plain" ? winTile.itemAccent : "#101114"
                                                                }
                                                            }

                                                            Text {
                                                                Layout.fillWidth: true
                                                                text: modelData.title || modelData.class || "app"
                                                                font.family: ovWindow.fontUi
                                                                font.pixelSize: ovWindow.fs(9)
                                                                font.bold: true
                                                                color: ovWindow.cText
                                                                elide: Text.ElideRight
                                                            }
                                                        }
                                                    }

                                                    // Плашка DROP TO EXPAND // FULL VIEW при наведении другого окна
                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: Math.min(parent.width - 8, expBadgeTxt.implicitWidth + 14)
                                                        height: 22
                                                        radius: 6
                                                        color: "#0b0f14"
                                                        border.width: 1.5
                                                        border.color: "#00F5D4"
                                                        visible: winTile.isWindowDropTarget
                                                        z: 25

                                                        Text {
                                                            id: expBadgeTxt
                                                            anchors.centerIn: parent
                                                            width: parent.width - 8
                                                            horizontalAlignment: Text.AlignHCenter
                                                            text: ovWindow.ctrlPressedDuringDrag ? "DROP TO TILE // SPLIT VIEW" : "DROP TO EXPAND // FULL VIEW"
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 8
                                                            font.bold: true
                                                            color: "#00F5D4"
                                                            elide: Text.ElideRight
                                                        }
                                                    }

                                                    // Spec HUD Overlay (нижняя строка телеметрии при наведении)
                                                    Rectangle {
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.bottom: parent.bottom
                                                        height: (winDragMa.containsMouse && !winTile.isWindowDropTarget && winTile.height >= 54) ? 16 : 0
                                                        clip: true
                                                        color: Qt.alpha("#0b0c10", 0.82)
                                                        Behavior on height { NumberAnimation { duration: ovWindow.dur(120) } }

                                                        Text {
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            anchors.left: parent.left
                                                            anchors.leftMargin: 5
                                                            anchors.right: parent.right
                                                            anchors.rightMargin: 5
                                                            text: (modelData.size ? (modelData.size[0] + "×" + modelData.size[1]) : "") + " · " + (modelData.pid || "") + (modelData.floating ? " [FLOAT]" : "") + (modelData.xwayland ? " [X11]" : "")
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 8
                                                            color: "#e2e8f0"
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                }

                                                MouseArea {
                                                    id: winDragMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                                    drag.target: winTile
                                                    drag.threshold: 10

                                                    Connections {
                                                        target: winDragMa.drag
                                                        function onActiveChanged() {
                                                            wsCard.hasDraggingChild = winDragMa.drag.active
                                                            if (winDragMa.drag.active) {
                                                                const cPt = winTile.mapToItem(container, winTile.width / 2, winTile.height / 2)
                                                                ovWindow.beginDrag(modelData, wsCard.wsId, "grid", cPt.x, cPt.y)
                                                            }
                                                        }
                                                    }

                                                    onEntered: {
                                                        const idx = ovWindow.indexByAddr[modelData._addrClean]
                                                        if (idx !== undefined) ovWindow.selectedWindowIdx = idx
                                                    }
                                                    onPressed: (mouse) => {
                                                        if (mouse.button === Qt.MiddleButton) {
                                                            ovWindow.closeWindow(modelData.address)
                                                            return
                                                        }
                                                        if (mouse.button === Qt.RightButton) {
                                                            if (ovWindow.draggedAddress !== "") {
                                                                ovWindow.pinCurrentWaypoint()
                                                            }
                                                            return
                                                        }
                                                        containerBox.forceActiveFocus()
                                                    }
                                                    onPositionChanged: (mouse) => {
                                                        if (winDragMa.drag.active) {
                                                            const cPt = winTile.mapToItem(container, winTile.width / 2, winTile.height / 2)
                                                            ovWindow.updateDrag(cPt.x, cPt.y, mouse.modifiers)
                                                        }
                                                    }
                                                    onClicked: (mouse) => {
                                                        if (mouse.button === Qt.LeftButton) {
                                                            ovWindow.focusClient(modelData)
                                                        }
                                                    }
                                                    onReleased: (mouse) => {
                                                        if (mouse.button === Qt.RightButton) return
                                                        const wasDragging = winDragMa.drag.active
                                                        if (wasDragging) {
                                                            winTile.Drag.drop()
                                                            ovWindow.finishDrag(mouse.modifiers)
                                                        }
                                                        wsCard.hasDraggingChild = false
                                                        winTile.x = Qt.binding(() => winTile.homeX)
                                                        winTile.y = Qt.binding(() => winTile.homeY)
                                                    }
                                                }

                                                // Быстрые кнопки Float / Pin / Close при наведении
                                                Row {
                                                    anchors.top: parent.top
                                                    anchors.right: parent.right
                                                    anchors.margins: 2.5
                                                    spacing: 2
                                                    z: 25

                                                    Rectangle {
                                                        visible: winDragMa.containsMouse && winTile.width >= 96
                                                        width: 15; height: 15; radius: 4
                                                        color: fltMa.containsMouse ? ovWindow.accent : ovWindow.glass(ovWindow.cBg, 0.78)
                                                        Text { anchors.centerIn: parent; text: "F"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8; font.bold: true; color: modelData.floating ? "#80C241" : ovWindow.cTextDim }
                                                        MouseArea { id: fltMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ovWindow.applyWindowModifier(modelData.address, "togglefloating") }
                                                    }
                                                    Rectangle {
                                                        visible: winDragMa.containsMouse && winTile.width >= 114
                                                        width: 15; height: 15; radius: 4
                                                        color: pinMa.containsMouse ? "#FF9500" : ovWindow.glass(ovWindow.cBg, 0.78)
                                                        Text { anchors.centerIn: parent; text: "P"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8; font.bold: true; color: modelData.pinned ? "#FF9500" : ovWindow.cTextDim }
                                                        MouseArea { id: pinMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ovWindow.applyWindowModifier(modelData.address, "pin") }
                                                    }
                                                    Rectangle {
                                                        id: tileCloseBtn
                                                        width: 16; height: 16; radius: ovWindow.r(8)
                                                        color: tileCloseMa.containsMouse ? ovWindow.cDanger : ovWindow.glass(ovWindow.cBg, 0.78)
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "\uf00d"
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 8
                                                            color: tileCloseMa.containsMouse ? "#ffffff" : ovWindow.cTextDim
                                                        }
                                                        MouseArea {
                                                            id: tileCloseMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: (mouse) => {
                                                                if (mouse.button === Qt.RightButton || (mouse.modifiers & Qt.ShiftModifier)) {
                                                                    ovWindow.forceKillWindow(modelData.pid, modelData.address)
                                                                } else {
                                                                    ovWindow.closeWindow(modelData.address)
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =====================================================
                    // ПРАВАЯ ПАНЕЛЬ: ТАБЛО ОТПРАВЛЕНИЯ СИБУЯ + ФИЛЬТР ВЕТОК
                    // =====================================================
                    Rectangle {
                        Layout.preferredWidth: Math.round(318 * ovWindow.densK)
                        Layout.fillHeight: true
                        radius: ovWindow.r(24)
                        color: ovWindow.glass(ovWindow.cSurface, 0.58)
                        border.width: 1
                        border.color: ovWindow.glass(ovWindow.cText, 0.08)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 4
                                Layout.rightMargin: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: "DEPARTURES // SHIBUYA"
                                    color: ovWindow.cText
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: ovWindow.fs(12)
                                    font.bold: true
                                }

                                Rectangle {
                                    height: 20
                                    width: cntBadge.implicitWidth + 14
                                    radius: 10
                                    color: Qt.alpha("#80C241", 0.2)
                                    border.width: 1
                                    border.color: "#80C241"
                                    Text {
                                        id: cntBadge
                                        anchors.centerIn: parent
                                        text: ovWindow.filteredClients.length
                                        color: "#80C241"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: ovWindow.fs(10)
                                        font.bold: true
                                    }
                                }
                            }

                            // Интерактивный фильтр-легенда по веткам метро
                            Flow {
                                Layout.fillWidth: true
                                spacing: 5

                                Rectangle {
                                    height: 22
                                    width: allChipTxt.implicitWidth + 14
                                    radius: 11
                                    color: ovWindow.activeLineFilter === -1 ? "#80C241" : ovWindow.glass(ovWindow.cBg, 0.7)
                                    border.width: 1
                                    border.color: ovWindow.activeLineFilter === -1 ? "#80C241" : ovWindow.glass(ovWindow.cText, 0.14)
                                    Text {
                                        id: allChipTxt
                                        anchors.centerIn: parent
                                        text: "ALL"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: ovWindow.activeLineFilter === -1 ? "#101114" : ovWindow.cText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ovWindow.activeLineFilter = -1
                                    }
                                }

                                Repeater {
                                    model: ovWindow.activeLinePrios
                                    delegate: Rectangle {
                                        required property int modelData
                                        readonly property var lm: ovWindow.lineMeta(modelData)
                                        readonly property bool active: ovWindow.activeLineFilter === modelData
                                        height: 22
                                        width: chipRow.implicitWidth + 12
                                        radius: 11
                                        color: active ? lm.color : ovWindow.glass(ovWindow.cBg, 0.72)
                                        border.width: 1
                                        border.color: lm.color
                                        Row {
                                            id: chipRow
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Rectangle {
                                                width: 6; height: 6; radius: 3
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: active ? "#101114" : lm.color
                                            }
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: lm.code + " " + lm.shortLabel
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: active ? "#101114" : ovWindow.cText
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ovWindow.activeLineFilter = active ? -1 : modelData
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: ovWindow.r(20)
                                color: ovWindow.glass(ovWindow.cBg, 0.58)
                                clip: true

                                ListView {
                                    id: windowListView
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    clip: true
                                    spacing: 3
                                    model: ovWindow.filteredClients
                                    currentIndex: ovWindow.selectedWindowIdx
                                    boundsBehavior: Flickable.StopAtBounds
                                    interactive: ovWindow.dragOrigin !== "sidebar"
                                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                    readonly property real rowH: Math.round(52 * ovWindow.densK)
                                    readonly property color selLineColor: ovWindow.currentSelectedClient ? ovWindow.currentSelectedClient._accent : ovWindow.accent

                                    onCurrentIndexChanged: {
                                        if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                                    }

                                    // Spring Train Pill (плавно скользящая подложка)
                                    Rectangle {
                                        id: trainPill
                                        visible: ovWindow.filteredClients.length > 0 && windowListView.currentIndex >= 0
                                        width: windowListView.width
                                        height: windowListView.rowH
                                        radius: ovWindow.r(16)
                                        y: windowListView.currentIndex * (windowListView.rowH + windowListView.spacing) - windowListView.contentY
                                        color: Qt.alpha(windowListView.selLineColor, 0.18)
                                        border.width: 1
                                        border.color: Qt.alpha(windowListView.selLineColor, 0.55)
                                        z: 0

                                        Behavior on y {
                                            enabled: ovWindow.fxHeavy
                                            SpringAnimation { spring: 4.5; damping: 0.38 }
                                        }

                                        Rectangle {
                                            width: 4
                                            height: parent.height * 0.55
                                            radius: 2
                                            anchors.left: parent.left
                                            anchors.leftMargin: 3
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: windowListView.selLineColor
                                        }
                                    }

                                    delegate: Rectangle {
                                        id: winRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSel: index === ovWindow.selectedWindowIdx
                                        readonly property bool isSidebarDragged: ovWindow.dragOrigin === "sidebar" && ovWindow.draggedAddrClean === modelData._addrClean
                                        readonly property color itemAccent: modelData._accent !== "" ? modelData._accent : ovWindow.accent

                                        width: windowListView.width
                                        height: windowListView.rowH
                                        radius: ovWindow.r(16)
                                        color: (!isSel && rowMa.containsMouse) ? ovWindow.glass(ovWindow.cText, 0.05) : "transparent"
                                        opacity: isSidebarDragged ? 0.38 : 1.0
                                        scale: (rowMa.pressed && !isSidebarDragged && ovWindow.hoverFx) ? 0.97 : 1.0
                                        z: 1

                                        Behavior on scale { NumberAnimation { duration: ovWindow.dur(160); easing.type: ovWindow.easeEmph; easing.overshoot: ovWindow.overshoot } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 8
                                            spacing: 8

                                            Rectangle {
                                                Layout.preferredWidth: 32
                                                Layout.preferredHeight: 32
                                                radius: 16
                                                color: winRow.itemAccent
                                                Column {
                                                    anchors.centerIn: parent
                                                    spacing: -2
                                                    Text {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: modelData._glyph
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 11
                                                        color: "#101114"
                                                    }
                                                    Text {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: modelData._lineCode
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 7
                                                        font.bold: true
                                                        color: "#101114"
                                                    }
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Item {
                                                    id: titleClip
                                                    Layout.fillWidth: true
                                                    height: 16
                                                    clip: true

                                                    Text {
                                                        id: rowTitleTxt
                                                        text: modelData.title || modelData.class || "Window"
                                                        font.family: ovWindow.fontUi
                                                        font.pixelSize: ovWindow.fs(12)
                                                        font.bold: winRow.isSel
                                                        color: winRow.isSel ? winRow.itemAccent : ovWindow.cText
                                                        x: 0

                                                        SequentialAnimation on x {
                                                            running: ovWindow.fxHeavy && (winRow.isSel || rowMa.containsMouse) && rowTitleTxt.implicitWidth > titleClip.width
                                                            loops: Animation.Infinite
                                                            PauseAnimation { duration: 400 }
                                                            NumberAnimation {
                                                                to: -(rowTitleTxt.implicitWidth - titleClip.width + 8)
                                                                duration: Math.max(800, (rowTitleTxt.implicitWidth - titleClip.width) * 28)
                                                            }
                                                            PauseAnimation { duration: 600 }
                                                            NumberAnimation { to: 0; duration: 400 }
                                                        }
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: (modelData.class || "app") + " · " + modelData._lineName
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: ovWindow.fs(9)
                                                    color: ovWindow.cTextDim
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            Rectangle {
                                                height: 18
                                                width: wsTagTxt.implicitWidth + 10
                                                radius: 6
                                                color: ovWindow.glass(ovWindow.cSurface, 0.9)
                                                border.width: 1
                                                border.color: Qt.alpha(winRow.itemAccent, 0.5)
                                                Text {
                                                    id: wsTagTxt
                                                    anchors.centerIn: parent
                                                    text: "WS 0" + modelData._wsId
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 8
                                                    font.bold: true
                                                    color: ovWindow.cText
                                                }
                                            }

                                            Rectangle {
                                                width: 22
                                                height: 22
                                                radius: 11
                                                color: closeWinMa.containsMouse ? Qt.alpha(ovWindow.cDanger, 0.2) : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "\uf00d"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 10
                                                    color: closeWinMa.containsMouse ? ovWindow.cDanger : ovWindow.cTextDim
                                                }

                                                MouseArea {
                                                    id: closeWinMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: (mouse) => {
                                                        if (mouse.button === Qt.RightButton || (mouse.modifiers & Qt.ShiftModifier)) {
                                                            ovWindow.forceKillWindow(modelData.pid, modelData.address)
                                                        } else {
                                                            ovWindow.closeWindow(modelData.address)
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Drag-and-Drop + Click прямо со строки правого списка DEPARTURES
                                        MouseArea {
                                            id: rowMa
                                            anchors.fill: parent
                                            anchors.rightMargin: 30
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                            cursorShape: winRow.isSidebarDragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                            property real pressX: 0
                                            property real pressY: 0
                                            property bool draggingRow: false

                                            onEntered: ovWindow.selectedWindowIdx = index
                                            onPressed: (mouse) => {
                                                if (mouse.button === Qt.MiddleButton) {
                                                    ovWindow.closeWindow(modelData.address)
                                                    return
                                                }
                                                if (mouse.button === Qt.RightButton) {
                                                    if (ovWindow.draggedAddress !== "") ovWindow.pinCurrentWaypoint()
                                                    return
                                                }
                                                pressX = mouse.x
                                                pressY = mouse.y
                                                draggingRow = false
                                                containerBox.forceActiveFocus()
                                            }
                                            onPositionChanged: (mouse) => {
                                                if (!(pressedButtons & Qt.LeftButton)) return
                                                const cPt = rowMa.mapToItem(container, mouse.x, mouse.y)
                                                if (!draggingRow) {
                                                    if (Math.hypot(mouse.x - pressX, mouse.y - pressY) > 8) {
                                                        draggingRow = true
                                                        ovWindow.beginDrag(modelData, modelData._wsId, "sidebar", cPt.x, cPt.y)
                                                    }
                                                } else {
                                                    ovWindow.updateDrag(cPt.x, cPt.y, mouse.modifiers)
                                                }
                                            }
                                            onReleased: (mouse) => {
                                                if (mouse.button === Qt.RightButton) return
                                                if (draggingRow) {
                                                    draggingRow = false
                                                    ovWindow.finishDrag(mouse.modifiers)
                                                } else if (mouse.button === Qt.LeftButton) {
                                                    ovWindow.focusClient(modelData)
                                                }
                                            }
                                            onCanceled: {
                                                if (draggingRow) {
                                                    draggingRow = false
                                                    ovWindow.resetDragState()
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =========================================================
            // ПЛАВАЮЩАЯ КАРТОЧКА ПРИ ПЕРЕТАСКИВАНИИ ИЗ СПИСКА DEPARTURES
            // (с полной физикой Soft-Body Wobble + Jelly Edge Frame)
            // =========================================================
            Item {
                id: sidebarDragGhost
                visible: ovWindow.dragOrigin === "sidebar" && ovWindow.draggedClientData !== null
                width: 224
                height: 62
                x: ovWindow.dragCursorX - width / 2
                y: ovWindow.dragCursorY - height / 2
                z: 450

                readonly property color ghostAccent: (ovWindow.draggedClientData && ovWindow.draggedClientData._accent !== "")
                    ? ovWindow.draggedClientData._accent : "#80C241"
                readonly property bool wobbleActive: visible && ovWindow.fxHeavy
                readonly property real targetSkewX: wobbleActive ? Math.max(-0.24, Math.min(0.24, -ovWindow.dragVelX * 0.011)) : 0.0
                readonly property real targetSkewY: wobbleActive ? Math.max(-0.24, Math.min(0.24, -ovWindow.dragVelY * 0.011)) : 0.0
                property real animSkewX: targetSkewX
                property real animSkewY: targetSkewY
                Behavior on animSkewX { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                Behavior on animSkewY { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }

                readonly property real velMag: wobbleActive ? Math.hypot(ovWindow.dragVelX, ovWindow.dragVelY) : 0.0
                readonly property real axisBias: (velMag > 0.4) ? ((Math.abs(ovWindow.dragVelX) - Math.abs(ovWindow.dragVelY)) / velMag) : 0.0
                readonly property real stretchAmt: wobbleActive ? Math.min(0.16, velMag * 0.0065) : 0.0
                readonly property real targetScaleX: wobbleActive ? (1.0 + axisBias * stretchAmt) : 1.0
                readonly property real targetScaleY: wobbleActive ? (1.0 - axisBias * stretchAmt * 0.72) : 1.0
                property real animScaleX: targetScaleX
                property real animScaleY: targetScaleY
                Behavior on animScaleX { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                Behavior on animScaleY { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }

                transform: [
                    Matrix4x4 {
                        matrix: Qt.matrix4x4(
                            1, sidebarDragGhost.animSkewX, 0, -sidebarDragGhost.animSkewX * sidebarDragGhost.height * 0.5,
                            sidebarDragGhost.animSkewY, 1, 0, -sidebarDragGhost.animSkewY * sidebarDragGhost.width * 0.5,
                            0, 0, 1, 0,
                            0, 0, 0, 1
                        )
                    },
                    Scale {
                        origin.x: sidebarDragGhost.width / 2
                        origin.y: sidebarDragGhost.height / 2
                        xScale: sidebarDragGhost.animScaleX
                        yScale: sidebarDragGhost.animScaleY
                    }
                ]

                Rectangle {
                    id: sidebarJellyFrame
                    visible: sidebarDragGhost.visible && ovWindow.fxHeavy
                    readonly property real lagX: sidebarDragGhost.visible ? Math.max(-20, Math.min(20, -ovWindow.dragVelX * 0.55)) : 0
                    readonly property real lagY: sidebarDragGhost.visible ? Math.max(-20, Math.min(20, -ovWindow.dragVelY * 0.55)) : 0
                    readonly property real morphR: ovWindow.r(16) + (sidebarDragGhost.visible ? Math.min(12, Math.hypot(ovWindow.dragVelX, ovWindow.dragVelY) * 0.35) : 0)

                    x: -4 + lagX
                    y: -4 + lagY
                    width: parent.width + 8
                    height: parent.height + 8
                    radius: morphR
                    color: Qt.alpha(sidebarDragGhost.ghostAccent, 0.16)
                    border.width: 2
                    border.color: Qt.alpha(sidebarDragGhost.ghostAccent, 0.85)
                    z: -1

                    Behavior on x { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                    Behavior on y { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                    Behavior on radius { enabled: ovWindow.fxHeavy; SpringAnimation { spring: 3.5; damping: 0.26 } }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: ovWindow.r(14)
                    color: Qt.alpha(ovWindow.cBg, 0.94)
                    border.width: 2
                    border.color: sidebarDragGhost.ghostAccent

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10

                        Rectangle {
                            width: 34; height: 34; radius: 17
                            color: sidebarDragGhost.ghostAccent
                            Text {
                                anchors.centerIn: parent
                                text: ovWindow.draggedClientData ? ovWindow.draggedClientData._glyph : ""
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                                color: "#101114"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                text: ovWindow.draggedClientData ? (ovWindow.draggedClientData.title || ovWindow.draggedClientData.class) : ""
                                font.family: ovWindow.fontUi
                                font.pixelSize: ovWindow.fs(12)
                                font.bold: true
                                color: ovWindow.cText
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: ovWindow.hoveredWsId > 0
                                    ? ("ROUTE -> JY-0" + ovWindow.hoveredWsId + " (" + ovWindow.transitWaypoints.length + " HOPS)")
                                    : "DROP ON STATION OR WINDOW"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 9
                                font.bold: true
                                color: "#80C241"
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            // =========================================================
            // РЕЖИМ «QUICK PEEK» ПО ПРОБЕЛУ (Space Live Zoom 68%)
            // =========================================================
            Rectangle {
                id: quickPeekOverlay
                anchors.centerIn: parent
                width: parent.width * 0.68
                height: parent.height * 0.68
                radius: ovWindow.r(20)
                color: Qt.alpha(ovWindow.cBg, 0.96)
                border.width: 2
                border.color: ovWindow.currentSelectedClient ? ovWindow.currentSelectedClient._accent : "#80C241"
                visible: opacity > 0.01
                opacity: ovWindow.quickPeekActive && ovWindow.currentSelectedClient ? 1.0 : 0.0
                scale: ovWindow.quickPeekActive ? 1.0 : 0.86
                z: 200

                Behavior on opacity { NumberAnimation { duration: ovWindow.dur(140) } }
                Behavior on scale { NumberAnimation { duration: ovWindow.dur(200); easing.type: Easing.OutBack } }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: ovWindow.currentSelectedClient
                                ? ("QUICK PEEK // " + (ovWindow.currentSelectedClient.title || ovWindow.currentSelectedClient.class) + "  [WS 0" + ovWindow.currentSelectedClient._wsId + "]")
                                : ""
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            font.bold: true
                            color: "#80C241"
                            elide: Text.ElideRight
                        }
                        Text {
                            text: ovWindow.currentSelectedClient && ovWindow.currentSelectedClient.size
                                ? (ovWindow.currentSelectedClient.size[0] + "×" + ovWindow.currentSelectedClient.size[1] + " · PID " + ovWindow.currentSelectedClient.pid)
                                : ""
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            color: ovWindow.cTextDim
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: ovWindow.r(12)
                        color: "#090a0d"
                        clip: true

                        ScreencopyView {
                            anchors.fill: parent
                            captureSource: ovWindow.currentSelectedClient
                                ? (ovWindow.waylandByAddr[ovWindow.currentSelectedClient._addrClean] || null)
                                : null
                            live: ovWindow.quickPeekActive
                            paintCursor: false
                        }
                    }
                }
            }
        }
    }
}