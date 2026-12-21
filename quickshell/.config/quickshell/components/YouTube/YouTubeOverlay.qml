pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Shapes
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../Shared"

PanelWindow {
    id: root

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
    property color sysBgCard: Theme.bgElevated
    property color sysAccent: Theme.accentPrimary
    property color sysText: Theme.textPrimary
    property color sysSubtext: Theme.textSecondary
    property color sysBorder: Theme.borderDefault

    readonly property var uiCfgKeys: ["stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor", "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle", "fontOverride", "winScale", "solidSurfaces", "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animTabs", "animHover", "tabAnimOverride", "perfMode"]

    readonly property var stylePresets: [
        {
            id: "system",
            name: "DevX System",
            accent: "",
            r: 1.0,
            op: 0.92,
            card: 1.0,
            font: "sans-serif",
            icon: "circle",
            sel: "tint",
            anim: "oneui",
            border: 1,
            title: 24,
            dyn: false,
            dark: {
                bg: "#0f1014",
                surface: "#17181e",
                text: "#f2f2f5",
                dim: "#8e8e9a"
            },
            light: {
                bg: "#f6f4ef",
                surface: "#fcfbf9",
                text: "#18181b",
                dim: "#686873"
            }
        },
        {
            id: "oneui",
            name: "One UI 8",
            accent: "#3e91ff",
            r: 1.0,
            op: 0.96,
            card: 1.3,
            font: "SamsungOne",
            icon: "circle",
            sel: "tint",
            anim: "oneui",
            border: 0,
            title: 26,
            dyn: false,
            dark: {
                bg: "#0a0a0c",
                surface: "#1c1c1f",
                text: "#f5f5f7",
                dim: "#9b9ba1"
            },
            light: {
                bg: "#f2f2f4",
                surface: "#ffffff",
                text: "#111113",
                dim: "#6c6c72"
            }
        },
        {
            id: "material",
            name: "Material You",
            accent: "#6750a4",
            r: 1.2,
            op: 0.97,
            card: 1.25,
            font: "Google Sans",
            icon: "plain",
            sel: "fill",
            anim: "m3",
            border: 0,
            title: 26,
            dyn: true,
            dark: {
                bg: "#141218",
                surface: "#211f26",
                text: "#e6e0e9",
                dim: "#cac4d0"
            },
            light: {
                bg: "#fef7ff",
                surface: "#f3edf7",
                text: "#1d1b20",
                dim: "#49454f"
            }
        },
        {
            id: "coloros",
            name: "ColorOS 17",
            accent: "#1cb36b",
            r: 1.1,
            op: 0.95,
            card: 1.25,
            font: "OPPO Sans",
            icon: "squircle",
            sel: "tint",
            anim: "coloros",
            border: 0,
            title: 26,
            dyn: false,
            dark: {
                bg: "#0d0f10",
                surface: "#1d2022",
                text: "#f2f4f5",
                dim: "#949a9e"
            },
            light: {
                bg: "#f3f5f6",
                surface: "#ffffff",
                text: "#121416",
                dim: "#6b7176"
            }
        },
        {
            id: "hyperos",
            name: "HyperOS 3",
            accent: "#3482ff",
            r: 1.05,
            op: 0.95,
            card: 1.25,
            font: "MiSans",
            icon: "squircle",
            sel: "fill",
            anim: "hyperos",
            border: 0,
            title: 26,
            dyn: false,
            dark: {
                bg: "#000000",
                surface: "#1a1a1a",
                text: "#ffffff",
                dim: "#8c8c8c"
            },
            light: {
                bg: "#f7f7f7",
                surface: "#ffffff",
                text: "#000000",
                dim: "#7a7a7a"
            }
        },
        {
            id: "ios",
            name: "iOS 26",
            accent: "#0a84ff",
            r: 1.1,
            op: 0.78,
            card: 0.85,
            font: "SF Pro Display",
            icon: "squircle",
            sel: "fill",
            anim: "ios",
            border: 1,
            title: 28,
            dyn: false,
            dark: {
                bg: "#0b0b0f",
                surface: "#2c2c2e",
                text: "#ffffff",
                dim: "#98989f"
            },
            light: {
                bg: "#f2f2f7",
                surface: "#ffffff",
                text: "#000000",
                dim: "#6e6e73"
            }
        },
        {
            id: "nothing",
            name: "Nothing OS 3",
            accent: "#d71921",
            r: 0.7,
            op: 1.0,
            card: 1.4,
            font: "Space Grotesk",
            icon: "plain",
            sel: "outline",
            anim: "minimal",
            border: 1,
            title: 26,
            dyn: false,
            dark: {
                bg: "#000000",
                surface: "#141414",
                text: "#ffffff",
                dim: "#8a8a8a"
            },
            light: {
                bg: "#f4f4f4",
                surface: "#ffffff",
                text: "#000000",
                dim: "#666666"
            }
        },
        {
            id: "fluent",
            name: "Windows 11",
            accent: "#4cc2ff",
            r: 0.32,
            op: 0.93,
            card: 1.1,
            font: "Segoe UI Variable Text",
            icon: "plain",
            sel: "indicator",
            anim: "fluent",
            border: 1,
            title: 22,
            dyn: false,
            dark: {
                bg: "#202020",
                surface: "#2d2d2d",
                text: "#ffffff",
                dim: "#c5c5c5"
            },
            light: {
                bg: "#f3f3f3",
                surface: "#fbfbfb",
                text: "#1b1b1b",
                dim: "#5d5d5d"
            }
        },
        {
            id: "macos",
            name: "macOS Tahoe",
            accent: "#0a84ff",
            r: 0.55,
            op: 0.85,
            card: 0.95,
            font: "SF Pro Text",
            icon: "squircle",
            sel: "fill",
            anim: "macos",
            border: 1,
            title: 22,
            dyn: false,
            dark: {
                bg: "#1e1e20",
                surface: "#2c2c2f",
                text: "#f5f5f7",
                dim: "#a1a1a6"
            },
            light: {
                bg: "#ececee",
                surface: "#ffffff",
                text: "#1d1d1f",
                dim: "#6e6e73"
            }
        },
        {
            id: "gnome",
            name: "GNOME 49",
            accent: "#3584e4",
            r: 0.55,
            op: 1.0,
            card: 1.15,
            font: "Adwaita Sans",
            icon: "plain",
            sel: "tint",
            anim: "gnome",
            border: 0,
            title: 22,
            dyn: false,
            dark: {
                bg: "#222226",
                surface: "#2e2e32",
                text: "#ffffff",
                dim: "#b4b4b8"
            },
            light: {
                bg: "#fafafb",
                surface: "#ebebed",
                text: "#1e1e22",
                dim: "#5e5c64"
            }
        },
        {
            id: "kde",
            name: "KDE Plasma 6",
            accent: "#3daee9",
            r: 0.25,
            op: 0.96,
            card: 1.1,
            font: "Noto Sans",
            icon: "plain",
            sel: "fill",
            anim: "kde",
            border: 1,
            title: 21,
            dyn: false,
            dark: {
                bg: "#1b1e20",
                surface: "#292c30",
                text: "#fcfcfc",
                dim: "#a1a9b1"
            },
            light: {
                bg: "#eff0f1",
                surface: "#fcfcfc",
                text: "#232629",
                dim: "#707d8a"
            }
        },
        {
            id: "lite",
            name: "Lite",
            accent: "#22c55e",
            r: 0.35,
            op: 1.0,
            card: 1.2,
            font: "sans-serif",
            icon: "square",
            sel: "tint",
            anim: "off",
            border: 1,
            title: 22,
            dyn: false,
            dark: {
                bg: "#121212",
                surface: "#1e1e1e",
                text: "#eeeeee",
                dim: "#9e9e9e"
            },
            light: {
                bg: "#f5f5f5",
                surface: "#ffffff",
                text: "#111111",
                dim: "#666666"
            }
        }
    ]

    readonly property var animProfiles: [
        {
            id: "oneui",
            mul: 1.0,
            std: Easing.OutCubic,
            emph: Easing.OutBack,
            ov: 1.15,
            tab: "slideUp",
            openScale: 0.92,
            openY: 0
        },
        {
            id: "m3",
            mul: 1.15,
            std: Easing.OutExpo,
            emph: Easing.OutBack,
            ov: 1.7,
            tab: "slideX",
            openScale: 0.86,
            openY: 0
        },
        {
            id: "coloros",
            mul: 1.2,
            std: Easing.OutQuint,
            emph: Easing.OutBack,
            ov: 0.9,
            tab: "zoom",
            openScale: 0.88,
            openY: 0
        },
        {
            id: "hyperos",
            mul: 0.95,
            std: Easing.OutExpo,
            emph: Easing.OutBack,
            ov: 1.0,
            tab: "slideUp",
            openScale: 0.90,
            openY: 0
        },
        {
            id: "ios",
            mul: 1.1,
            std: Easing.OutQuart,
            emph: Easing.OutBack,
            ov: 1.3,
            tab: "slideX",
            openScale: 0.96,
            openY: 40
        },
        {
            id: "fluent",
            mul: 0.8,
            std: Easing.OutQuart,
            emph: Easing.OutCubic,
            ov: 0.0,
            tab: "slideUp",
            openScale: 0.98,
            openY: 24
        },
        {
            id: "macos",
            mul: 1.0,
            std: Easing.OutCubic,
            emph: Easing.OutBack,
            ov: 0.6,
            tab: "fade",
            openScale: 0.97,
            openY: 0
        },
        {
            id: "gnome",
            mul: 0.9,
            std: Easing.OutCubic,
            emph: Easing.OutCubic,
            ov: 0.0,
            tab: "slideX",
            openScale: 0.95,
            openY: 0
        },
        {
            id: "kde",
            mul: 0.85,
            std: Easing.OutQuad,
            emph: Easing.OutQuad,
            ov: 0.0,
            tab: "fade",
            openScale: 0.96,
            openY: 0
        },
        {
            id: "playful",
            mul: 1.3,
            std: Easing.OutBack,
            emph: Easing.OutBack,
            ov: 2.4,
            tab: "zoom",
            openScale: 0.70,
            openY: 0
        },
        {
            id: "minimal",
            mul: 0.6,
            std: Easing.OutQuad,
            emph: Easing.OutQuad,
            ov: 0.0,
            tab: "fade",
            openScale: 1.0,
            openY: 0
        },
        {
            id: "off",
            mul: 0.0,
            std: Easing.Linear,
            emph: Easing.Linear,
            ov: 0.0,
            tab: "none",
            openScale: 1.0,
            openY: 0
        }
    ]

    readonly property var sty: findById(stylePresets, stylePreset, 1)
    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)
    readonly property int nowHour: new Date(nowMs).getHours()
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? sysAccent : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color accent: {
        const c = baseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (dynamicColor)
            return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1);
        if (sty.id === "system" && accentMode !== "custom")
            return c;
        if (!isDark && l > 0.62)
            return Qt.hsla(h, s, 0.46, 1);
        if (isDark && l < 0.35)
            return Qt.hsla(h, s, 0.58, 1);
        return c;
    }
    readonly property var pal: {
        if (dynamicColor) {
            const h = Math.max(0, baseAccent.hslHue);
            return isDark ? {
                bg: Qt.hsla(h, 0.20, 0.075, 1),
                surface: Qt.hsla(h, 0.22, 0.15, 1),
                text: Qt.hsla(h, 0.25, 0.93, 1),
                dim: Qt.hsla(h, 0.12, 0.72, 1)
            } : {
                bg: Qt.hsla(h, 0.45, 0.965, 1),
                surface: Qt.hsla(h, 0.40, 0.905, 1),
                text: Qt.hsla(h, 0.30, 0.11, 1),
                dim: Qt.hsla(h, 0.12, 0.38, 1)
            };
        }
        if (sty.id === "system" && isDark)
            return {
                bg: sysBgBase,
                surface: sysBgCard,
                text: sysText,
                dim: sysSubtext
            };
        return isDark ? (sty.dark || { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }) : (sty.light || { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" });
    }

    function bgLuminance(c) {
        const col = Qt.lighter(c, 1.0);
        return 0.299 * col.r + 0.587 * col.g + 0.114 * col.b;
    }

    function adaptiveText(bgColor) {
        // Чем темнее фон — тем светлее текст, и наоборот (плавная инверсная кривая яркости)
        const rawL = bgLuminance(bgColor);
        const effL = rawL * panelAlpha + (isDark ? 0.06 : 0.22) * (1.0 - panelAlpha);
        if (effL < 0.50) {
            const outL = Math.max(0.88, Math.min(0.99, 0.99 - effL * 0.18));
            return Qt.hsla(0.10, 0.05, outL, 1.0);
        }
        const outL = Math.max(0.06, Math.min(0.20, 0.29 - effL * 0.23));
        return Qt.hsla(0.68, 0.12, outL, 1.0);
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: pal.surface
    readonly property color cAccent: accent
    readonly property color cText: fg
    readonly property color cSubtext: Qt.alpha(fg, 0.68)
    readonly property color cBorder: glass(fg, 0.14)
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#f38ba8"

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
        for (let i = 0; i < list.length; i++)
            if (list[i].id === id)
                return list[i];
        return list[fallbackIdx];
    }
    function inRange(h, from, to) {
        if (from === to)
            return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }
    function onColor(c) {
        const col = Qt.lighter(c, 1.0);
        return (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.62 ? "#101114" : "#ffffff";
    }
    function glass(c, alpha) {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)));
    }
    function r(n) {
        return Math.max(0, Math.round(n * rMul));
    }
    function fs(n) {
        return Math.max(8, Math.round(n * fontScale));
    }
    function dur(ms) {
        return Math.round(ms * durMul);
    }
    function applyUiCfg(d) {
        if (!d)
            return;
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i];
            if (d[k] !== undefined && d[k] !== null)
                root[k] = k === "stylePreset" && d[k] === "devx-system" ? "system" : d[k];
        }
    }

    FileView {
        id: uiCfgFile
        path: root.uiCfgPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.applyUiCfg(JSON.parse(text().trim() || "{}"));
            } catch (e) {}
        }
    }

    readonly property string denpaStatePath: Quickshell.env("HOME") + "/.config/quickshell/denpa-state.json"
    property var readerModes: ({})
    property var youtubeTags: ["#TECH", "#GAMING", "#MUSIC", "#DEV"]
    property real readerNightDim: 0.0
    property string readerFitMode: "width"
    property bool autoNextEpisode: false
    property bool zenReader: false
    property bool extensionsOpen: false
    property int extensionUpdatesCount: 0
    readonly property bool isZen: showPreview && isReader && (zenReader || expanded)

    function onExtensionsMutated() {
        let next = Object.assign({}, modeCache);
        delete next["manga"];
        delete next["manhwa"];
        modeCache = next;
    }

    function readerModeFor(book) {
        if (!book)
            return "rtl";
        const saved = readerModes[String(book.id)];
        if (saved === "strip" || saved === "rtl" || saved === "ltr" || saved === "double")
            return saved;
        return book.universe === "manhwa" ? "strip" : "rtl";
    }

    function setReaderModeFor(bookId, mode) {
        if (!bookId)
            return;
        let next = Object.assign({}, readerModes);
        next[String(bookId)] = mode;
        readerModes = next;
        saveDenpaState();
    }

    function applyDenpaState(raw) {
        try {
            const d = JSON.parse((raw || "").trim() || "{}");
            if (d.readerModes && typeof d.readerModes === "object")
                readerModes = d.readerModes;
            if (Array.isArray(d.youtubeTags) && d.youtubeTags.length > 0)
                youtubeTags = d.youtubeTags;
            if (typeof d.readerNightDim === "number")
                readerNightDim = Math.max(0, Math.min(0.5, d.readerNightDim));
            if (d.readerFitMode === "width" || d.readerFitMode === "height")
                readerFitMode = d.readerFitMode;
            if (typeof d.autoNextEpisode === "boolean")
                autoNextEpisode = d.autoNextEpisode;
        } catch (e) {}
    }

    function saveDenpaState() {
        const payload = JSON.stringify({
            readerModes: readerModes,
            youtubeTags: youtubeTags,
            readerNightDim: readerNightDim,
            readerFitMode: readerFitMode,
            autoNextEpisode: autoNextEpisode
        });
        Quickshell.execDetached([
            "sh", "-c",
            "DIR=$(dirname \"$1\"); mkdir -p \"$DIR\" && TMP=\"${1}.tmp.$$\" && printf '%s' \"$2\" > \"$TMP\" && mv -f \"$TMP\" \"$1\"",
            "sh", root.denpaStatePath, payload
        ]);
    }

    FileView {
        id: denpaStateFile
        path: root.denpaStatePath
        blockLoading: true
        onLoaded: root.applyDenpaState(text())
    }

    Component.onCompleted: {
        uiCfgFile.reload();
        denpaStateFile.reload();
        applyDenpaState(denpaStateFile.text());
        nowMs = Date.now();
    }

    property bool overlayVisible: false
    property string helperPath: decodeURIComponent(Qt.resolvedUrl("../../scripts/yt_helper.py").toString().replace(/^file:\/\//, ""))

    property string activeTab: "recs"
    property string layoutMode: "grid"      // "row" | "grid" | "dual" | "split" | "magazine"
    property bool showSidebar: true
    property bool showPreview: true
    property bool isPinned: false
    property bool keybindsOpen: false
    property string capturingAction: ""
    property string keybindConflict: ""

    property string selectedChannelId: ""
    property string qualityPreset: "1080p"
    property string cookieBrowser: "zen"
    property int currentIndex: -1
    property bool isLoading: false
    property bool isResolvingStream: false
    property bool isDownloading: false
    property string errorText: ""

    property real inlineVolume: 1.0
    property string inlineTitle: ""
    property bool inlineHasMedia: inlinePlayer.playbackState !== MediaPlayer.StoppedState

    property var mpvState: ({
            "running": false,
            "paused": false,
            "pos": 0,
            "dur": 0,
            "posStr": "0:00",
            "durStr": "0:00",
            "volume": 100,
            "speed": 1.0,
            "hasVideo": true,
            "title": ""
        })

    property var videosList: []
    property var subsList: []
    property var keybinds: ({
            "play": "Return",
            "pip": "P",
            "audio": "A",
            "download": "D",
            "browser": "B",
            "search": "/",
            "pin": "T",
            "toggleSidebar": "[",
            "togglePreview": "]"
        })

    readonly property var defaultKeybinds: ({
            "play": "Return",
            "pip": "P",
            "audio": "A",
            "download": "D",
            "browser": "B",
            "search": "/",
            "pin": "T",
            "toggleSidebar": "[",
            "togglePreview": "]"
        })

    readonly property var browsers: ["default", "zen", "firefox", "brave", "chromium", "vivaldi"]
    readonly property var selectedVideo: (currentIndex >= 0 && currentIndex < videosList.length) ? videosList[currentIndex] : null

    visible: overlayVisible || mainPanel.opacity > 0.01
    color: "transparent"

    WlrLayershell.namespace: "devx-youtube"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? (isPinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive) : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // IPC регистрируется в shell.qml для ленивой загрузки (экономия RAM)

    MediaPlayer {
        id: inlinePlayer
        objectName: "inlinePlayer"
        onTracksChanged: {
            if (!root.playingAnime)
                return;
            if (audioTracks.length > 1)
                activeAudioTrack = root.dubbed ? 1 : 0;
            if (subtitleTracks.length)
                activeSubtitleTrack = root.dubbed ? -1 : 0;
        }
        audioOutput: AudioOutput {
            id: inlineAudio
            volume: root.inlineVolume
        }
        videoOutput: playerCtrlCard.inlineVideoOut
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia && root.playingAnime !== "" && root.autoNextEpisode && root.episodeIndex + 1 < root.episodes.length) {
                root.episodeIndex++;
                root.playInline(root.selectedVideo);
            }
        }
        onErrorOccurred: (err, errStr) => {
            root.errorText = "Player: " + errStr;
        }
    }

    function fmtMs(ms) {
        if (!ms || ms <= 0)
            return "0:00";
        var total = Math.floor(ms / 1000);
        var h = Math.floor(total / 3600);
        var m = Math.floor((total % 3600) / 60);
        var s = total % 60;
        var pad = n => n < 10 ? "0" + n : "" + n;
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(s)) : (m + ":" + pad(s));
    }

    function open() {
        overlayVisible = true;
        errorText = "";
        loadKeybinds();
        pollMpvStatus();
        if (videosList.length === 0) {
            refresh("");
            loadSubsSilent();
        }
        if (!modeCache["youtube"] && mediaUniverse !== "youtube") {
            request(["recs"], data => {
                if (data && data.items && data.items.length)
                    modeCache["youtube"] = data.items;
            });
        }
        keyScope.forceActiveFocus();
    }

    function close() {
        keybindsOpen = false;
        capturingAction = "";
        overlayVisible = false;
    }

    function toggle() {
        if (overlayVisible)
            close();
        else
            open();
    }

    onCurrentIndexChanged: if (currentIndex >= 0)
        Qt.callLater(() => feed.positionViewAtIndex(Math.floor(currentIndex / columns), ListView.Contain))
    Timer {
        interval: 60000
        running: root.overlayVisible
        repeat: true
        onTriggered: {
            root.nowMs = Date.now();
        }
    }
    property string mediaUniverse: "mix"
    readonly property var modes: ["mix", "youtube", "anime", "manga", "manhwa"]
    readonly property var modeNames: ["DENPA MIX", "YT // STREET", "ANIME // SHIBUYA", "MANGA // JUMP", "MANHWA // SEOUL"]
    readonly property int modeIndex: Math.max(0, modes.indexOf(mediaUniverse))
    readonly property bool motion: !perfMode && !reduceMotion && durMul > 0
    readonly property var layerColors: [cBgBase, isDark ? "#111215" : "#EFECE6", isDark ? "#0D0B14" : "#F8EEF2", isDark ? "#121215" : "#F5EFE0", isDark ? "#090B10" : "#EDF2F8"]
    readonly property color bg: layerColors[modeIndex]
    readonly property real bgLum: bgLuminance(bg) * panelAlpha + (isDark ? 0.06 : 0.22) * (1.0 - panelAlpha)
    readonly property bool night: bgLum < 0.50
    readonly property color fg: adaptiveText(bg)
    readonly property color pop: [cAccent, "#EA4335", "#FF4D6D", "#E60012", "#3B82F6"][modeIndex]
    readonly property var paints: ["#EA4335", "#4285F4", "#FBBC05", "#34A853"]
    readonly property bool isReader: ["manga", "manhwa"].includes(selectedVideo?.universe || "")
    readonly property bool isAnime: selectedVideo?.universe === "anime"
    readonly property var episodes: isAnime ? selectedVideo.episodes || [] : []
    property int episodeIndex: 0
    property int weekday: -1
    property bool expanded: false
    property bool dubbed: false
    property int feedToken: 0
    property int streamToken: 0
    property string playingAnime: ""
    property string heading: "Discover"
    property string notice: ""
    property var modeCache: ({})
    property var modeCacheTs: ({})
    property bool tagMode: false
    property string libraryFilter: "all" // "all" | "unread" | "inprogress" | "downloaded" | "browse"
    property string selectedCategoryId: ""
    property var suwayomiCategories: []
    property int downloadQueueCount: 0
    readonly property var continueItems: {
        if (cardProgressRev < 0) return [];
        return (videosList || []).filter(v => v && v.progress > 0 && v.progress < 1).slice(0, 5);
    }

    function loadSuwayomiMeta() {
        request(["suwayomi-categories"], data => {
            if (data && Array.isArray(data.items))
                suwayomiCategories = data.items;
            else if (data && Array.isArray(data.categories))
                suwayomiCategories = data.categories;
        });
        request(["suwayomi-download-status"], data => {
            if (data && typeof data.queueSize === "number")
                downloadQueueCount = data.queueSize;
            else if (data && Array.isArray(data.queue))
                downloadQueueCount = data.queue.length;
        });
    }

    function applyLibraryFilter(filterKey, label) {
        libraryFilter = filterKey || "all";
        selectedCategoryId = "";
        heading = label || "Reading shelf";
        if (libraryFilter === "browse") {
            const q = searchInput.text.trim();
            if (q !== "") {
                runHelper(["suwayomi-source-search", q], data => {
                    videosList = data.items || [];
                    currentIndex = videosList.length ? 0 : -1;
                    triggerFeedReveal();
                });
            } else {
                runHelper(["suwayomi-source-list"], data => {
                    videosList = data.items || [];
                    currentIndex = videosList.length ? 0 : -1;
                    if (!videosList.length)
                        notice = "Type a query in Search to browse Suwayomi sources";
                    triggerFeedReveal();
                });
            }
            return;
        }
        const applyFrom = sourceList => {
            let list = (sourceList || []).slice();
            if (libraryFilter === "unread")
                list = list.filter(v => (v.unread || 0) > 0);
            else if (libraryFilter === "inprogress")
                list = list.filter(v => (v.progress || 0) > 0 && (v.progress || 0) < 1);
            else if (libraryFilter === "downloaded")
                list = list.filter(v => Boolean(v.isDownloaded) || (v.downloadedCount || 0) > 0);
            videosList = list;
            currentIndex = list.length ? 0 : -1;
        };
        const cached = modeCache[mediaUniverse];
        if (!cached || !cached.length || libraryFilter === "all") {
            refresh("");
        } else {
            applyFrom(cached);
        }
    }

    function applyCategoryFilter(cat) {
        if (!cat)
            return;
        libraryFilter = "category";
        selectedCategoryId = String(cat.id);
        heading = cat.name || "Category";
        const cached = modeCache[mediaUniverse] || [];
        const ids = Array.isArray(cat.mangaIds) ? cat.mangaIds.map(String) : [];
        if (ids.length > 0 && cached.length > 0) {
            videosList = cached.filter(v => ids.includes(String(v.id)));
            currentIndex = videosList.length ? 0 : -1;
        } else {
            refresh("");
        }
    }

    function addMangaToLibrary(item) {
        if (!item || !item.id)
            return;
        request(["suwayomi-manga-add", String(item.id)], data => {
            if (data && data.error) {
                errorText = data.error;
                return;
            }
            notice = "Added to library: " + (item.title || item.id);
            onExtensionsMutated();
        });
    }
    readonly property int columns: layoutMode === "row" || layoutMode === "magazine" ? 1 : (layoutMode === "dual" || layoutMode === "split" ? 2 : Math.max(1, Math.min(4, Math.floor(feed.width / 190))))
    onSelectedVideoChanged: {
        if (isResolvingStream) {
            streamToken++;
            isResolvingStream = false;
        }

        episodeIndex = 0;
        if (!isReader) {
            expanded = false;
            zenReader = false;
        }
        if (isReader) {
            inlinePlayer.stop();
            streamToken++;
            isResolvingStream = false;
        }
    }
    property int cardProgressRev: 0
    function setSearchText(val) {
        searchInput.text = val || "";
    }
    function clearSearch() {
        searchInput.clear();
    }
    function updateRead(id, universe, deltaUnread) {
        const targetUni = universe || (selectedVideo ? selectedVideo.universe : "");
        const step = deltaUnread !== undefined ? deltaUnread : -1;
        const applyTo = list => {
            if (!Array.isArray(list))
                return -1;
            const idx = list.findIndex(v => v && v.id === id && (!targetUni || v.universe === targetUni));
            if (idx < 0)
                return -1;
            const v = list[idx];
            const total = v.total || 0;
            const nextUnread = Math.max(0, total > 0 ? Math.min(total, (v.unread || 0) + step) : Math.max(0, (v.unread || 0) + step));
            v.unread = nextUnread;
            v.progress = total ? (total - nextUnread) / total : 1;
            v.duration = "CH. " + (total - nextUnread) + " / " + total;
            return idx;
        };
        const i = applyTo(videosList);
        if (targetUni && modeCache[targetUni] && modeCache[targetUni] !== videosList)
            applyTo(modeCache[targetUni]);
        cardProgressRev++;
        if (i >= 0)
            progressChangedForCard(i);
        if ((mediaUniverse === "manga" || mediaUniverse === "manhwa") && (libraryFilter === "unread" || libraryFilter === "inprogress" || libraryFilter === "downloaded")) {
            applyLibraryFilter(libraryFilter, heading);
        }
    }
    signal progressChangedForCard(int idx)
    Component {
        id: processFactory
        Process {
            id: job
            property var done
            property bool finished: false
            property string outBuf: ""
            property string errBuf: ""
            function finish() {
                if (finished)
                    return;
                finished = true;
                let data;
                const raw = (outBuf || "").trim();
                if (raw !== "") {
                    try {
                        data = JSON.parse(raw);
                    } catch (e) {
                        data = {
                            error: errBuf !== "" ? errBuf : ("Invalid JSON from yt_helper.py: " + raw.slice(0, 140))
                        };
                    }
                } else {
                    data = {
                        error: errBuf !== "" ? errBuf : "No response from yt_helper.py"
                    };
                }
                try {
                    if (job.done)
                        job.done(data);
                } finally {
                    job.destroy();
                }
            }
            stdout: StdioCollector {
                onStreamFinished: {
                    job.outBuf = this.text || "";
                    job.finish();
                }
            }
            stderr: StdioCollector {
                onStreamFinished: {
                    job.errBuf = (this.text || "").trim();
                }
            }
            onExited: Qt.callLater(job.finish)
        }
    }
    function request(args, callback) {
        const task = processFactory.createObject(root, {
            command: ["python3", helperPath].concat(args),
            done: callback
        });
        task.running = true;
    }
    function runHelper(args, callback) {
        const ticket = ++feedToken;
        isLoading = true;
        errorText = "";
        notice = "";
        request(args, data => {
            if (ticket !== feedToken)
                return;
            isLoading = false;
            if (data.error) {
                errorText = data.error;
                return;
            }
            if (data.offline)
                notice = "Suwayomi offline  •  127.0.0.1:4567";
            else if (data.warnings)
                notice = data.warnings.join("   /   ");
            callback(data);
        });
    }
    function triggerFeedReveal() {
        feed.contentY = 0;
        feedRevealAnim.restart();
    }
    function switchMode(kind) {
        if (typeof kind === "number")
            kind = modes[kind] || "mix";
        if (!modes.includes(kind))
            kind = "mix";
        mediaUniverse = kind;
        weekday = -1;
        expanded = false;
        extensionsOpen = false;
        libraryFilter = "all";
        selectedCategoryId = "";
        searchInput.clear();
        keyScope.forceActiveFocus();
        if (kind === "manga" || kind === "manhwa")
            loadSuwayomiMeta();
        const cached = modeCache[kind];
        if (cached && cached.length > 0) {
            videosList = cached;
            currentIndex = 0;
            activeTab = "recs";
            selectedChannelId = "";
            heading = ["Daily shuffle", "Street picks", "Trending now", "Reading shelf", "[SYSTEM // NEW CHAPTER]"][modeIndex];
            triggerFeedReveal();
            const ts = modeCacheTs[kind] || 0;
            if ((Date.now() - ts) > 150000) {
                refreshSilent(kind);
            }
            return;
        }
        videosList = [];
        currentIndex = -1;
        refresh("");
    }
    function refresh(query) {
        const q = query.trim(), kind = mediaUniverse;
        selectedChannelId = "";
        activeTab = q ? "search" : "recs";
        heading = q || ["Daily shuffle", "Street picks", "Trending now", "Reading shelf", "[SYSTEM // NEW CHAPTER]"][modeIndex];
        let args;
        if (kind === "youtube")
            args = q ? ["search", q, "30"] : ["recs"];
        else if (kind === "mix")
            args = q ? ["denpa-mix", q] : ["denpa-mix"];
        else if (kind === "anime") {
            args = q ? ["anime-search", q] : weekday >= 0 ? ["anime-schedule", String(weekday)] : ["anime-feed"];
            if (!q && weekday >= 0)
                heading = "ON AIR  /  " + ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"][weekday];
        } else if (libraryFilter === "browse" && q !== "")
            args = ["suwayomi-source-search", q];
        else
            args = ["suwayomi-library"];
        runHelper(args, data => {
            let list = data.items || [];
            if ((kind === "manga" || kind === "manhwa") && libraryFilter !== "browse") {
                list = list.filter(v => v.universe === kind && v.title.toLowerCase().includes(q.toLowerCase()));
                if (!q && weekday < 0) {
                    modeCache[kind] = list;
                    modeCacheTs[kind] = Date.now();
                }
                if (libraryFilter === "unread")
                    list = list.filter(v => (v.unread || 0) > 0);
                else if (libraryFilter === "inprogress")
                    list = list.filter(v => (v.progress || 0) > 0 && (v.progress || 0) < 1);
                else if (libraryFilter === "downloaded")
                    list = list.filter(v => Boolean(v.isDownloaded) || (v.downloadedCount || 0) > 0);
            } else if (!q && weekday < 0) {
                modeCache[kind] = list;
                modeCacheTs[kind] = Date.now();
            }
            videosList = list;
            currentIndex = list.length ? 0 : -1;
            triggerFeedReveal();
        });
    }
    function refreshSilent(kind) {
        let args = kind === "youtube" ? ["recs"] : (kind === "mix" ? ["denpa-mix"] : (kind === "anime" ? ["anime-feed"] : ["suwayomi-library"]));
        request(args, data => {
            if (!data || data.error || !Array.isArray(data.items))
                return;
            let list = data.items;
            if (kind === "manga" || kind === "manhwa")
                list = list.filter(v => v.universe === kind);
            modeCache[kind] = list;
            modeCacheTs[kind] = Date.now();
            if (mediaUniverse === kind && activeTab === "recs" && libraryFilter === "all" && !searchInput.text.trim()) {
                const prevId = selectedVideo ? selectedVideo.id : "";
                videosList = list;
                const keepIdx = prevId ? list.findIndex(v => v.id === prevId) : 0;
                currentIndex = keepIdx >= 0 ? keepIdx : (list.length ? 0 : -1);
            }
        });
    }
    function runSearch(query) {
        weekday = -1;
        refresh(query);
    }
    function sourceFor(video) {
        if (!video || isReader)
            return "";
        if (video.universe !== "anime")
            return video.url;
        const e = episodes[episodeIndex];
        const url = e ? (dubbed ? e.dub : e.sub) || e.url : "";
        if (!url)
            errorText = "No episode link. Open AniList or add a source in denpa-anime.json";
        return url || "";
    }
    function beginVideo(v) {
        streamToken++;
        inlinePlayer.stop();
        isResolvingStream = false;
        errorText = "";
        playingAnime = v.universe === "anime" ? v.id : "";
        inlineTitle = v.title;
        showPreview = true;
        if (!v.isLocal)
            request(["add-history", JSON.stringify(v)], () => {});
    }
    function playInline(v) {
        const url = sourceFor(v);
        if (!url)
            return;
        beginVideo(v);
        if (mpvState.running)
            sendMpv("quit", "");
        if (v.isLocal) {
            inlinePlayer.source = "file://" + url.split("/").map(encodeURIComponent).join("/");
            inlinePlayer.play();
            return;
        }
        isResolvingStream = true;
        const token = streamToken;
        request(["stream-url", url, qualityPreset], data => {
            if (token !== streamToken)
                return;
            isResolvingStream = false;
            if (data.streamUrl) {
                inlinePlayer.source = data.streamUrl;
                inlinePlayer.play();
            } else
                errorText = data.error || "Stream unavailable";
        });
    }
    function playExternalMpv(v, mode) {
        const url = sourceFor(v);
        if (!url)
            return;
        beginVideo(v);
        request(["play", url, mode, qualityPreset, v.title, isAnime ? (dubbed ? "dub" : "sub") : "auto"], data => {
            if (data.error) {
                errorText = data.error;
                return;
            }
            mpvPollDelay.restart();
            if (!isAnime && mode !== "audio" && !isPinned)
                close();
        });
    }
    function downloadVideo(v) {
        if (!v || v.isLocal || isDownloading)
            return;
        const url = sourceFor(v);
        if (!url)
            return;
        isDownloading = true;
        errorText = "";
        dlProc.command = ["python3", helperPath, "download", url, qualityPreset];
        dlProc.running = true;
    }
    function seek(seconds) {
        if (inlineHasMedia)
            inlinePlayer.position = Math.max(0, Math.min(inlinePlayer.duration, inlinePlayer.position + seconds * 1000));
        else if (mpvState.running)
            sendMpv("seek", seconds);
    }
    function togglePlayback() {
        if (inlineHasMedia) {
            if (inlinePlayer.playbackState === MediaPlayer.PlayingState)
                inlinePlayer.pause();
            else
                inlinePlayer.play();
        } else if (mpvState.running)
            sendMpv("toggle-pause", "");
        else
            playInline(selectedVideo);
    }
    Timer {
        interval: 10000
        repeat: true
        running: root.inlineHasMedia && root.playingAnime !== "" && inlinePlayer.duration > 0
        onTriggered: {
            const value = inlinePlayer.position / inlinePlayer.duration;
            root.request(["anime-progress", root.playingAnime, String(value)], () => {});
            const idx = root.videosList.findIndex(v => v.universe === "anime" && v.id === root.playingAnime);
            if (idx >= 0) {
                root.videosList[idx].progress = value;
                root.cardProgressRev++;
                root.progressChangedForCard(idx);
            }
        }
    }
    function loadKeybinds() {
        kbProc.command = ["python3", helperPath, "get-keybinds"];
        kbProc.running = true;
    }

    function saveKeybinds(newKb) {
        keybinds = newKb;
        kbSaveProc.command = ["python3", helperPath, "save-keybinds", JSON.stringify(newKb)];
        kbSaveProc.running = true;
    }

    function loadSubsSilent() {
        subsProc.command = ["python3", helperPath, "subs"];
        subsProc.running = true;
    }

    function loadRecs(forceRefresh) {
        activeTab = "recs";
        selectedChannelId = "";
        var args = forceRefresh ? ["recs", "--refresh"] : ["recs"];
        runHelper(args, function (data) {
            if (data.browser)
                cookieBrowser = data.browser;
            videosList = data.items || [];
            currentIndex = videosList.length > 0 ? 0 : -1;
            triggerFeedReveal();
        });
    }

    function loadLocal() {
        heading = "Local MP4";
        activeTab = "local";
        selectedChannelId = "";
        runHelper(["local"], function (data) {
            videosList = data.items || [];
            currentIndex = videosList.length > 0 ? 0 : -1;
            triggerFeedReveal();
        });
    }

    function cycleBrowser() {
        var idx = browsers.indexOf(cookieBrowser);
        var next = browsers[(idx + 1) % browsers.length];
        cookieBrowser = next;
        browserProc.command = ["python3", helperPath, "set-browser", next];
        browserProc.running = true;
    }

    function loadFeed() {
        activeTab = "feed";
        selectedChannelId = "";
        runHelper(["feed"], function (data) {
            subsList = data.subs || [];
            if (data.browser)
                cookieBrowser = data.browser;
            videosList = data.items || [];
            currentIndex = videosList.length > 0 ? 0 : -1;
            triggerFeedReveal();
        });
    }

    function loadChannel(sub) {
        activeTab = "feed";
        heading = sub.title || sub.name;
        selectedChannelId = sub.id;
        runHelper(["channel", sub.url, "25"], function (data) {
            videosList = data.items || [];
            currentIndex = videosList.length > 0 ? 0 : -1;
            triggerFeedReveal();
        });
    }

    function loadHistory() {
        heading = "History";
        activeTab = "history";
        selectedChannelId = "";
        runHelper(["history"], function (data) {
            videosList = data.items || [];
            currentIndex = videosList.length > 0 ? 0 : -1;
            triggerFeedReveal();
        });
    }

    function clearHistory() {
        runHelper(["clear-history"], function (data) {
            videosList = [];
            currentIndex = -1;
        });
    }

    function addSubscription(input) {
        var val = input.trim();
        if (!val)
            return;
        runHelper(["add-sub", val], function (data) {
            subsList = data.subs || [];
            if (sidebar && sidebar.addChannelInput) sidebar.addChannelInput.text = "";
            loadFeed();
        });
    }

    function removeSubscription(chId) {
        runHelper(["remove-sub", chId], function (data) {
            subsList = data.subs || [];
            if (selectedChannelId === chId)
                loadFeed();
        });
    }

    function sendMpv(action, arg) {
        mpvCmdProc.command = arg !== undefined && arg !== "" ? ["python3", helperPath, "mpv-cmd", action, String(arg)] : ["python3", helperPath, "mpv-cmd", action];
        mpvCmdProc.running = true;
    }

    function pollMpvStatus() {
        if (!mpvStatusProc.running) {
            mpvStatusProc.command = ["python3", helperPath, "mpv-status"];
            mpvStatusProc.running = true;
        }
    }

    function openInBrowser(video) {
        if (!video || video.isLocal)
            return;
        Quickshell.execDetached([cookieBrowser === "default" ? "xdg-open" : cookieBrowser, video.url]);
        if (!root.isPinned)
            close();
    }

    function eventToKeyName(event) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            return "Return";
        if (event.key === Qt.Key_Space)
            return "Space";
        if (event.key >= Qt.Key_A && event.key <= Qt.Key_Z)
            return String.fromCharCode(65 + (event.key - Qt.Key_A));
        if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9)
            return String.fromCharCode(48 + (event.key - Qt.Key_0));
        if (event.key === Qt.Key_Slash)
            return "/";
        if (event.key === Qt.Key_BracketLeft)
            return "[";
        if (event.key === Qt.Key_BracketRight)
            return "]";
        if (event.key === Qt.Key_PageUp)
            return "PageUp";
        if (event.key === Qt.Key_PageDown)
            return "PageDown";
        if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 33) {
            return event.text.toUpperCase();
        }
        return "";
    }

    function matchesKey(event, actionName) {
        var target = (keybinds[actionName] || "").toUpperCase();
        if (!target)
            return false;
        return eventToKeyName(event).toUpperCase() === target;
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.overlayVisible && !root.isReader
        onTriggered: root.pollMpvStatus()
    }

    Timer {
        id: mpvPollDelay
        interval: 600
        repeat: false
        onTriggered: root.pollMpvStatus()
    }

    Process {
        id: mpvStatusProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text);
                    if (parsed && parsed.running !== undefined)
                        root.mpvState = parsed;
                } catch (e) {}
            }
        }
    }

    Process {
        id: mpvCmdProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text);
                    if (parsed.status)
                        root.mpvState = parsed.status;
                    else if (parsed.running === false)
                        root.mpvState = ({
                                "running": false,
                                "paused": false,
                                "pos": 0,
                                "dur": 0,
                                "posStr": "0:00",
                                "durStr": "0:00",
                                "volume": 100,
                                "speed": 1.0,
                                "hasVideo": true,
                                "title": ""
                            });
                } catch (e) {}
            }
        }
    }

    Process {
        id: kbProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var p = JSON.parse(this.text);
                    if (p.keybinds)
                        root.keybinds = p.keybinds;
                } catch (e) {}
            }
        }
    }
    Process {
        id: kbSaveProc
        running: false
    }
    Process {
        id: subsProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var p = JSON.parse(this.text);
                    if (p.subs)
                        root.subsList = p.subs;
                    if (p.browser)
                        root.cookieBrowser = p.browser;
                } catch (e) {}
            }
        }
    }
    Process {
        id: browserProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.notice = "Browser: " + root.cookieBrowser;
                if (root.mediaUniverse === "youtube" && root.activeTab === "recs")
                    root.loadRecs(true);
            }
        }
    }
    Process {
        id: dlProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.isDownloading = false;
                try {
                    var p = JSON.parse(this.text);
                    if (p.error)
                        root.errorText = p.error;
                    else if (p.filename) {
                        root.notice = "MP4  /  " + p.filename;
                        if (root.activeTab === "local")
                            root.loadLocal();
                    }
                } catch (e) {
                    root.errorText = "Download error";
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, overlayVisible ? (root.isPinned ? 0.0 : 0.18) : 0.0)
        Behavior on color {
            ColorAnimation {
                duration: root.motion ? root.dur(220) : 0
                easing.type: Easing.OutCubic
            }
        }
        MouseArea {
            anchors.fill: parent
            enabled: !root.isPinned
            onClicked: root.close()
        }
    }

    function focusPanel() {
        keyScope.forceActiveFocus();
    }
    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (root.capturingAction !== "") {
                if (event.key === Qt.Key_Escape) {
                    root.capturingAction = "";
                    event.accepted = true;
                    return;
                }
                var kname = root.eventToKeyName(event);
                if (kname !== "") {
                    var conflictAction = "";
                    var kbKeys = Object.keys(root.keybinds || {});
                    for (var ci = 0; ci < kbKeys.length; ci++) {
                        if (kbKeys[ci] !== root.capturingAction && String(root.keybinds[kbKeys[ci]] || "").toUpperCase() === kname.toUpperCase()) {
                            conflictAction = kbKeys[ci];
                            break;
                        }
                    }
                    root.keybindConflict = conflictAction !== "" ? ("Conflict: '" + kname + "' is already assigned to '" + conflictAction + "'") : "";
                    var updated = Object.assign({}, root.keybinds);
                    updated[root.capturingAction] = kname;
                    root.saveKeybinds(updated);
                    root.capturingAction = "";
                }
                event.accepted = true;
                return;
            }

            if (event.key === Qt.Key_Escape) {
                if (root.zenReader) {
                    root.zenReader = false;
                    root.expanded = false;
                } else if (root.expanded)
                    root.expanded = false;
                else if (root.extensionsOpen)
                    root.extensionsOpen = false;
                else if (root.keybindsOpen)
                    root.keybindsOpen = false;
                else
                    root.close();
                event.accepted = true;
                return;
            }

            if (searchInput.activeFocus || (sidebar && sidebar.addChannelInput && sidebar.addChannelInput.activeFocus) || root.keybindsOpen || reader.hasInputFocus || (extensionsPanel && extensionsPanel.hasInputFocus))
                return;
            // Переключение вселенных: Ctrl+Tab / Ctrl+Shift+Tab и 1–5
            if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                    root.switchMode((root.modeIndex - 1 + root.modes.length) % root.modes.length);
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_Tab) {
                    root.switchMode((root.modeIndex + 1) % root.modes.length);
                    event.accepted = true;
                    return;
                }
            }
            if (!(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && !(root.showPreview && root.isReader && root.isZen)) {
                if (event.key >= Qt.Key_1 && event.key <= Qt.Key_5) {
                    root.switchMode(event.key - Qt.Key_1);
                    event.accepted = true;
                    return;
                }
            }
            if (root.showPreview && root.isReader) {
                const shift = Boolean(event.modifiers & Qt.ShiftModifier);
                const ctrl = Boolean(event.modifiers & Qt.ControlModifier);
                if (!ctrl) {
                    if (event.key === Qt.Key_PageDown || (event.key === Qt.Key_Space && !shift)) {
                        reader.turn(1);
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_PageUp || (event.key === Qt.Key_Space && shift)) {
                        reader.turn(-1);
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_J) {
                        reader.turn(1);
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_K) {
                        reader.turn(-1);
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_H) {
                        reader.turn(reader.isRtl ? 1 : -1);
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_L) {
                        reader.turn(reader.isRtl ? -1 : 1);
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_BracketLeft) {
                        reader.stepChapter(-1);
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_BracketRight) {
                        reader.stepChapter(1);
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_F) {
                        root.zenReader = !root.zenReader;
                        root.expanded = root.zenReader;
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_M) {
                        reader.toggleCurrentRead();
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_0) {
                        reader.resetZoom();
                        event.accepted = true;
                        return;
                    }
                    const delta = reader.vertical
                        ? (event.key === Qt.Key_Down ? 1 : event.key === Qt.Key_Up ? -1 : 0)
                        : (event.key === Qt.Key_Left ? (reader.isRtl ? 1 : -1) : event.key === Qt.Key_Right ? (reader.isRtl ? -1 : 1) : 0);
                    if (delta) {
                        reader.turn(delta);
                        event.accepted = true;
                        return;
                    }
                }
            }
            if (!root.isReader && event.key === Qt.Key_Space && (root.inlineHasMedia || root.mpvState.running)) {
                if (!root.inlineHasMedia && root.mpvState.running)
                    root.sendMpv("toggle-pause", "");
                else if (inlinePlayer.playbackState === MediaPlayer.PlayingState)
                    inlinePlayer.pause();
                else
                    inlinePlayer.play();
                event.accepted = true;
                return;
            }
            if (root.matchesKey(event, "search")) {
                searchInput.forceActiveFocus();
                event.accepted = true;
            } else if (event.key === Qt.Key_Down) {
                var cols = root.columns;
                if (root.currentIndex + cols < root.videosList.length)
                    root.currentIndex += cols;
                event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                var colsU = root.columns;
                if (root.currentIndex - colsU >= 0)
                    root.currentIndex -= colsU;
                event.accepted = true;
            } else if (event.key === Qt.Key_Right && (root.layoutMode === "grid" || root.layoutMode === "dual" || root.layoutMode === "split")) {
                if (root.currentIndex + 1 < root.videosList.length)
                    root.currentIndex++;
                event.accepted = true;
            } else if (event.key === Qt.Key_Left && (root.layoutMode === "grid" || root.layoutMode === "dual" || root.layoutMode === "split")) {
                if (root.currentIndex > 0)
                    root.currentIndex--;
                event.accepted = true;
            } else if (root.matchesKey(event, "play")) {
                root.playInline(root.selectedVideo);
                event.accepted = true;
            } else if (root.matchesKey(event, "pip")) {
                root.playExternalMpv(root.selectedVideo, "pip");
                event.accepted = true;
            } else if (root.matchesKey(event, "audio")) {
                root.playExternalMpv(root.selectedVideo, "audio");
                event.accepted = true;
            } else if (root.matchesKey(event, "download")) {
                root.downloadVideo(root.selectedVideo);
                event.accepted = true;
            } else if (root.matchesKey(event, "browser")) {
                root.openInBrowser(root.selectedVideo);
                event.accepted = true;
            } else if (root.matchesKey(event, "pin")) {
                root.isPinned = !root.isPinned;
                event.accepted = true;
            } else if (root.matchesKey(event, "toggleSidebar")) {
                root.showSidebar = !root.showSidebar;
                event.accepted = true;
            } else if (root.matchesKey(event, "togglePreview")) {
                root.expanded = false;
                root.showPreview = !root.showPreview;
                event.accepted = true;
            }
        }

        Rectangle {
            id: mainPanel
            readonly property real designW: 1280
            readonly property real designH: 770
            readonly property real fitScale: Math.max(0.42, Math.min((parent.width - 32) / designW, (parent.height - 32) / designH, root.winScale))
            anchors.centerIn: parent
            width: designW
            height: designH
            radius: root.r(22)
            color: Qt.alpha(root.cBgBase, root.panelAlpha)
            border.width: 1
            border.color: Qt.alpha(root.cAccent, root.isPinned ? 0.55 : 0.28)
            clip: true
            Behavior on color {
                ColorAnimation {
                    duration: root.motion ? root.dur(220) : 0
                }
            }

            opacity: root.overlayVisible ? 1.0 : 0.0
            scale: ((root.animWindow && !root.overlayVisible) ? root.mot.openScale : 1.0) * fitScale
            transformOrigin: Item.Center
            transform: Translate {
                y: (root.animWindow && !root.overlayVisible) ? root.mot.openY : 0
                Behavior on y {
                    NumberAnimation {
                        duration: root.motion ? root.dur(300) : 0
                        easing.type: root.easeStd
                    }
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: root.motion ? root.dur(220) : 0
                    easing.type: root.easeStd
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: root.motion ? root.dur(320) : 0
                    easing.type: root.easeEmph
                    easing.overshoot: root.overshoot
                }
            }

            MouseArea {
                anchors.fill: parent
            }

            // Единый слой TikTok Edit × Manga (RGB лучи, видоискатели, полутона, катана-блик)
            MangaEditChrome_UI {
                id: ytEditChrome
                accent: root.cAccent
                radius: mainPanel.radius
                isDark: root.isDark
                perfMode: root.perfMode
                fxEnabled: root.motion
                durMul: root.durMul
                tagText: "DEVX // DENPA"
                showAmbient: false
                z: 88
                Connections {
                    target: root
                    function onOverlayVisibleChanged() {
                        if (root.overlayVisible) ytEditChrome.triggerImpact();
                    }
                    function onModeIndexChanged() {
                        if (root.overlayVisible) ytEditChrome.triggerChromaOnly();
                    }
                }
            }

            Repeater {
                model: 5
                delegate: Rectangle {
                    id: layerBg
                    required property int index
                    anchors.fill: parent
                    color: Qt.alpha(root.layerColors[index], root.panelAlpha)
                    opacity: index === root.modeIndex ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity {
                        enabled: root.motion
                        NumberAnimation {
                            duration: 280
                        }
                    }
                    Canvas {
                        id: grain
                        anchors.fill: parent
                        opacity: 0.11
                        layer.enabled: true
                        property bool dirty: true
                        function repaintIfVisible() {
                            if (layerBg.visible && visible && width > 0 && height > 0) {
                                dirty = false;
                                requestPaint();
                            }
                        }
                        onVisibleChanged: if (visible && dirty)
                            repaintIfVisible()
                        onWidthChanged: {
                            dirty = true;
                            repaintIfVisible();
                        }
                        onHeightChanged: {
                            dirty = true;
                            repaintIfVisible();
                        }
                        onPaint: {
                            if (!layerBg.visible || width <= 0 || height <= 0)
                                return;
                            dirty = false;
                            const ctx = getContext("2d");
                            ctx.reset();
                            const n = layerBg.index;
                            if (n === 1) {
                                ctx.fillStyle = root.isDark ? "white" : "black";
                                const dots = Math.min(4500, Math.floor(width * height / 220));
                                for (let i = 0; i < dots; i++)
                                    ctx.fillRect(Math.random() * width, Math.random() * height, 1, 2);
                                ctx.font = "bold 128px sans-serif";
                                ctx.rotate(-0.21);
                                ctx.fillText("RAW! // 04", 60, 420);
                            } else if (n === 3) {
                                ctx.fillStyle = root.isDark ? "white" : "black";
                                for (let i = 0; i < width; i += 10)
                                    for (let j = 0; j < height; j += 10)
                                        ctx.fillRect(i, j, 2, 2);
                            } else if (n === 4) {
                                ctx.fillStyle = "#7488ff";
                                for (let x = 0; x < width; x += 32)
                                    ctx.fillRect(x, 0, 1, height);
                                for (let y = 0; y < height; y += 32)
                                    ctx.fillRect(0, y, width, 1);
                            } else {
                                let grad = ctx.createRadialGradient(150, 40, 0, 150, 40, Math.max(1, width * 0.78));
                                grad.addColorStop(0, n === 2 ? "#ff4d6d" : "#8f8aff");
                                grad.addColorStop(1, "transparent");
                                ctx.fillStyle = grad;
                                ctx.fillRect(0, 0, width, height);
                            }
                        }
                        Connections {
                            target: layerBg
                            function onVisibleChanged() {
                                if (layerBg.visible && grain.dirty)
                                    grain.repaintIfVisible();
                            }
                        }
                        Connections {
                            target: root
                            function onIsDarkChanged() {
                                grain.dirty = true;
                                grain.repaintIfVisible();
                            }
                        }
                    }
                }
            }
            Repeater {
                model: root.modeIndex === 2 && root.motion && root.overlayVisible ? 14 : 0
                delegate: Shape {
                    id: petal
                    required property int index
                    width: 20
                    height: 20
                    opacity: 0.46
                    x: (index * 173 % 997) / 997 * mainPanel.width + Math.sin(y / 65 + index) * 30
                    rotation: y * 0.42
                    ShapePath {
                        strokeWidth: -1
                        fillColor: "#ff8fa3"
                        startX: 2
                        startY: 2
                        PathCubic {
                            control1X: 16; control1Y: 1
                            control2X: 18; control2Y: 8
                            x: 15; y: 17
                        }
                        PathCubic {
                            control1X: 6; control1Y: 15
                            control2X: 2; control2Y: 10
                            x: 2; y: 2
                        }
                    }
                    NumberAnimation on y {
                        loops: Animation.Infinite
                        from: -20
                        to: mainPanel.height + 20
                        duration: 6400 + petal.index * 830
                    }
                }
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.isZen ? 0 : 18
                spacing: root.isZen ? 0 : 12
                RowLayout {
                    visible: !root.isZen
                    Layout.fillWidth: true
                    spacing: 8
                    DenpaChip {
                    rootRef: root
                        label: "☰"
                        onClicked: root.showSidebar = !root.showSidebar
                    }
                    DenpaTxt {
                    rootRef: root
                        text: "DENPA"
                        font.pixelSize: 21
                        font.bold: true
                        font.letterSpacing: 1.6
                    }
                    DenpaTxt {
                    rootRef: root
                        text: "STREAM   /   01"
                        font.pixelSize: 11
                        color: root.pop
                        visible: mainPanel.width > 1030
                        font.bold: true
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: 9
                        color: Qt.alpha(root.fg, 0.08)
                        TextField {
                            id: searchInput
                            anchors.fill: parent
                            placeholderText: "Search  /  " + root.modeNames[root.modeIndex]
                            placeholderTextColor: Qt.alpha(root.fg, 0.56)
                            color: root.fg
                            leftPadding: 14
                            background: null
                            onAccepted: {
                                root.runSearch(text);
                                keyScope.forceActiveFocus();
                            }
                        }
                    }
                    DenpaChip {
                    rootRef: root
                        label: "↻"
                        onClicked: {
                            if (root.mediaUniverse !== "youtube" || root.activeTab === "search")
                                root.refresh(searchInput.text);
                            else if (root.activeTab === "local")
                                root.loadLocal();
                            else if (root.activeTab === "history")
                                root.loadHistory();
                            else if (root.activeTab === "feed")
                                root.loadFeed();
                            else
                                root.loadRecs(true);
                        }
                    }
                    DenpaChip {
                    rootRef: root
                        label: root.isPinned ? "Unpin" : "Pin"
                        onClicked: root.isPinned = !root.isPinned
                    }
                    DenpaChip {
                    rootRef: root
                        label: "Keys"
                        onClicked: {
                            keyScope.forceActiveFocus();
                            root.keybindsOpen = true;
                        }
                    }
                    DenpaChip {
                    rootRef: root
                        label: root.showPreview ? "Hide" : "View"
                        onClicked: {
                            root.expanded = false;
                            root.showPreview = !root.showPreview;
                        }
                    }
                    DenpaChip {
                    rootRef: root
                        label: "×"
                        onClicked: root.close()
                    }
                }
                Rectangle {
                    id: tabs
                    visible: !root.isZen
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: 8
                    color: Qt.alpha(root.fg, 0.06)
                    Rectangle {
                        width: tabs.width / 5 - 8
                        height: 36
                        y: 4
                        x: root.modeIndex * tabs.width / 5 + 4
                        radius: 6
                        color: root.pop
                        Behavior on x {
                            enabled: root.motion && root.animTabs
                            SpringAnimation {
                                spring: 4
                                damping: 0.38
                            }
                        }
                        Behavior on color {
                            enabled: root.motion
                            ColorAnimation {
                                duration: 280
                            }
                        }
                    }
                    Row {
                        anchors.fill: parent
                        Repeater {
                            model: root.modeNames
                            DenpaTxt {
                    rootRef: root
                                required property int index
                                required property string modelData
                                width: tabs.width / 5
                                height: 44
                                horizontalAlignment: Text.AlignHCenter
                                text: width < 149 ? root.modes[index].toUpperCase() : modelData
                                font.bold: true
                                font.pixelSize: Math.min(14, root.fs(12))
                                color: root.modeIndex === index ? root.onColor(root.pop) : root.fg
                                HoverHandler {
                                    cursorShape: Qt.PointingHandCursor
                                }
                                TapHandler {
                                    onTapped: root.switchMode(root.modes[parent.index])
                                }
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    spacing: 15
                    YouTubeSidebar_UI { id: sidebar; host: root; mainPanelRef: mainPanel }
                    DenpaExtensions {
                        id: extensionsPanel
                        host: root
                        visible: root.extensionsOpen && !root.expanded
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }
                    ColumnLayout {
                        visible: !root.expanded && !root.extensionsOpen
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        RowLayout {
                            Layout.fillWidth: true
                            DenpaTxt {
                    rootRef: root
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: root.heading
                                font.pixelSize: root.fs(19)
                                font.bold: true
                                font.family: root.modeIndex === 3 ? "serif" : root.fontUi
                            }
                            ComboBox {
                                id: layoutCombo
                                Layout.preferredWidth: 108
                                model: ["grid", "row", "dual", "split", "magazine"]
                                currentIndex: model.indexOf(root.layoutMode)
                                onActivated: root.layoutMode = currentText
                                contentItem: Text {
                                    leftPadding: 8
                                    rightPadding: 20
                                    text: layoutCombo.displayText
                                    color: root.fg
                                    font.pixelSize: 12
                                    font.bold: true
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                }
                                background: Rectangle {
                                    radius: 6
                                    color: Qt.alpha(root.fg, 0.08)
                                    border.width: 1
                                    border.color: layoutCombo.activeFocus ? root.pop : Qt.alpha(root.fg, 0.16)
                                }
                                popup: Popup {
                                    y: layoutCombo.height + 2
                                    width: layoutCombo.width
                                    implicitHeight: contentItem.implicitHeight + 8
                                    padding: 4
                                    background: Rectangle {
                                        radius: 6
                                        color: root.cBgCard
                                        border.width: 1
                                        border.color: Qt.alpha(root.pop, 0.45)
                                    }
                                    contentItem: ListView {
                                        clip: true
                                        implicitHeight: contentHeight
                                        model: layoutCombo.popup.visible ? layoutCombo.delegateModel : null
                                    }
                                }
                                delegate: ItemDelegate {
                                    required property var modelData
                                    required property int index
                                    width: layoutCombo.width - 8
                                    highlighted: layoutCombo.highlightedIndex === index
                                    contentItem: Text {
                                        text: modelData
                                        color: highlighted ? root.onColor(root.pop) : root.fg
                                        font.pixelSize: 11
                                    }
                                    background: Rectangle {
                                        radius: 4
                                        color: highlighted ? root.pop : "transparent"
                                    }
                                }
                            }
                        }
                        Row {
                            visible: root.modeIndex === 2
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            spacing: 3
                            Repeater {
                                model: ["渋谷", "SHIBUYA", "放送中", "ラーメン"]
                                Rectangle {
                                    required property string modelData
                                    width: (parent.width - 9) / 4
                                    height: 31
                                    radius: 4
                                    color: "#75233c"
                                    DenpaTxt {
                    rootRef: root
                                        anchors.centerIn: parent
                                        text: parent.modelData
                                        font.bold: true
                                        color: "#ffcf61"
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }
                        // Полка Continue в режиме DENPA MIX (3–5 последних начатых тайтлов)
                        RowLayout {
                            visible: root.modeIndex === 0 && root.continueItems.length > 0
                            Layout.fillWidth: true
                            spacing: 6
                            DenpaTxt {
                                rootRef: root
                                text: "CONTINUE"
                                font.pixelSize: 10
                                font.bold: true
                                font.letterSpacing: 1.2
                                color: root.pop
                            }
                            Flickable {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                contentWidth: contRow.implicitWidth
                                contentHeight: height
                                clip: true
                                Row {
                                    id: contRow
                                    spacing: 6
                                    Repeater {
                                        model: root.continueItems
                                        DenpaChip {
                                            required property var modelData
                                            rootRef: root
                                            implicitHeight: 28
                                            label: (modelData.title || "").slice(0, 22) + " • " + Math.round((modelData.progress || 0) * 100) + "%"
                                            paint: Qt.alpha(root.pop, 0.16)
                                            onClicked: {
                                                const idx = root.videosList.findIndex(v => v && v.id === modelData.id && v.universe === modelData.universe);
                                                if (idx >= 0) {
                                                    root.currentIndex = idx;
                                                    root.showPreview = true;
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        ListView {
                            id: feed
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            cacheBuffer: 480
                            spacing: 0
                            model: Math.ceil(root.videosList.length / root.columns)
                            ScrollBar.vertical: ScrollBar {}
                            NumberAnimation {
                                id: feedRevealAnim
                                target: feed
                                property: "opacity"
                                from: root.motion ? 0.6 : 1
                                to: 1
                                duration: root.motion ? 280 : 0
                            }
                            delegate: Item {
                                id: line
                                required property int index
                                width: feed.width
                                readonly property real cell: (width - 16) / root.columns
                                readonly property bool poster: {
                                    const slice = root.videosList.slice(index * root.columns, (index + 1) * root.columns);
                                    if (!slice.length) return false;
                                    return root.modeIndex === 4 || (root.modeIndex === 0 ? slice.every(v => v.universe === "manhwa") : slice.some(v => v.universe === "manhwa"));
                                }
                                height: root.layoutMode === "row" ? 137 : root.layoutMode === "magazine" ? 244 : poster ? cell * 1.5 + 60 : root.modeIndex === 3 ? cell * 1.09 + 80 : cell * 0.5625 + 88
                                Row {
                                    x: 6
                                    y: 6
                                    spacing: 13
                                    Repeater {
                                        model: root.columns
                                        DenpaCard {
                                            required property int index
                                            host: root
                                            idx: line.index * root.columns + index
                                            dataItem: root.videosList[idx] || null
                                            visible: !!dataItem
                                            width: line.cell * (root.modeIndex === 3 && root.columns > 1 ? (index === 0 ? 1.25 : 1 - 0.25 / (root.columns - 1)) : 1) - 13
                                            height: line.height - 18
                                        }
                                    }
                                }
                            }
                            DenpaTxt {
                    rootRef: root
                                anchors.centerIn: parent
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                visible: !root.videosList.length
                                text: root.isLoading ? "Loading..." : root.notice || "No results"
                            }
                        }
                    }
                    Rectangle {
                        visible: root.showPreview
                        Layout.fillHeight: true
                        Layout.fillWidth: root.expanded || root.isZen
                        Layout.preferredWidth: root.isZen ? mainPanel.width : (root.expanded ? mainPanel.width - 36 : Math.min(mainPanel.width * 0.42, 405))
                        radius: root.isZen ? 0 : (root.modeIndex === 2 ? 16 : 7)
                        color: root.isZen ? "#090a0e" : Qt.alpha(root.fg, 0.055)
                        border.width: root.isZen ? 0 : 1
                        border.color: Qt.alpha(root.fg, 0.15)
                        DenpaReader {
                            id: reader
                            objectName: "reader"
                            host: root
                            visible: root.isReader
                            anchors.fill: parent
                            anchors.margins: root.isZen ? 0 : 12
                        }
                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 12
                            clip: true
                            visible: !root.isReader
                            contentWidth: width
                            contentHeight: playerCtrlCard.implicitHeight
                                YouTubePlayerCard_UX { id: playerCtrlCard; host: root; inlinePlayerRef: inlinePlayer }
                        }
                    }
                }
                DenpaTxt {
                    rootRef: root
                    visible: !root.isZen
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    font.pixelSize: 11
                    color: root.errorText ? (root.night ? "#ff97a1" : "#ae1025") : Qt.alpha(root.fg, 0.72)
                    text: root.errorText || (root.isLoading ? "SYNC  /  Loading..." : root.notice || ("DENPA    •    " + root.videosList.length + " ITEMS     /     " + root.modeNames[root.modeIndex]))
                    ToolTip.visible: statusHover.hovered
                    ToolTip.text: text
                    HoverHandler {
                        id: statusHover
                    }
                }
            }
            // МОДАЛЬНОЕ МЕНЮ КЕЙБИНДОВ
            YouTubeKeybindsModal_UI { host: root }
        }
    }
}
