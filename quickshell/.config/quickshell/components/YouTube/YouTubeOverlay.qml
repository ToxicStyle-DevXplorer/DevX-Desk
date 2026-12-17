pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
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
            watchChanges = false;
            watchChanges = true;
            try {
                root.applyUiCfg(JSON.parse(text().trim() || "{}"));
            } catch (e) {}
        }
    }

    Component.onCompleted: {
        uiCfgFile.reload();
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
        videoOutput: inlineVideoOut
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
        interval: 1200
        running: root.overlayVisible
        repeat: true
        onTriggered: {
            uiCfgFile.reload();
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
    property bool tagMode: false
    readonly property int columns: layoutMode === "row" || layoutMode === "magazine" ? 1 : (layoutMode === "dual" || layoutMode === "split" ? 2 : Math.max(1, Math.min(4, Math.floor(feed.width / 190))))
    onSelectedVideoChanged: {
        if (isResolvingStream) {
            streamToken++;
            isResolvingStream = false;
        }

        episodeIndex = 0;
        if (!isReader)
            expanded = false;
        if (isReader) {
            inlinePlayer.stop();
            streamToken++;
            isResolvingStream = false;
        }
    }
    function updateRead(id) {
        const i = videosList.findIndex(v => v.id === id && v.universe === selectedVideo.universe);
        if (i < 0)
            return;
        const v = videosList[i];
        v.unread = Math.max(0, v.unread - 1);
        v.progress = v.total ? (v.total - v.unread) / v.total : 1;
        v.duration = "CH. " + (v.total - v.unread) + " / " + v.total;
        progressChangedForCard(i);
    }
    signal progressChangedForCard(int idx)
    Component {
        id: processFactory
        Process {
            id: job
            property var done
            stdout: StdioCollector {
                onStreamFinished: {
                    let data;
                    try {
                        data = JSON.parse(this.text);
                    } catch (e) {
                        data = {
                            error: "Нет ответа от yt_helper.py"
                        };
                    }
                    try {
                        job.done(data);
                    } finally {
                        job.destroy();
                    }
                }
            }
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
        searchInput.clear();
        keyScope.forceActiveFocus();
        const cached = modeCache[kind];
        if (cached && cached.length > 0) {
            videosList = cached;
            currentIndex = 0;
            activeTab = "recs";
            selectedChannelId = "";
            heading = ["Daily shuffle", "Street picks", "Trending now", "Reading shelf", "[SYSTEM // NEW CHAPTER]"][modeIndex];
            triggerFeedReveal();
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
        } else
            args = ["suwayomi-library"];
        runHelper(args, data => {
            let list = data.items || [];
            if (kind === "manga" || kind === "manhwa")
                list = list.filter(v => v.universe === kind && v.title.toLowerCase().includes(q.toLowerCase()));
            if (!q && weekday < 0)
                modeCache[kind] = list;
            videosList = list;
            currentIndex = list.length ? 0 : -1;
            triggerFeedReveal();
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
            errorText = "Нет ссылки на серию. Откройте AniList или добавьте источник в denpa-anime.json";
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
                errorText = data.error || "Поток недоступен";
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
            addChannelInput.text = "";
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
        running: root.overlayVisible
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
                    var updated = Object.assign({}, root.keybinds);
                    updated[root.capturingAction] = kname;
                    root.saveKeybinds(updated);
                    root.capturingAction = "";
                }
                event.accepted = true;
                return;
            }

            if (event.key === Qt.Key_Escape) {
                if (root.expanded)
                    root.expanded = false;
                else if (root.keybindsOpen)
                    root.keybindsOpen = false;
                else
                    root.close();
                event.accepted = true;
                return;
            }

            if (searchInput.activeFocus || addChannelInput.activeFocus || root.keybindsOpen)
                return;
            if (root.showPreview && root.isReader) {
                const delta = reader.vertical ? (event.key === Qt.Key_Down ? 1 : event.key === Qt.Key_Up ? -1 : 0) : (event.key === Qt.Key_Left ? 1 : event.key === Qt.Key_Right ? -1 : 0);
                if (delta) {
                    reader.turn(delta);
                    event.accepted = true;
                    return;
                }
            }
            if (event.key === Qt.Key_Space && (root.inlineHasMedia || root.mpvState.running)) {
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
            MangaEditChrome {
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
                        onVisibleChanged: if (visible)
                            requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            const n = layerBg.index;
                            if (n === 1) {
                                ctx.fillStyle = root.isDark ? "white" : "black";
                                for (let i = 0; i < width * height / 110; i++)
                                    ctx.fillRect(Math.random() * width, Math.random() * height, 1, 2);
                                ctx.font = "bold 128px sans-serif";
                                ctx.rotate(-0.21);
                                ctx.fillText("RAW! // 04", 60, 420);
                            } else if (n === 3) {
                                ctx.fillStyle = root.isDark ? "white" : "black";
                                for (let i = 0; i < width; i += 8)
                                    for (let j = 0; j < height; j += 8)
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
                            target: root
                            function onIsDarkChanged() {
                                grain.requestPaint();
                            }
                        }
                    }
                }
            }
            Repeater {
                model: root.modeIndex === 2 && root.motion && root.overlayVisible ? 14 : 0
                delegate: Canvas {
                    required property int index
                    width: 20
                    height: 20
                    opacity: 0.46
                    x: (index * 173 % 997) / 997 * mainPanel.width + Math.sin(y / 65 + index) * 30
                    rotation: y * 0.42
                    onPaint: {
                        const c = getContext("2d");
                        c.fillStyle = "#ff8fa3";
                        c.beginPath();
                        c.moveTo(2, 2);
                        c.bezierCurveTo(16, 1, 18, 8, 15, 17);
                        c.bezierCurveTo(6, 15, 2, 10, 2, 2);
                        c.fill();
                    }
                    NumberAnimation on y {
                        loops: Animation.Infinite
                        from: -20
                        to: mainPanel.height + 20
                        duration: 6400 + parent.index * 830
                    }
                }
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12
                RowLayout {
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
                            placeholderText: "Поиск  /  " + root.modeNames[root.modeIndex]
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
                    ColumnLayout {
                        visible: root.showSidebar && !root.expanded && mainPanel.width > 910
                        Layout.preferredWidth: 154
                        Layout.maximumWidth: 154
                        Layout.fillHeight: true
                        spacing: 7
                        DenpaTxt {
                    rootRef: root
                            text: ["SOURCES", "STREET INDEX", "ON AIR  /  LOCAL", "JUMP  /  棚", "SEOUL  /  웹툰"][root.modeIndex]
                            font.bold: true
                            font.letterSpacing: 1.2
                            opacity: 0.7
                        }
                        Repeater {
                            model: root.modeIndex === 2 ? ["Trending", "月  Monday", "火  Tuesday", "水  Wednesday", "木  Thursday", "金  Friday", "土  Saturday", "日  Sunday"] : root.modeIndex >= 3 ? ["Library", "Unread", "In progress"] : root.modeIndex === 1 ? ["Discover", "Following", "History", "Local MP4", "Street tags"] : ["Shuffle", "YouTube", "Anime", "Manga", "Manhwa"]
                            DenpaChip {
                    rootRef: root
                                required property string modelData
                                required property int index
                                label: modelData
                                Layout.fillWidth: true
                                paint: root.modeIndex === 2 && root.weekday === index - 1 ? Qt.alpha(root.pop, 0.45) : Qt.alpha(root.fg, 0.065)
                                onClicked: {
                                    if (root.modeIndex === 0)
                                        root.switchMode(root.modes[index]);
                                    else if (root.modeIndex === 2) {
                                        root.weekday = index - 1;
                                        searchInput.clear();
                                        root.refresh("");
                                    } else if (root.modeIndex >= 3) {
                                        if (!index)
                                            root.refresh("");
                                        else {
                                            root.videosList = (root.modeCache[root.mediaUniverse] || []).filter(v => index === 1 ? v.unread > 0 : v.progress > 0 && v.progress < 1);
                                            root.currentIndex = root.videosList.length ? 0 : -1;
                                            root.heading = label;
                                        }
                                    } else {
                                        root.heading = label;
                                        if (index === 0)
                                            root.loadRecs(false);
                                        if (index === 1)
                                            root.loadFeed();
                                        if (index === 2)
                                            root.loadHistory();
                                        if (index === 3)
                                            root.loadLocal();
                                        if (index === 4)
                                            root.tagMode = !root.tagMode;
                                    }
                                }
                            }
                        }
                        DenpaChip {
                    rootRef: root
                            visible: root.modeIndex === 1 && root.activeTab === "history"
                            label: "Clear history"
                            Layout.fillWidth: true
                            onClicked: root.clearHistory()
                        }
                        Repeater {
                            model: root.tagMode && root.modeIndex === 1 ? ["#TECH", "#GAMING", "#MUSIC", "#DEV"] : []
                            DenpaChip {
                    rootRef: root
                                required property string modelData
                                Layout.fillWidth: true
                                label: modelData
                                onClicked: {
                                    searchInput.text = label;
                                    root.runSearch(label);
                                }
                            }
                        }
                        TextField {
                            id: addChannelInput
                            visible: root.modeIndex === 1 && !root.tagMode
                            Layout.fillWidth: true
                            placeholderText: "+ @channel"
                            onAccepted: root.addSubscription(text)
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: root.modeIndex === 1 && !root.tagMode ? root.subsList : []
                            delegate: RowLayout {
                                required property var modelData
                                width: ListView.view.width
                                DenpaChip {
                    rootRef: root
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    label: parent.modelData.title || parent.modelData.name
                                    onClicked: root.loadChannel(parent.modelData)
                                }
                                DenpaChip {
                    rootRef: root
                                    label: "−"
                                    onClicked: root.removeSubscription(parent.modelData.id)
                                }
                            }
                        }
                        DenpaChip {
                    rootRef: root
                            visible: root.modeIndex === 1
                            Layout.fillWidth: true
                            label: "Open / " + root.cookieBrowser
                            onClicked: root.cycleBrowser()
                        }
                        DenpaTxt {
                    rootRef: root
                            text: "SHIBUYA POP"
                            font.bold: true
                            opacity: 0.4
                            font.letterSpacing: 2
                        }
                    }
                    ColumnLayout {
                        visible: !root.expanded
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
                                Layout.preferredWidth: 104
                                model: ["grid", "row", "dual", "split", "magazine"]
                                currentIndex: model.indexOf(root.layoutMode)
                                onActivated: root.layoutMode = currentText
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
                                readonly property bool poster: root.videosList.slice(index * root.columns, (index + 1) * root.columns).some(v => v.universe === "manhwa")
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
                                text: root.isLoading ? "Загрузка…" : root.notice || "Нет результатов"
                            }
                        }
                    }
                    Rectangle {
                        visible: root.showPreview
                        Layout.fillHeight: true
                        Layout.fillWidth: root.expanded
                        Layout.preferredWidth: root.expanded ? mainPanel.width - 36 : Math.min(mainPanel.width * 0.42, 405)
                        radius: root.modeIndex === 2 ? 16 : 7
                        color: Qt.alpha(root.fg, 0.055)
                        border.color: Qt.alpha(root.fg, 0.15)
                        DenpaReader {
                            id: reader
                            objectName: "reader"
                            host: root
                            visible: root.isReader
                            anchors.fill: parent
                            anchors.margins: 12
                        }
                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 12
                            clip: true
                            visible: !root.isReader
                            contentWidth: width
                            contentHeight: playerCtrlCard.implicitHeight
                            ColumnLayout {
                                id: playerCtrlCard
                                width: parent.width
                                spacing: 9
                                readonly property bool external: !root.inlineHasMedia && root.mpvState.running
                                readonly property real durationMs: external ? root.mpvState.dur * 1000 : inlinePlayer.duration
                                readonly property real elapsed: external ? root.mpvState.pos * 1000 : inlinePlayer.position
                                readonly property real speed: external ? root.mpvState.speed : inlinePlayer.playbackRate
                                DenpaTxt {
                    rootRef: root
                                    text: root.isAnime ? "SHIBUYA   //   ON AIR" : "PREVIEW   /   16:9"
                                    font.bold: true
                                    font.letterSpacing: 1.4
                                    font.pixelSize: 11
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: width * 9 / 16
                                    color: "#09090b"
                                    radius: 6
                                    clip: true
                                    Image {
                                        anchors.fill: parent
                                        visible: !root.inlineHasMedia
                                        source: root.selectedVideo?.thumbnail || ""
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectFit
                                    }
                                    VideoOutput {
                                        id: inlineVideoOut
                                        anchors.fill: parent
                                        visible: root.inlineHasMedia
                                        fillMode: VideoOutput.PreserveAspectFit
                                    }
                                    DenpaTxt {
                    rootRef: root
                                        anchors.centerIn: parent
                                        text: root.isResolvingStream ? "Resolving…" : root.selectedVideo ? "" : "DENPA"
                                        color: "white"
                                        font.bold: true
                                    }
                                    TapHandler {
                                        onTapped: root.togglePlayback()
                                    }
                                }
                                DenpaTxt {
                    rootRef: root
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: root.selectedVideo?.title || "Выберите карточку"
                                    font.bold: true
                                    font.pixelSize: root.fs(16)
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                }
                                DenpaTxt {
                    rootRef: root
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: root.selectedVideo?.channel || ""
                                    opacity: 0.65
                                }
                                ComboBox {
                                    visible: root.isAnime && count > 0
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    model: root.episodes.map(e => e.title)
                                    currentIndex: root.episodeIndex
                                    onActivated: i => {
                                        root.episodeIndex = i;
                                        inlinePlayer.stop();
                                        root.streamToken++;
                                        root.isResolvingStream = false;
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    DenpaChip {
                    rootRef: root
                                        Layout.fillWidth: true
                                        label: "WATCH HERE"
                                        paint: root.isAnime ? "#ff4d6d" : "#34a853"
                                        strong: true
                                        onClicked: root.playInline(root.selectedVideo)
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: "MPV"
                                        onClicked: root.playExternalMpv(root.selectedVideo, "normal")
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: "PiP"
                                        onClicked: root.playExternalMpv(root.selectedVideo, "pip")
                                    }
                                }
                                RowLayout {
                                    visible: root.isAnime
                                    Layout.fillWidth: true
                                    DenpaChip {
                    rootRef: root
                                        label: "SKIP OP +85s"
                                        Layout.fillWidth: true
                                        enabled: root.inlineHasMedia || root.mpvState.running
                                        onClicked: root.seek(85)
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: root.dubbed ? "DUB" : "SUB"
                                        onClicked: {
                                            root.dubbed = !root.dubbed;
                                            if (root.inlineHasMedia) {
                                                const ep = root.episodes[root.episodeIndex];
                                                if (ep && (ep.dub || ep.sub))
                                                    root.playInline(root.selectedVideo);
                                                else {
                                                    if (inlinePlayer.audioTracks.length > 1)
                                                        inlinePlayer.activeAudioTrack = root.dubbed ? 1 : 0;
                                                    else if (root.dubbed)
                                                        root.errorText = "Нет дополнительной аудиодорожки";
                                                    if (inlinePlayer.subtitleTracks.length)
                                                        inlinePlayer.activeSubtitleTrack = root.dubbed ? -1 : 0;
                                                }
                                            } else if (root.mpvState.running)
                                                root.playExternalMpv(root.selectedVideo, "normal");
                                        }
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: "Anime4K"
                                        onClicked: root.playExternalMpv(root.selectedVideo, "anime4k")
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    DenpaChip {
                    rootRef: root
                                        label: "Audio"
                                        onClicked: root.playExternalMpv(root.selectedVideo, "audio")
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: root.isDownloading ? "…" : "MP4"
                                        enabled: !root.isDownloading && !root.selectedVideo?.isLocal
                                        onClicked: root.downloadVideo(root.selectedVideo)
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: root.qualityPreset
                                        onClicked: root.qualityPreset = root.qualityPreset === "1080p" ? "720p" : root.qualityPreset === "720p" ? "best" : "1080p"
                                    }
                                    DenpaChip {
                    rootRef: root
                                        label: "Web"
                                        Layout.fillWidth: true
                                        onClicked: root.openInBrowser(root.selectedVideo)
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: root.inlineHasMedia || root.mpvState.running
                                    DenpaTxt {
                    rootRef: root
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: (playerCtrlCard.external ? "MPV   " : "QML   ") + root.fmtMs(playerCtrlCard.elapsed) + " / " + root.fmtMs(playerCtrlCard.durationMs) + "  •  " + (playerCtrlCard.external ? root.mpvState.title : root.inlineTitle)
                                        font.pixelSize: 11
                                    }
                                    Rectangle {
                                        id: track
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 12
                                        radius: 5
                                        color: Qt.alpha(root.fg, 0.12)
                                        Rectangle {
                                            height: parent.height
                                            radius: 4
                                            width: playerCtrlCard.durationMs ? parent.width * Math.min(1, playerCtrlCard.elapsed / playerCtrlCard.durationMs) : 0
                                            color: root.isAnime ? "#ffb703" : "#ea4335"
                                            Rectangle {
                                                width: parent.width
                                                height: 2
                                                y: 7
                                                color: "#50ffffff"
                                            }
                                            Rectangle {
                                                width: 12
                                                height: 12
                                                radius: 6
                                                color: "#ffd60a"
                                                x: parent.width - 6
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: m => {
                                                const t = m.x / width * playerCtrlCard.durationMs;
                                                if (playerCtrlCard.external)
                                                    root.sendMpv("seek-abs", t / 1000);
                                                else
                                                    inlinePlayer.position = t;
                                            }
                                        }
                                    }
                                    RowLayout {
                                        DenpaChip {
                    rootRef: root
                                            label: "−10"
                                            onClicked: root.seek(-10)
                                        }
                                        DenpaChip {
                    rootRef: root
                                            label: (playerCtrlCard.external ? root.mpvState.paused : inlinePlayer.playbackState !== MediaPlayer.PlayingState) ? "▶" : "Ⅱ"
                                            onClicked: root.togglePlayback()
                                        }
                                        DenpaChip {
                    rootRef: root
                                            label: "+10"
                                            onClicked: root.seek(10)
                                        }
                                        DenpaChip {
                    rootRef: root
                                            label: playerCtrlCard.speed.toFixed(1) + "×"
                                            onClicked: {
                                                const v = playerCtrlCard.speed >= 2 ? 1 : playerCtrlCard.speed + 0.5;
                                                if (playerCtrlCard.external)
                                                    root.sendMpv("speed", v);
                                                else
                                                    inlinePlayer.playbackRate = v;
                                            }
                                        }
                                        DenpaChip {
                    rootRef: root
                                            label: "Stop"
                                            onClicked: {
                                                inlinePlayer.stop();
                                                if (root.mpvState.running)
                                                    root.sendMpv("quit", "");
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                DenpaTxt {
                    rootRef: root
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    font.pixelSize: 11
                    color: root.errorText ? (root.night ? "#ff97a1" : "#ae1025") : Qt.alpha(root.fg, 0.72)
                    text: root.errorText || (root.isLoading ? "SYNC  /  Загрузка…" : root.notice || ("DENPA    •    " + root.videosList.length + " ITEMS     /     " + root.modeNames[root.modeIndex]))
                    ToolTip.visible: statusHover.hovered
                    ToolTip.text: text
                    HoverHandler {
                        id: statusHover
                    }
                }
            }
            // МОДАЛЬНОЕ МЕНЮ КЕЙБИНДОВ
            Rectangle {
                anchors.fill: parent
                visible: root.keybindsOpen
                radius: root.r(22)
                color: Qt.alpha(root.cBgBase, 0.72)
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        root.capturingAction = "";
                        root.keybindsOpen = false;
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 420
                    height: 440
                    radius: root.r(18)
                    color: Qt.alpha(root.cBgCard, 0.85)
                    border.width: 1
                    border.color: Qt.alpha(root.cAccent, 0.38)
                    MouseArea {
                        anchors.fill: parent
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "󰌌  KEYBINDS"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(13)
                                font.bold: true
                                color: root.cText
                            }
                            Item {
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                height: 26
                                width: rstTxt.implicitWidth + 14
                                radius: root.r(8)
                                color: Qt.alpha(root.cBgBase, 0.55)
                                border.width: 1
                                border.color: Qt.alpha(root.cBorder, 0.38)
                                Text {
                                    id: rstTxt
                                    anchors.centerIn: parent
                                    text: "Reset"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    color: root.cSubtext
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.saveKeybinds(Object.assign({}, root.defaultKeybinds))
                                }
                            }
                            Rectangle {
                                width: 26
                                height: 26
                                radius: root.r(8)
                                color: Qt.alpha("#f38ba8", 0.2)
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(12)
                                    color: "#f38ba8"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.capturingAction = "";
                                        root.keybindsOpen = false;
                                    }
                                }
                            }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6
                            clip: true
                            model: [
                                {
                                    key: "play",
                                    label: "Watch Inline (Sidebar)"
                                },
                                {
                                    key: "pip",
                                    label: "External MPV (PiP)"
                                },
                                {
                                    key: "audio",
                                    label: "External MPV (Audio)"
                                },
                                {
                                    key: "download",
                                    label: "Download MP4"
                                },
                                {
                                    key: "browser",
                                    label: "Open in Browser"
                                },
                                {
                                    key: "search",
                                    label: "Focus Search"
                                },
                                {
                                    key: "pin",
                                    label: "Pin Overlay"
                                },
                                {
                                    key: "toggleSidebar",
                                    label: "Toggle Left Panel"
                                },
                                {
                                    key: "togglePreview",
                                    label: "Toggle Preview Panel"
                                }
                            ]
                            delegate: Rectangle {
                                width: ListView.view.width
                                height: 34
                                radius: root.r(10)
                                required property var modelData
                                property bool isCap: root.capturingAction === modelData.key
                                color: isCap ? Qt.alpha(root.cAccent, 0.22) : Qt.alpha(root.cBgBase, 0.45)
                                border.width: 1
                                border.color: isCap ? root.cAccent : Qt.alpha(root.cBorder, 0.35)
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(11)
                                        color: root.cText
                                    }
                                    Rectangle {
                                        height: 22
                                        width: kbVal.implicitWidth + 14
                                        radius: root.r(6)
                                        color: isCap ? root.cAccent : Qt.alpha(root.cBgCard, 0.7)
                                        Text {
                                            id: kbVal
                                            anchors.centerIn: parent
                                            text: isCap ? "Press key..." : (root.keybinds[modelData.key] || "")
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            font.bold: true
                                            color: isCap ? root.onAccent : root.cAccent
                                        }
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.capturingAction = modelData.key
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
