import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

Scope {
    id: barRoot

    // =========================================================================
    // СИНХРОНИЗАЦИЯ С ДВИЖКОМ СТИЛЕЙ (~/.config/quickshell/devx-ui.json)
    // =========================================================================
    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"
    property string _lastCfgMtime: ""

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

    readonly property var stylePresets: [
        { id: "system",   name: "DevX System",  accent: "",        r: 0.48, op: 0.96, card: 1.0,  font: "sans-serif",             icon: "manga",    sel: "manga",     sw: "manga",  anim: "manga",   border: 1, dyn: false,
          dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },
          light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             icon: "circle",   sel: "tint",      sw: "oneui",  anim: "oneui",   border: 0, dyn: false,
          dark:  { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" },
          light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            icon: "plain",    sel: "fill",      sw: "m3",     anim: "m3",      border: 0, dyn: true,
          dark:  { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" },
          light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              icon: "squircle", sel: "tint",      sw: "oneui",  anim: "coloros", border: 0, dyn: false,
          dark:  { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" },
          light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 icon: "squircle", sel: "fill",      sw: "ios",    anim: "hyperos", border: 0, dyn: false,
          dark:  { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" },
          light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",         icon: "squircle", sel: "fill",      sw: "ios",    anim: "ios",     border: 1, dyn: false,
          dark:  { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" },
          light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          icon: "plain",    sel: "outline",   sw: "m3",     anim: "minimal", border: 1, dyn: false,
          dark:  { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" },
          light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", icon: "plain",    sel: "indicator", sw: "fluent", anim: "fluent",  border: 1, dyn: false,
          dark:  { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" },
          light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",            icon: "squircle", sel: "fill",      sw: "ios",    anim: "macos",   border: 1, dyn: false,
          dark:  { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" },
          light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           icon: "plain",    sel: "tint",      sw: "ios",    anim: "gnome",   border: 0, dyn: false,
          dark:  { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" },
          light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              icon: "plain",    sel: "fill",      sw: "fluent", anim: "kde",     border: 1, dyn: false,
          dark:  { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" },
          light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             icon: "square",   sel: "tint",      sw: "fluent", anim: "off",     border: 1, dyn: false,
          dark:  { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" },
          light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    ]

    readonly property var animProfiles: [
        { id: "manga",   mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.12 },
        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15 },
        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.70 },
        { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.90 },
        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.00 },
        { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.30 },
        { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.00 },
        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.60 },
        { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.00 },
        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00 },
        { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.20 },
        { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.00 },
        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.00 }
    ]

    function findById(list, id, fallbackIdx) {
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === id) return list[i];
        }
        return list[fallbackIdx];
    }

    function inRange(h, from, to) {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }

    function onColor(c) {
        const col = Qt.lighter(c, 1.0);
        return (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.62 ? "#08080a" : "#f5f5f7";
    }

    readonly property var sty: findById(stylePresets, stylePreset, 0)
    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property bool isManga: stylePreset === "system" || iconStyle === "manga" || selStyle === "manga"
    readonly property bool useThemeBase: stylePreset === "system" && isDark && !dynamicColor

    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system"))
                                       ? Theme.accentPrimary
                                       : (accentMode === "custom" ? customAccent : sty.accent)

    readonly property color uiAccent: {
        const c = baseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1);
        if (sty.id === "system" && accentMode !== "custom") return c;
        if (!isDark && l > 0.62) return Qt.hsla(h, s, 0.46, 1);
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

    function uiDur(ms) {
        if (uiDurMul <= 0) return 1;
        return Math.max(16, Math.round(ms * uiDurMul));
    }

    function uiFs(px) {
        return Math.max(7, Math.round(px * Math.max(0.85, Math.min(1.25, fontScale))));
    }

    function uiRad(px) {
        return Math.max(2, Math.round(px * Math.max(0.25, Math.min(1.4, uiRMul))));
    }

    function applyCfg(d) {
        if (!d) return;
        const keys = [
            "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode",
            "customAccent", "dynamicColor", "radiusOverride", "opacityOverride",
            "fontScale", "density", "iconStyle", "selStyle", "switchStyle",
            "fontOverride", "solidSurfaces", "animProfile", "animSpeed",
            "overshootMul", "reduceMotion", "animHover", "perfMode"
        ];
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i];
            if (d[k] !== undefined && d[k] !== null) {
                barRoot[k] = d[k];
            }
        }
    }

    function reloadStyleConfig() {
        cfgFileView.reload();
    }

    IpcHandler {
        target: "bar"
        function reloadStyle(): void { barRoot.reloadStyleConfig(); }
    }

    FileView {
        id: cfgFileView
        path: barRoot.uiCfgPath
        blockLoading: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                barRoot.applyCfg(JSON.parse(text() || "{}"));
            } catch (e) {}
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: barRoot.nowHour = new Date().getHours()
    }

    // =========================================================================
    // ЕДИНЫЙ АСИНХРОННЫЙ ДВИЖОК БУФЕРА ОБМЕНА (wl-copy / wl-paste)
    // =========================================================================
    // "empty" | "text" | "image" | "link"
    property string clipType: "empty"
    property string lastClipLabel: ""
    property string lastClipTarget: "" // "up" | "down" | "both"
    property int clipSeq: 0

    signal clipboardFx(string target, string label, bool heavyImpact)

    function emitClipFx(target, label, heavyImpact) {
        lastClipTarget = target;
        lastClipLabel = label;
        clipSeq++;
        clipboardFx(target, label, !!heavyImpact);
    }

    function refreshClipType() {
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
        path: Quickshell.env("HOME") + "/.local/share/quickshell/clipboard/history.json"
        blockLoading: false
        watchChanges: true
        onFileChanged: barRoot.refreshClipType()
    }

    Timer {
        id: clipPollTimer
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: barRoot.refreshClipType()
    }

    Process {
        id: clipProbeProc
        command: [
            "sh", "-c",
            "types=$(wl-paste --list-types 2>/dev/null); " +
            "if [ -z \"$types\" ]; then echo empty; exit 0; fi; " +
            "if printf '%s\\n' \"$types\" | grep -qiE '^image/'; then echo image; exit 0; fi; " +
            "txt=$(wl-paste --no-newline 2>/dev/null | head -c 256 | tr -d '\\r'); " +
            "if [ -z \"$txt\" ]; then echo empty; exit 0; fi; " +
            "case \"$txt\" in " +
            "http://*|https://*|ftp://*|/*|~/*) echo link ;; " +
            "*) echo text ;; " +
            "esac"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const res = this.text.trim();
                if (res === "image" || res === "link" || res === "text" || res === "empty") {
                    barRoot.clipType = res;
                }
            }
        }
    }

    Process {
        id: clipCopyProc
        onExited: clipRefreshDelay.restart()
    }

    Process {
        id: clipSmartOpenProc
    }

    Process {
        id: clipShotProc
        onExited: (exitCode) => {
            if (exitCode === 0) {
                barRoot.emitClipFx("up", "SHOT", true);
                clipRefreshDelay.restart();
            }
        }
    }

    Process {
        id: clipInboxProc
        onExited: (exitCode) => {
            if (exitCode === 0) {
                barRoot.emitClipFx("down", "SAVED", false);
            }
        }
    }

    Process {
        id: clipWipeProc
        onExited: {
            barRoot.clipType = "empty";
            barRoot.emitClipFx("down", "WIPE", true);
        }
    }

    // 1 / 4 / 5 / 7: Безопасное копирование произвольной строки в wl-copy
    function copyTextToClipboard(text, target, label, heavyImpact) {
        if (!text || text === "") return;
        clipCopyProc.running = false;
        clipCopyProc.command = ["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", String(text)];
        clipCopyProc.running = true;
        emitClipFx(target, label || "COPY", !!heavyImpact);
    }

    // 2: Умная вставка / запуск из буфера (URL -> браузер, путь -> xdg-open, текст -> поиск)
    function smartPasteAction(target) {
        clipSmartOpenProc.running = false;
        clipSmartOpenProc.command = [
            "sh", "-c",
            "txt=$(wl-paste --no-newline 2>/dev/null); " +
            "txt=$(printf '%s' \"$txt\" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'); " +
            "[ -z \"$txt\" ] && exit 0; " +
            "case \"$txt\" in " +
            "http://*|https://*) xdg-open \"$txt\" >/dev/null 2>&1 & exit 0 ;; " +
            "esac; " +
            "expanded=\"$txt\"; " +
            "case \"$expanded\" in '~/'*) expanded=\"$HOME/${expanded#~/}\" ;; esac; " +
            "if [ -e \"$expanded\" ]; then xdg-open \"$expanded\" >/dev/null 2>&1 & exit 0; fi; " +
            "enc=$(python3 -c 'import urllib.parse,sys; print(urllib.parse.quote_plus(sys.argv[1]))' \"$txt\" 2>/dev/null || printf '%s' \"$txt\" | sed 's/ /+/g'); " +
            "xdg-open \"https://www.google.com/search?q=$enc\" >/dev/null 2>&1 &"
        ];
        clipSmartOpenProc.running = true;
        emitClipFx(target || "up", "OPEN", false);
    }

    // 3: Мгновенный скриншот области в буфер
    function captureRegionToClipboard() {
        clipShotProc.running = false;
        clipShotProc.command = [
            "sh", "-c",
            "geom=$(slurp 2>/dev/null) || exit 1; " +
            "[ -z \"$geom\" ] && exit 1; " +
            "grim -g \"$geom\" - | wl-copy --type image/png"
        ];
        clipShotProc.running = true;
    }

    // 6: Быстрый поиск выделенного текста (primary -> fallback clipboard)
    function searchPrimarySelection() {
        clipSmartOpenProc.running = false;
        clipSmartOpenProc.command = [
            "sh", "-c",
            "txt=$(wl-paste --primary --no-newline 2>/dev/null); " +
            "[ -z \"$txt\" ] && txt=$(wl-paste --no-newline 2>/dev/null); " +
            "txt=$(printf '%s' \"$txt\" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'); " +
            "[ -z \"$txt\" ] && exit 0; " +
            "enc=$(python3 -c 'import urllib.parse,sys; print(urllib.parse.quote_plus(sys.argv[1]))' \"$txt\" 2>/dev/null || printf '%s' \"$txt\" | sed 's/ /+/g'); " +
            "xdg-open \"https://www.google.com/search?q=$enc\" >/dev/null 2>&1 &"
        ];
        clipSmartOpenProc.running = true;
        emitClipFx("down", "FIND", false);
    }

    // 8: Быстрый клип-инбокс в ~/Notes/quick-clips.md
    function appendClipToInbox() {
        clipInboxProc.running = false;
        clipInboxProc.command = [
            "sh", "-c",
            "txt=$(wl-paste --no-newline 2>/dev/null); " +
            "[ -z \"$txt\" ] && exit 1; " +
            "mkdir -p \"$HOME/Notes\"; " +
            "ts=$(date '+%Y-%m-%d %H:%M:%S'); " +
            "printf '\\n- **[%s]** %s\\n' \"$ts\" \"$txt\" >> \"$HOME/Notes/quick-clips.md\""
        ];
        clipInboxProc.running = true;
    }

    // 10: Полная очистка буфера обмена
    function wipeClipboard() {
        clipWipeProc.running = false;
        clipWipeProc.command = [
            "sh", "-c",
            "wl-copy --clear 2>/dev/null || true; " +
            "wl-copy --primary --clear 2>/dev/null || true; " +
            "if command -v cliphist >/dev/null 2>&1; then cliphist wipe 2>/dev/null || true; fi"
        ];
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
                onTriggered: barWindow.appeared = true
            }

            // --- Мультимониторность и фокус монитора ---
            readonly property bool isFocusedMonitor: (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === barWindow.screen.name)

            // --- Fullscreen Auto-Hide ---
            readonly property bool hasFullscreen: {
                if (Hyprland.toplevels && Hyprland.toplevels.values) {
                    const wins = Hyprland.toplevels.values;
                    for (let i = 0; i < wins.length; i++) {
                        const w = wins[i];
                        if (w && w.workspace && w.workspace.id === barWindow.activeWsId && w.fullscreen && w.fullscreen !== 0) {
                            return true;
                        }
                    }
                }
                return false;
            }

            readonly property bool edgeRevealed: edgeHoverHandler.hovered || topIsland.containsPointer || bottomIsland.containsPointer
            readonly property bool effectiveAutoHide: hasFullscreen && !edgeRevealed && !SystemState.osdVisible
            readonly property bool shown: barWindow.appeared && SystemState.barVisible && !effectiveAutoHide

            onShownChanged: {
                if (shown && hasFullscreen) {
                    topIsland.triggerSheathGlint();
                    bottomIsland.triggerSheathGlint();
                }
            }

            property int _cachedWsId: 1
            readonly property int rawWsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                                           ? Hyprland.focusedWorkspace.id
                                           : -1
            onRawWsIdChanged: {
                if (rawWsId > 0) _cachedWsId = rawWsId;
            }
            readonly property int activeWsId: rawWsId > 0 ? rawWsId : _cachedWsId

            readonly property int maxVisibleWs: {
                let maxId = 4;
                if (Hyprland.workspaces && Hyprland.workspaces.values) {
                    const list = Hyprland.workspaces.values;
                    for (let i = 0; i < list.length; i++) {
                        const ws = list[i];
                        if (ws && ws.id > maxId && ws.id <= 9) {
                            maxId = ws.id;
                        }
                    }
                }
                return Math.min(9, Math.max(maxId, activeWsId));
            }

            function wsHasWindows(wsId) {
                if (Hyprland.toplevels && Hyprland.toplevels.values) {
                    const wins = Hyprland.toplevels.values;
                    for (let i = 0; i < wins.length; i++) {
                        const w = wins[i];
                        if (w && w.workspace && w.workspace.id === wsId) return true;
                    }
                    return false;
                }
                if (Hyprland.workspaces && Hyprland.workspaces.values) {
                    const list = Hyprland.workspaces.values;
                    for (let i = 0; i < list.length; i++) {
                        const ws = list[i];
                        if (ws && ws.id === wsId && ws.toplevels && ws.toplevels.values) {
                            return ws.toplevels.values.length > 0;
                        }
                    }
                }
                return false;
            }

            function wsWindowCount(wsId) {
                let count = 0;
                if (Hyprland.toplevels && Hyprland.toplevels.values) {
                    const wins = Hyprland.toplevels.values;
                    for (let i = 0; i < wins.length; i++) {
                        const w = wins[i];
                        if (w && w.workspace && w.workspace.id === wsId) count++;
                    }
                }
                return count;
            }

            function activeWindowMetadata() {
                const ws = barWindow.activeWsId;
                const w = Hyprland.focusedToplevel;
                if (!w) return "[WS " + ws + "] Desktop — Empty";
                const ipc = w.lastIpcObject || {};
                const cls = ipc["class"] || ipc.initialClass || w.appId || "window";
                const title = w.title || ipc.title || cls;
                return "[WS " + ws + "] " + cls + " — " + title;
            }

            function toggleEmptyWorkspace() {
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
            function copyActiveWindowMeta() {
                barRoot.copyTextToClipboard(activeWindowMetadata(), "up", "WIN", true);
            }
            function copyWorkspaceList(wsId, windowsArr) {
                const pad = wsId < 10 ? ("0" + wsId) : String(wsId);
                if (!windowsArr || windowsArr.length === 0) {
                    barRoot.copyTextToClipboard("WS " + pad + ": empty", "up", "LIST", false);
                    return;
                }
                let names = [];
                for (let i = 0; i < windowsArr.length; i++) {
                    names.push(windowsArr[i].appClass + (windowsArr[i].title ? (" (" + windowsArr[i].title + ")") : ""));
                }
                barRoot.copyTextToClipboard("WS " + pad + ": " + names.join(", "), "up", "LIST", true);
            }
            function smartPaste(target) { barRoot.smartPasteAction(target); }
            function captureRegion() { barRoot.captureRegionToClipboard(); }
            function copySystemSnapshot() {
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
            function searchPrimary() { barRoot.searchPrimarySelection(); }
            function copyAccentHex() {
                barRoot.copyTextToClipboard(barRoot.uiAccent.toString().toUpperCase(), "down", "HEX", false);
            }
            function appendClipInbox() { barRoot.appendClipToInbox(); }
            function wipeClipboard() { barRoot.wipeClipboard(); }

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
                readonly property real barFitScale: Math.max(0.52, Math.min(1.0, (height - 28) / Math.max(1, topIsland.height + bottomIsland.height)))
                opacity: barWindow.isFocusedMonitor ? 1.0 : 0.65
                Behavior on opacity {
                    NumberAnimation { duration: barRoot.uiDur(220); easing.type: barRoot.uiEaseStd }
                }

                BarUp_UI {
                    id: topIsland
                    barWindow: barWindow
                    scale: barContent.barFitScale
                    transformOrigin: Item.TopLeft
                }

                BarDown_UI {
                    id: bottomIsland
                    barWindow: barWindow
                    scale: barContent.barFitScale
                    transformOrigin: Item.BottomLeft
                }
            }
        }
    }
}