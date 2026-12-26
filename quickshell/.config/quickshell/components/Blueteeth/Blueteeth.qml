pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../Shared"

PanelWindow {
    id: root

    // IPC: quickshell ipc call blueteeth toggle | open | close
    property bool overlayVisible: false
    property bool animShown: false
    property bool windowAnimating: false
    property real slashProg: -1.0
    property real chromaFlash: 0.0

    // =====================================================================
    // === DEVX STYLE ENGINE (~/.config/quickshell/devx-ui.json)
    // =====================================================================
    readonly property string uiCfgPath: (Quickshell.env("HOME") || "") + "/.config/quickshell/devx-ui.json"
    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/blueteeth_helper").toString().replace(/^file:\/\//, "")
    )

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
    property string fontOverride: ""
    property bool solidSurfaces: false
    property string animProfile: "auto"
    property real animSpeed: 1.0
    property real overshootMul: 1.0
    property bool reduceMotion: false
    property bool animWindow: true
    property bool animHover: true
    property bool perfMode: false
    property bool showWindowControls: true
    property int nowHour: new Date().getHours()

    readonly property var uiCfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo",
        "accentMode", "customAccent", "dynamicColor",
        "radiusOverride", "opacityOverride", "fontScale", "density",
        "fontOverride", "solidSurfaces", "animProfile", "animSpeed",
        "overshootMul", "reduceMotion", "animWindow", "animHover", "perfMode"
    ]

    // O(1) lookup maps for style & animation presets
    readonly property var stylePresetMap: ({
        "system":   { id: "system",   name: "DevX System",  accent: "",        r: 0.48, op: 0.96, card: 1.0,  font: "sans-serif",             anim: "manga",   border: 1, dyn: false,
                      dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },
                      light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
        "oneui":    { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",             anim: "oneui",   border: 0, dyn: false,
                      dark:  { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" },
                      light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        "material": { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",            anim: "m3",      border: 0, dyn: true,
                      dark:  { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" },
                      light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        "coloros":  { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",              anim: "coloros", border: 0, dyn: false,
                      dark:  { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" },
                      light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        "hyperos":  { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",                 anim: "hyperos", border: 0, dyn: false,
                      dark:  { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" },
                      light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        "ios":      { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.80, card: 0.85, font: "SF Pro Display",         anim: "ios",     border: 1, dyn: false,
                      dark:  { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" },
                      light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        "nothing":  { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",          anim: "minimal", border: 1, dyn: false,
                      dark:  { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" },
                      light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        "fluent":   { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text", anim: "fluent",  border: 1, dyn: false,
                      dark:  { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" },
                      light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        "macos":    { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",            anim: "macos",   border: 1, dyn: false,
                      dark:  { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" },
                      light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        "gnome":    { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",           anim: "gnome",   border: 0, dyn: false,
                      dark:  { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" },
                      light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        "kde":      { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",              anim: "kde",     border: 1, dyn: false,
                      dark:  { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" },
                      light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        "lite":     { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",             anim: "off",     border: 1, dyn: false,
                      dark:  { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" },
                      light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    })

    readonly property var animProfileMap: ({
        "manga":   { id: "manga",   mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.12, openScale: 0.95, openY: 10 },
        "oneui":   { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, openScale: 0.93, openY: 0 },
        "m3":      { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.5,  openScale: 0.89, openY: 0 },
        "coloros": { id: "coloros", mul: 1.15, std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  openScale: 0.90, openY: 0 },
        "hyperos": { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  openScale: 0.92, openY: 0 },
        "ios":     { id: "ios",     mul: 1.05, std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.2,  openScale: 0.96, openY: 28 },
        "fluent":  { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.98, openY: 18 },
        "macos":   { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  openScale: 0.97, openY: 0 },
        "gnome":   { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.96, openY: 0 },
        "kde":     { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 0.97, openY: 0 },
        "minimal": { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 1.0,  openY: 0 },
        "off":     { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  openScale: 1.0,  openY: 0 }
    })

    function inRange(h: int, from: int, to: int): bool {
        if (from === to) return false;
        return from < to ? (h >= from && h < to) : (h >= from || h < to);
    }

    function onColor(c: color): color {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.56 ? "#101114" : "#ffffff";
    }

    function r(n: real): int { return Math.max(0, Math.round(n * rMul)); }
    function fs(n: real): int { return Math.max(8, Math.round(n * fontScale)); }
    function dur(ms: int): int { return perfMode ? 0 : Math.round(ms * durMul); }

    readonly property var sty: stylePresetMap[stylePreset] || stylePresetMap["system"]
    readonly property string _motKey: reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile)
    readonly property var mot: animProfileMap[_motKey] || animProfileMap["manga"]
    readonly property bool editFx: !reduceMotion && !perfMode && durMul > 0
    readonly property bool allowBehaviors: !perfMode && durMul > 0
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))

    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system"))
                                       ? Theme.accentPrimary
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
        return isDark ? sty.dark : sty.light;
    }

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color cOnAccent: onColor(accent)
    readonly property color cOk: "#22c55e"
    readonly property color cDanger: "#ff3b5c"
    readonly property color cChromaA: "#00f0ff"
    readonly property color cChromaB: "#ff2a6d"

    readonly property real rMul: radiusOverride >= 0 ? radiusOverride : Math.min(sty.r, 0.62)
    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real densK: density === "compact" ? 0.88 : (density === "comfy" ? 1.12 : 1.0)
    readonly property color cardColor: solid ? cSurface : Qt.alpha(cSurface, Math.max(0.76, Math.min(0.96, panelAlpha * 0.92)))
    readonly property color inkBorder: Qt.alpha(cText, isDark ? 0.18 : 0.22)
    readonly property color inkBorderActive: Qt.alpha(accent, 0.78)
    readonly property color hardShadow: Qt.alpha(isDark ? "#000000" : cText, isDark ? 0.55 : 0.14)
    readonly property color hardShadowActive: Qt.alpha(accent, isDark ? 0.38 : 0.28)

    // Cached alpha colors (zero Qt.alpha calls inside delegates)
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.46 : 0.24)
    readonly property color cPanelBg: Qt.alpha(cBg, panelAlpha)
    readonly property color cOkTint: Qt.alpha(cOk, 0.16)
    readonly property color cOkBorder: Qt.alpha(cOk, 0.55)
    readonly property color cAccentTint: Qt.alpha(accent, 0.16)
    readonly property color cAccentTintSoft: Qt.alpha(accent, 0.13)
    readonly property color cAccentTint20: Qt.alpha(accent, 0.20)
    readonly property color cAccentBorder: Qt.alpha(accent, 0.55)
    readonly property color cDangerTint: Qt.alpha(cDanger, 0.16)
    readonly property color cDangerBorder: Qt.alpha(cDanger, 0.62)
    readonly property color cDangerShadow: Qt.alpha(cDanger, 0.25)
    readonly property color cDimTint: Qt.alpha(cTextDim, 0.14)
    readonly property color cHoverTint: Qt.alpha(cText, 0.06)
    readonly property color cIconDimTint: Qt.alpha(cText, 0.07)
    readonly property color cSurface85: Qt.alpha(cBg, 0.85)
    readonly property color cTrackBg: Qt.alpha(cText, 0.12)
    readonly property color cSlashBg: Qt.alpha(accent, 0.24)
    readonly property color cSlashCore: Qt.alpha("#ffffff", 0.65)

    // Cached radii & font sizes
    readonly property int rad5: r(5)
    readonly property int rad6: r(6)
    readonly property int rad8: r(8)
    readonly property int rad9: r(9)
    readonly property int rad10: r(10)
    readonly property int rad12: r(12)
    readonly property int rad14: r(14)
    readonly property int rad16: r(16)
    readonly property int rad24: r(24)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs13: fs(13)
    readonly property int fs16: fs(16)
    readonly property int fs23: fs(23)

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul

    // =====================================================================
    // === BLUETOOTH & AUDIO STATE
    // =====================================================================
    property bool adapterAvailable: true
    property bool btPowered: false
    property string adapterName: "Bluetooth"
    property bool scanning: false
    property bool busy: false
    property string busyMac: ""
    property string statusText: ""
    property string errorText: ""

    property var devices: []
    property var sinks: []
    property var activeSink: null
    property int connectedCount: 0
    property int localVol: 50
    property string _lastDevicesJson: ""
    property string _lastSinksJson: ""
    property double _lastStatusMs: 0
    property int _pendingVolPct: -1

    readonly property string statePillLabel: !adapterAvailable
        ? "NO ADAPTER"
        : (scanning ? "SCANNING" : (btPowered ? (connectedCount > 0 ? "LINKED • " + connectedCount : "STANDBY") : "OFFLINE"))
    readonly property color statePillColor: btPowered ? (connectedCount > 0 ? cOk : accent) : cTextDim
    readonly property color statePillBg: btPowered ? (connectedCount > 0 ? cOkTint : cAccentTint) : cDimTint
    readonly property color statePillBorder: btPowered ? (connectedCount > 0 ? cOkBorder : cAccentBorder) : inkBorder

    visible: overlayVisible || windowAnimating || container.opacity > 0.01
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-blueteeth"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    Component.onDestruction: {
        winAnimTimer.stop();
        statusClearTimer.stop();
        openDeferTimer.stop();
        volThrottleTimer.stop();
        pollTimer.stop();
        if (statusProc.running) statusProc.running = false;
        if (audioProc.running) audioProc.running = false;
    }

    function applyUiCfg(d: var): void {
        if (!d) return;
        const ov = (d.componentOverrides && d.componentOverrides["bluetooth"] && d.componentOverrides["bluetooth"].enabled === true)
            ? d.componentOverrides["bluetooth"] : null;
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i];
            const rawVal = (ov && ov[k] !== undefined && ov[k] !== null) ? ov[k] : d[k];
            if (rawVal !== undefined && rawVal !== null) {
                const val = (k === "stylePreset" && rawVal === "devx-system") ? "system" : rawVal;
                if (root[k] !== val) root[k] = val;
            }
        }
    }

    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if ((id === "" || id === "bluetooth") && Theme._rawUiCfg && Object.keys(Theme._rawUiCfg).length > 0) {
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
            const raw = (text() || "").trim();
            if (!raw || raw === _lastUiCfgRaw) return;
            _lastUiCfgRaw = raw;
            try {
                root.applyUiCfg(JSON.parse(raw));
            } catch (e) {}
        }
    }

    function triggerEditSlash(): void {
        if (!editFx) return;
        slashAnim.restart();
        chromaAnim.restart();
    }

    function setTransientStatus(msg: string): void {
        statusText = msg;
        if (msg.length > 0 && !busy && !scanning && busyMac === "") statusClearTimer.restart();
        else statusClearTimer.stop();
    }

    function open(): void {
        if (overlayVisible) {
            Qt.callLater(() => { if (root.overlayVisible) keyCatcher.forceActiveFocus(); });
            return;
        }
        if (colorMode === "auto") nowHour = new Date().getHours();
        overlayVisible = true;
        errorText = "";
        if ((Date.now() - _lastStatusMs) > 2000 || devices.length === 0) {
            openDeferTimer.restart();
        }
        triggerEditSlash();
        Qt.callLater(() => { if (root.overlayVisible) keyCatcher.forceActiveFocus(); });
    }

    function close(): void {
        overlayVisible = false;
        openDeferTimer.stop();
        if (statusProc.running) statusProc.running = false;
    }

    function toggle(): void {
        if (overlayVisible) close();
        else open();
    }

    onOverlayVisibleChanged: {
        windowAnimating = animWindow && !perfMode && durMul > 0;
        if (windowAnimating) winAnimTimer.restart();
        else winAnimTimer.stop();
        animShown = overlayVisible;
    }

    Timer {
        id: winAnimTimer
        interval: Math.max(180, root.dur(300))
        repeat: false
        onTriggered: root.windowAnimating = false
    }

    Timer {
        id: openDeferTimer
        interval: 200
        onTriggered: if (root.overlayVisible) root.refreshStatus()
    }

    Timer {
        id: statusClearTimer
        interval: 3000
        onTriggered: if (!root.busy && !root.scanning && root.busyMac === "") root.statusText = ""
    }

    Timer {
        id: volThrottleTimer
        interval: 60
        onTriggered: {
            if (root._pendingVolPct >= 0) {
                const v = root._pendingVolPct;
                root._pendingVolPct = -1;
                root.sendAudioCmd(["set-volume", String(v), "--audio-only"]);
            }
        }
    }

    NumberAnimation {
        id: slashAnim
        target: root
        property: "slashProg"
        from: 0.0
        to: 1.0
        duration: root.dur(230)
        easing.type: Easing.OutExpo
        onStopped: root.slashProg = -1.0
    }

    SequentialAnimation {
        id: chromaAnim
        NumberAnimation { target: root; property: "chromaFlash"; from: 0.0; to: 1.0; duration: 75; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "chromaFlash"; from: 1.0; to: 0.0; duration: 190; easing.type: Easing.OutCubic }
    }

    function applyPayload(data: var): void {
        if (!data) return;
        if (data.error) {
            errorText = String(data.error);
            return;
        }
        errorText = "";
        if (data.message) setTransientStatus(String(data.message));

        if (data.controller) {
            adapterAvailable = Boolean(data.controller.available);
            btPowered = Boolean(data.controller.powered);
            adapterName = data.controller.name || "Bluetooth";
        }
        if (Array.isArray(data.devices)) {
            const dj = JSON.stringify(data.devices);
            if (dj !== _lastDevicesJson) {
                _lastDevicesJson = dj;
                devices = data.devices;
                let c = 0;
                for (let i = 0; i < data.devices.length; i++) {
                    if (data.devices[i] && data.devices[i].connected) c++;
                }
                connectedCount = c;
            }
        }
        if (Array.isArray(data.sinks)) {
            const sj = JSON.stringify(data.sinks);
            if (sj !== _lastSinksJson) {
                _lastSinksJson = sj;
                sinks = data.sinks;
            }
        }
        if (data.activeSink !== undefined) {
            activeSink = data.activeSink || null;
            if (activeSink && !volSlider.pressed) {
                localVol = Math.min(100, Number(activeSink.volume) || 0);
            }
        }
    }

    function runCmd(args: var, onDone: var): void {
        const proc = helperFactory.createObject(root, {
            command: [root.helperPath].concat(args)
        });
        proc.finished.connect(function(out) {
            let parsed = null;
            try {
                const raw = (out || "").trim();
                if (raw) parsed = JSON.parse(raw);
            } catch (e) {
                root.errorText = "Helper parse error";
            }
            if (parsed) root.applyPayload(parsed);
            if (onDone) onDone(parsed);
            proc.destroy();
        });
        proc.running = true;
    }

    function sendAudioCmd(args: var): void {
        if (audioProc.running) audioProc.running = false;
        audioProc.command = [root.helperPath].concat(args);
        audioProc.running = true;
    }

    function refreshStatus(): void {
        if (statusProc.running) return;
        _lastStatusMs = Date.now();
        errorText = "";
        statusProc.command = [root.helperPath, "status"];
        statusProc.running = true;
    }

    function togglePower(): void {
        if (busy) return;
        busy = true;
        errorText = "";
        triggerEditSlash();
        statusClearTimer.stop();
        statusText = btPowered ? "CUTTING SIGNAL..." : "POWERING ADAPTER...";
        runCmd(["power", btPowered ? "off" : "on"], function() { root.busy = false; });
    }

    function startScan(): void {
        if (scanning || !btPowered) return;
        scanning = true;
        errorText = "";
        triggerEditSlash();
        statusClearTimer.stop();
        statusText = "SCANNING FREQUENCIES (6S)...";
        runCmd(["scan"], function() { root.scanning = false; });
    }

    function toggleDevice(dev: var): void {
        if (!dev || busyMac !== "") return;
        busyMac = dev.mac;
        errorText = "";
        triggerEditSlash();
        statusClearTimer.stop();
        const action = dev.connected ? "disconnect" : "connect";
        statusText = (dev.connected ? "UNLINKING " : "LINKING ") + dev.name + "...";
        runCmd([action, dev.mac], function() { root.busyMac = ""; });
    }

    function forgetDevice(dev: var): void {
        if (!dev || busyMac !== "") return;
        busyMac = dev.mac;
        errorText = "";
        statusClearTimer.stop();
        statusText = "PURGING " + dev.name + "...";
        runCmd(["remove", dev.mac], function() { root.busyMac = ""; });
    }

    function switchSink(sink: var): void {
        if (!sink || sink.isDefault) return;
        errorText = "";
        triggerEditSlash();
        setTransientStatus("ROUTING AUDIO → " + sink.name);
        sendAudioCmd(["set-sink", String(sink.id), "--audio-only"]);
    }

    function scheduleVolume(pct: real, immediate: bool): void {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        localVol = clamped;
        if (immediate) {
            volThrottleTimer.stop();
            _pendingVolPct = -1;
            sendAudioCmd(["set-volume", String(clamped), "--audio-only"]);
        } else {
            _pendingVolPct = clamped;
            if (!volThrottleTimer.running) volThrottleTimer.start();
        }
    }

    function toggleMute(): void {
        errorText = "";
        triggerEditSlash();
        sendAudioCmd(["toggle-mute", "--audio-only"]);
    }

    function deviceGlyph(dev: var): string {
        const ic = (dev && dev.icon ? String(dev.icon) : "").toLowerCase();
        if (ic.indexOf("head") >= 0 || (dev && dev.isAudio)) return "\uf025";
        if (ic.indexOf("keyboard") >= 0) return "\uf11c";
        if (ic.indexOf("mouse") >= 0) return "\uf245";
        if (ic.indexOf("phone") >= 0) return "\uf10b";
        if (ic.indexOf("gaming") >= 0 || ic.indexOf("joypad") >= 0) return "\uf11b";
        return "\uf293";
    }

    function sinkGlyph(sink: var): string {
        if (!sink) return "\uf028";
        if (sink.kind === "bluetooth") return "\uf025";
        if (sink.kind === "external") return "\uf108";
        return "\uf109";
    }

    // Static reusable Process for periodic status polling
    Process {
        id: statusProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try { root.applyPayload(JSON.parse(raw)); } catch (e) {}
            }
        }
    }

    // Static reusable Process for instant --audio-only volume/mute/sink actions
    Process {
        id: audioProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try { root.applyPayload(JSON.parse(raw)); } catch (e) {}
            }
        }
    }

    // Factory using StdioCollector (zero O(n^2) string concat, guaranteed finish on exit)
    Component {
        id: helperFactory
        Process {
            id: p
            property string outBuf: ""
            property bool outDone: false
            property bool exitedDone: false
            signal finished(string output)
            function tryEmit(): void {
                if (outDone && exitedDone) p.finished(p.outBuf);
            }
            stdout: StdioCollector {
                onStreamFinished: {
                    p.outBuf = text || "";
                    p.outDone = true;
                    p.tryEmit();
                }
            }
            onExited: {
                p.exitedDone = true;
                p.tryEmit();
            }
        }
    }

    Timer {
        id: pollTimer
        interval: 4500
        running: root.overlayVisible && !root.scanning && root.busyMac === ""
        repeat: true
        onTriggered: root.refreshStatus()
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: root.close()
        Keys.onPressed: function(ev) {
            if (ev.key === Qt.Key_R) {
                root.triggerEditSlash();
                root.refreshStatus();
                ev.accepted = true;
            } else if (ev.key === Qt.Key_S) {
                if (root.btPowered && !root.scanning) root.startScan();
                ev.accepted = true;
            } else if (ev.key === Qt.Key_P) {
                root.togglePower();
                ev.accepted = true;
            } else if (ev.key === Qt.Key_M) {
                root.toggleMute();
                ev.accepted = true;
            }
        }

        // Dimmed backdrop (hidden when transparent)
        Rectangle {
            anchors.fill: parent
            color: root.cBackdrop
            opacity: container.opacity
            visible: opacity > 0.001
            MouseArea { anchors.fill: parent; hoverEnabled: false; onClicked: root.close() }
        }

        // Main Manga-Edit Floating Frame
        Item {
            id: container
            width: Math.round(Math.min(540, parent.width - 36))
            height: Math.round(Math.min(690, parent.height - 44))
            anchors.centerIn: parent

            layer.enabled: root.windowAnimating && !root.perfMode
            layer.smooth: true
            opacity: root.animShown ? 1.0 : 0.0
            scale: (root.animShown || !root.animWindow) ? 1.0 : root.mot.openScale

            transform: Translate {
                y: (root.animShown || !root.animWindow) ? 0 : root.mot.openY
                Behavior on y {
                    enabled: root.animWindow && root.allowBehaviors
                    NumberAnimation {
                        duration: root.dur(260)
                        easing.type: root.overlayVisible ? root.easeEmph : root.easeStd
                        easing.overshoot: root.overlayVisible ? root.overshoot : 0
                    }
                }
            }
            Behavior on opacity {
                enabled: root.animWindow && root.allowBehaviors
                NumberAnimation { duration: root.dur(root.overlayVisible ? 190 : 140); easing.type: root.easeStd }
            }
            Behavior on scale {
                enabled: root.animWindow && root.allowBehaviors
                NumberAnimation {
                    duration: root.dur(root.overlayVisible ? 275 : 160)
                    easing.type: root.overlayVisible ? root.easeEmph : root.easeStd
                    easing.overshoot: root.overlayVisible ? root.overshoot : 0
                }
            }

            // Chromatic split ghost frames (GPU Translate)
            Rectangle {
                visible: root.chromaFlash > 0.01
                width: parent.width
                height: parent.height
                radius: root.rad24
                color: "transparent"
                border.width: 2
                border.color: root.cChromaA
                opacity: 0.55 * root.chromaFlash
                transform: Translate { x: -4 * root.chromaFlash; y: 2 * root.chromaFlash }
            }
            Rectangle {
                visible: root.chromaFlash > 0.01
                width: parent.width
                height: parent.height
                radius: root.rad24
                color: "transparent"
                border.width: 2
                border.color: root.cChromaB
                opacity: 0.55 * root.chromaFlash
                transform: Translate { x: 4 * root.chromaFlash; y: -2 * root.chromaFlash }
            }

            // Hard manga paper-offset drop shadow
            Rectangle {
                x: 5; y: 5
                width: parent.width
                height: parent.height
                radius: root.rad24
                color: root.btPowered ? root.hardShadowActive : root.hardShadow
            }

            // Main ink-framed panel (clip ONLY during 230ms slash sweep!)
            Rectangle {
                id: mainPanel
                anchors.fill: parent
                radius: root.rad24
                color: root.cPanelBg
                border.width: 2
                border.color: root.btPowered ? root.inkBorderActive : root.inkBorder
                clip: root.slashProg >= 0.0

                MouseArea { anchors.fill: parent; hoverEnabled: false }

                // Lazy screentone Canvas (0 memory & 0 layer in perfMode)
                Loader {
                    anchors.fill: parent
                    active: !root.perfMode
                    sourceComponent: Component {
                        Canvas {
                            id: screentone
                            opacity: root.isDark ? 0.09 : 0.08
                            layer.enabled: true
                            property bool dirty: true

                            function repaintIfReady(): void {
                                if (visible && width > 0 && height > 0) {
                                    dirty = false;
                                    requestPaint();
                                }
                            }
                            onVisibleChanged: if (visible && dirty) repaintIfReady()
                            onWidthChanged: { dirty = true; repaintIfReady(); }
                            onHeightChanged: { dirty = true; repaintIfReady(); }

                            onPaint: {
                                if (width <= 0 || height <= 0) return;
                                dirty = false;
                                const ctx = getContext("2d");
                                ctx.reset();
                                ctx.fillStyle = root.isDark ? "#ffffff" : "#111116";
                                const invW = 0.65 / width;
                                const invH = 0.35 / height;
                                for (let x = 8; x < width; x += 14) {
                                    const xb = x * invW + 0.35;
                                    for (let y = 8; y < height; y += 14) {
                                        const cornerBias = xb - y * invH;
                                        if (cornerBias > 0.42) {
                                            const sz = cornerBias > 0.78 ? 2.4 : 1.5;
                                            ctx.fillRect(x, y, sz, sz);
                                        }
                                    }
                                }
                                ctx.strokeStyle = root.accent.toString();
                                ctx.lineWidth = 1.5;
                                for (let k = 0; k < 5; k++) {
                                    ctx.beginPath();
                                    ctx.moveTo(width - 140 + k * 24, 0);
                                    ctx.lineTo(width, 95 - k * 16);
                                    ctx.stroke();
                                }
                            }

                            Connections {
                                target: root
                                function onIsDarkChanged() { screentone.dirty = true; screentone.repaintIfReady(); }
                                function onAccentChanged() { screentone.dirty = true; screentone.repaintIfReady(); }
                            }
                        }
                    }
                }

                // Tilted Japanese manga editorial watermark
                Text {
                    anchors { right: parent.right; bottom: parent.bottom; rightMargin: -12; bottomMargin: 28 }
                    text: "ブルートゥース // 02"
                    textFormat: Text.PlainText
                    rotation: -11
                    color: root.cText
                    opacity: root.isDark ? 0.045 : 0.055
                    font.family: root.fontMono
                    font.pixelSize: 42
                    font.bold: true
                }

                // Katana slash sweep (GPU Translate)
                Item {
                    visible: root.slashProg >= 0.0
                    y: -30
                    x: 0
                    width: 34
                    height: mainPanel.height + 60
                    rotation: -16
                    z: 40
                    transform: Translate { x: -80 + root.slashProg * (mainPanel.width + 180) }

                    Rectangle { anchors.fill: parent; color: root.cSlashBg }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 4; height: parent.height; color: root.cSlashCore }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 14

                    // =====================================================
                    // === HEADER BAR
                    // =====================================================
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            WindowControls_UI {
                                showWindowControls: root.showWindowControls
                                windowClass: "devx-blueteeth"
                                windowTitle: "Blueteeth"
                                styleModuleId: "bluetooth"
                                styleModuleTitle: "Bluetooth"
                                isMaximized: false
                                onCloseRequested: root.close()
                                onMinimizeRequested: root.close()
                            }

                            Text {
                                text: "VOL. 02 // WIRELESS LINK"
                                textFormat: Text.PlainText
                                color: root.cTextDim
                                opacity: 0.72
                                font.family: root.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                font.letterSpacing: 1.8
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: statePillTxt.implicitWidth + 16
                                radius: root.rad8
                                color: root.statePillBg
                                border.width: 1
                                border.color: root.statePillBorder
                                Text {
                                    id: statePillTxt
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: root.statePillLabel
                                    textFormat: Text.PlainText
                                    font.family: root.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    font.letterSpacing: 1.0
                                    color: root.statePillColor
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            // Chromatic title stack (GPU Translate)
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34

                                Text {
                                    visible: root.chromaFlash > 0.01
                                    text: "BLUETEETH"
                                    textFormat: Text.PlainText
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs23
                                    font.bold: true
                                    font.letterSpacing: 1.6
                                    color: root.cChromaA
                                    opacity: 0.7 * root.chromaFlash
                                    transform: Translate { x: -2.5 * root.chromaFlash; y: 1 }
                                }
                                Text {
                                    visible: root.chromaFlash > 0.01
                                    text: "BLUETEETH"
                                    textFormat: Text.PlainText
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs23
                                    font.bold: true
                                    font.letterSpacing: 1.6
                                    color: root.cChromaB
                                    opacity: 0.7 * root.chromaFlash
                                    transform: Translate { x: 2.5 * root.chromaFlash; y: -1 }
                                }

                                RowLayout {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    Text {
                                        text: "BLUETEETH"
                                        textFormat: Text.PlainText
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs23
                                        font.bold: true
                                        font.letterSpacing: 1.6
                                        color: root.cText
                                    }
                                    Text {
                                        text: "//"
                                        textFormat: Text.PlainText
                                        font.family: root.fontMono
                                        font.pixelSize: root.fs16
                                        font.bold: true
                                        color: root.accent
                                    }
                                    Text {
                                        text: root.adapterName
                                        textFormat: Text.PlainText
                                        font.family: root.fontMono
                                        font.pixelSize: root.fs11
                                        color: root.cTextDim
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: 110
                                    }
                                }
                            }

                            // Manga Power Switch
                            Item {
                                Layout.preferredWidth: 58
                                Layout.preferredHeight: 30
                                Rectangle {
                                    x: 2; y: 2
                                    width: parent.width - 2; height: parent.height - 2
                                    radius: root.rad10
                                    color: root.btPowered ? root.hardShadowActive : root.hardShadow
                                }
                                Rectangle {
                                    x: pwrMa.pressed ? 1 : 0
                                    y: pwrMa.pressed ? 1 : 0
                                    width: parent.width - 2; height: parent.height - 2
                                    radius: root.rad10
                                    color: root.btPowered ? root.accent : root.cardColor
                                    border.width: 1.5
                                    border.color: root.btPowered ? root.inkBorderActive : root.inkBorder
                                    opacity: root.busy ? 0.6 : 1.0
                                    Behavior on color { enabled: root.allowBehaviors; ColorAnimation { duration: root.dur(160) } }

                                    Text {
                                        anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 7 }
                                        visible: root.btPowered
                                        text: "ON"
                                        textFormat: Text.PlainText
                                        font.family: root.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: root.cOnAccent
                                    }
                                    Text {
                                        anchors { verticalCenter: parent.verticalCenter; right: parent.right; rightMargin: 6 }
                                        visible: !root.btPowered
                                        text: "OFF"
                                        textFormat: Text.PlainText
                                        font.family: root.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: root.cTextDim
                                    }
                                    Rectangle {
                                        width: 18; height: 18; radius: root.rad6
                                        y: 5
                                        x: root.btPowered ? parent.width - width - 5 : 5
                                        color: root.btPowered ? root.cOnAccent : root.cTextDim
                                        Behavior on x { enabled: root.allowBehaviors; NumberAnimation { duration: root.dur(170); easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                                    }
                                }
                                MouseArea {
                                    id: pwrMa
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.togglePower()
                                }
                            }

                            // Manga Scan Button
                            Item {
                                Layout.preferredHeight: 30
                                Layout.preferredWidth: scanLbl.implicitWidth + 24
                                Rectangle {
                                    x: 2; y: 2
                                    width: parent.width - 2; height: parent.height - 2
                                    radius: root.rad10
                                    color: root.scanning ? root.hardShadowActive : root.hardShadow
                                }
                                Rectangle {
                                    x: scanMa.pressed ? 1 : 0
                                    y: scanMa.pressed ? 1 : 0
                                    width: parent.width - 2; height: parent.height - 2
                                    radius: root.rad10
                                    color: root.scanning ? root.accent : root.cardColor
                                    border.width: 1.5
                                    border.color: root.scanning ? root.inkBorderActive : root.inkBorder
                                    opacity: root.btPowered ? 1.0 : 0.45
                                    Text {
                                        id: scanLbl
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: root.scanning ? "SCAN..." : "SCAN"
                                        textFormat: Text.PlainText
                                        font.family: root.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 0.8
                                        color: root.scanning ? root.cOnAccent : root.cText
                                    }
                                }
                                MouseArea {
                                    id: scanMa
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    enabled: root.btPowered && !root.scanning
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.startScan()
                                }
                            }

                            // Refresh Button
                            Item {
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                Rectangle { x: 2; y: 2; width: 28; height: 28; radius: root.rad10; color: root.hardShadow }
                                Rectangle {
                                    x: refMa.pressed ? 1 : 0
                                    y: refMa.pressed ? 1 : 0
                                    width: 28; height: 28; radius: root.rad10
                                    color: root.cardColor
                                    border.width: 1.5
                                    border.color: root.inkBorder
                                    Text {
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: "↻"
                                        textFormat: Text.PlainText
                                        font.pixelSize: 14
                                        font.bold: true
                                        color: root.cText
                                    }
                                }
                                MouseArea {
                                    id: refMa
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.triggerEditSlash(); root.refreshStatus(); }
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1.5
                        color: root.inkBorder
                    }

                    // =====================================================
                    // === CH.01 // AUDIO OUTPUT
                    // =====================================================
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: audioCard.implicitHeight + 3

                        Rectangle {
                            x: 3; y: 3
                            width: parent.width - 3
                            height: audioCard.implicitHeight
                            radius: root.rad16
                            color: root.hardShadow
                        }

                        Rectangle {
                            id: audioCard
                            readonly property bool hasSink: root.activeSink !== null
                            readonly property bool isMuted: hasSink && Boolean(root.activeSink.muted)
                            width: parent.width - 3
                            implicitHeight: audioCol.implicitHeight + 22
                            radius: root.rad16
                            color: root.cardColor
                            border.width: 1.5
                            border.color: root.inkBorder

                            ColumnLayout {
                                id: audioCol
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        text: "CH.01 //"
                                        textFormat: Text.PlainText
                                        font.family: root.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.accent
                                    }
                                    Text {
                                        text: "AUDIO OUTPUT"
                                        textFormat: Text.PlainText
                                        font.family: root.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 1.2
                                        color: root.cText
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        visible: audioCard.hasSink
                                        Layout.preferredHeight: 20
                                        Layout.preferredWidth: volTag.implicitWidth + 14
                                        radius: root.rad6
                                        color: audioCard.isMuted ? root.cDangerTint : root.cAccentTint
                                        border.width: 1
                                        border.color: audioCard.isMuted ? root.cDangerBorder : root.cAccentBorder
                                        Text {
                                            id: volTag
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: audioCard.hasSink ? (audioCard.isMuted ? "MUTED" : ("VOL " + root.localVol + "%")) : ""
                                            textFormat: Text.PlainText
                                            font.family: root.fontMono
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: audioCard.isMuted ? root.cDanger : root.accent
                                        }
                                    }
                                }

                                Flow {
                                    visible: root.sinks.length > 0
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Repeater {
                                        model: root.sinks
                                        delegate: Item {
                                            id: sinkWrap
                                            required property var modelData
                                            readonly property bool isDef: Boolean(modelData.isDefault)
                                            readonly property string glyph: root.sinkGlyph(modelData)
                                            height: 40
                                            width: Math.round(Math.min(audioCol.width, Math.max(150, sinkRow.implicitWidth + 28)))

                                            Rectangle {
                                                x: 2; y: 2
                                                width: parent.width - 2; height: parent.height - 2
                                                radius: root.rad12
                                                color: sinkWrap.isDef ? root.hardShadowActive : root.hardShadow
                                            }
                                            Rectangle {
                                                x: sinkMa.pressed ? 1 : 0
                                                y: sinkMa.pressed ? 1 : 0
                                                width: parent.width - 2; height: parent.height - 2
                                                radius: root.rad12
                                                color: sinkWrap.isDef ? root.cAccentTint : (sinkMa.containsMouse ? root.cHoverTint : root.cSurface85)
                                                border.width: sinkWrap.isDef ? 1.5 : 1
                                                border.color: sinkWrap.isDef ? root.inkBorderActive : root.inkBorder

                                                Rectangle {
                                                    visible: sinkWrap.isDef
                                                    width: 3
                                                    height: parent.height * 0.52
                                                    radius: 1.5
                                                    anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }
                                                    color: root.accent
                                                }

                                                RowLayout {
                                                    id: sinkRow
                                                    anchors { fill: parent; leftMargin: sinkWrap.isDef ? 12 : 10; rightMargin: 10 }
                                                    spacing: 7
                                                    Text {
                                                        text: sinkWrap.glyph
                                                        textFormat: Text.PlainText
                                                        font.family: root.fontMono
                                                        font.pixelSize: 13
                                                        color: sinkWrap.isDef ? root.accent : root.cTextDim
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: sinkWrap.modelData.name
                                                        textFormat: Text.PlainText
                                                        font.family: root.fontUi
                                                        font.pixelSize: root.fs12
                                                        font.bold: sinkWrap.isDef
                                                        color: sinkWrap.isDef ? root.cText : root.cTextDim
                                                        elide: Text.ElideRight
                                                    }
                                                    Text {
                                                        visible: sinkWrap.isDef
                                                        text: "ON"
                                                        textFormat: Text.PlainText
                                                        font.family: root.fontMono
                                                        font.pixelSize: 9
                                                        font.bold: true
                                                        color: root.cOk
                                                    }
                                                }
                                            }
                                            MouseArea {
                                                id: sinkMa
                                                anchors.fill: parent
                                                hoverEnabled: root.animHover && !root.perfMode
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.switchSink(sinkWrap.modelData)
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: root.sinks.length === 0
                                    text: "No audio outputs detected"
                                    textFormat: Text.PlainText
                                    font.family: root.fontMono
                                    font.pixelSize: 11
                                    color: root.cTextDim
                                }

                                // Volume bar (throttled + optimistic + wheel) + Mute button
                                RowLayout {
                                    Layout.fillWidth: true
                                    visible: audioCard.hasSink
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 32
                                        Layout.preferredHeight: 28
                                        radius: root.rad8
                                        color: audioCard.isMuted ? root.cDangerTint : root.cSurface85
                                        border.width: 1
                                        border.color: audioCard.isMuted ? root.cDanger : root.inkBorder
                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: audioCard.isMuted ? "\uf6a9" : "\uf028"
                                            textFormat: Text.PlainText
                                            font.family: root.fontMono
                                            font.pixelSize: 12
                                            color: audioCard.isMuted ? root.cDanger : root.cText
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleMute()
                                        }
                                    }

                                    Slider {
                                        id: volSlider
                                        Layout.fillWidth: true
                                        from: 0
                                        to: 100
                                        stepSize: 2
                                        value: root.localVol
                                        onMoved: root.scheduleVolume(value, false)
                                        onPressedChanged: if (!pressed) root.scheduleVolume(value, true)

                                        WheelHandler {
                                            onWheel: function(ev) {
                                                const step = ev.angleDelta.y > 0 ? 4 : -4;
                                                root.scheduleVolume(root.localVol + step, true);
                                            }
                                        }

                                        background: Rectangle {
                                            x: Math.round(volSlider.leftPadding)
                                            y: Math.round(volSlider.topPadding + volSlider.availableHeight / 2 - height / 2)
                                            width: Math.round(volSlider.availableWidth)
                                            height: 6
                                            radius: 3
                                            color: root.cTrackBg
                                            Rectangle {
                                                width: Math.round(volSlider.visualPosition * parent.width)
                                                height: parent.height
                                                radius: 3
                                                color: audioCard.isMuted ? root.cDanger : root.accent
                                            }
                                        }
                                        handle: Rectangle {
                                            x: Math.round(volSlider.leftPadding + volSlider.visualPosition * (volSlider.availableWidth - width))
                                            y: Math.round(volSlider.topPadding + volSlider.availableHeight / 2 - height / 2)
                                            width: 14
                                            height: 14
                                            radius: root.rad5
                                            color: root.cBg
                                            border.width: 2
                                            border.color: root.accent
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =====================================================
                    // === CH.02 // BLUETOOTH DEVICES
                    // =====================================================
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: "CH.02 //"
                            textFormat: Text.PlainText
                            font.family: root.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.accent
                        }
                        Text {
                            text: "DEVICES"
                            textFormat: Text.PlainText
                            font.family: root.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            font.letterSpacing: 1.2
                            color: root.cText
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "COUNT: " + (devList.count < 10 ? "0" : "") + devList.count
                            textFormat: Text.PlainText
                            font.family: root.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.cTextDim
                        }
                    }

                    ListView {
                        id: devList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 9
                        model: root.devices
                        reuseItems: true
                        cacheBuffer: 256
                        pixelAligned: true
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: contentHeight > height

                        delegate: Item {
                            id: devWrap
                            required property var modelData
                            required property int index
                            readonly property bool isConnected: Boolean(modelData.connected)
                            readonly property bool isPaired: Boolean(modelData.paired)
                            readonly property bool isBusy: root.busyMac === modelData.mac
                            readonly property string glyph: root.deviceGlyph(modelData)

                            width: devList.width
                            height: Math.round(64 * root.densK)

                            // Manga hard paper shadow
                            Rectangle {
                                x: 3; y: 3
                                width: parent.width - 3
                                height: parent.height - 3
                                radius: root.rad14
                                color: devWrap.isConnected ? root.hardShadowActive : root.hardShadow
                            }

                            Rectangle {
                                width: parent.width - 3
                                height: parent.height - 3
                                radius: root.rad14
                                color: devWrap.isConnected ? root.cAccentTintSoft : (rowHover.hovered ? root.cHoverTint : root.cardColor)
                                border.width: devWrap.isConnected ? 1.5 : 1
                                border.color: devWrap.isConnected ? root.inkBorderActive : root.inkBorder

                                HoverHandler {
                                    id: rowHover
                                    enabled: root.animHover && !root.perfMode
                                }

                                // Left vertical manga marker
                                Rectangle {
                                    width: 3.5
                                    radius: 2
                                    height: devWrap.isConnected ? Math.round(parent.height * 0.54) : 0
                                    anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }
                                    color: root.accent
                                    Behavior on height { enabled: root.allowBehaviors; NumberAnimation { duration: root.dur(240); easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                                }

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 13; rightMargin: 10 }
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 36
                                        Layout.preferredHeight: 36
                                        radius: root.rad9
                                        color: devWrap.isConnected ? root.cAccentTint20 : root.cIconDimTint
                                        border.width: 1
                                        border.color: devWrap.isConnected ? root.cAccentBorder : root.inkBorder
                                        rotation: (devWrap.isConnected && !root.perfMode) ? -4 : 0
                                        antialiasing: devWrap.isConnected && !root.perfMode
                                        Behavior on rotation { enabled: root.allowBehaviors; NumberAnimation { duration: root.dur(240); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: devWrap.glyph
                                            textFormat: Text.PlainText
                                            font.family: root.fontMono
                                            font.pixelSize: 15
                                            color: devWrap.isConnected ? root.accent : root.cTextDim
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                text: devWrap.modelData.name
                                                textFormat: Text.PlainText
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs13
                                                font.bold: true
                                                color: root.cText
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                            Rectangle {
                                                visible: devWrap.modelData.battery >= 0
                                                Layout.preferredHeight: 18
                                                Layout.preferredWidth: batTxt.implicitWidth + 10
                                                radius: root.rad5
                                                color: root.cOkTint
                                                border.width: 1
                                                border.color: root.cOkBorder
                                                Text {
                                                    id: batTxt
                                                    anchors.fill: parent
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    text: devWrap.modelData.battery + "%"
                                                    textFormat: Text.PlainText
                                                    font.family: root.fontMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    color: root.cOk
                                                }
                                            }
                                        }
                                        Text {
                                            text: (devWrap.isConnected ? "LINKED" : (devWrap.isPaired ? "PAIRED" : "NEARBY")) + " // " + devWrap.modelData.mac
                                            textFormat: Text.PlainText
                                            font.family: root.fontMono
                                            font.pixelSize: 10
                                            color: devWrap.isConnected ? root.cOk : root.cTextDim
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    // Tactile LINK / UNLINK button
                                    Item {
                                        Layout.preferredHeight: 30
                                        Layout.preferredWidth: actTxt.implicitWidth + 22
                                        Rectangle {
                                            x: 2; y: 2
                                            width: parent.width - 2; height: parent.height - 2
                                            radius: root.rad9
                                            color: devWrap.isConnected ? root.cDangerShadow : root.hardShadowActive
                                        }
                                        Rectangle {
                                            x: actMa.pressed ? 1 : 0
                                            y: actMa.pressed ? 1 : 0
                                            width: parent.width - 2; height: parent.height - 2
                                            radius: root.rad9
                                            color: devWrap.isConnected ? root.cDangerTint : root.accent
                                            border.width: 1.5
                                            border.color: devWrap.isConnected ? root.cDangerBorder : root.inkBorderActive
                                            opacity: devWrap.isBusy ? 0.6 : 1.0
                                            Text {
                                                id: actTxt
                                                anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: devWrap.isBusy ? "..." : (devWrap.isConnected ? "UNLINK" : "LINK")
                                                textFormat: Text.PlainText
                                                font.family: root.fontMono
                                                font.pixelSize: 11
                                                font.bold: true
                                                font.letterSpacing: 0.6
                                                color: devWrap.isConnected ? root.cDanger : root.cOnAccent
                                            }
                                        }
                                        MouseArea {
                                            id: actMa
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            enabled: root.btPowered && root.busyMac === ""
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleDevice(devWrap.modelData)
                                        }
                                    }

                                    // Forget paired device button
                                    Rectangle {
                                        visible: devWrap.isPaired
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        radius: root.rad8
                                        color: root.cSurface85
                                        border.width: 1
                                        border.color: root.inkBorder
                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: "×"
                                            textFormat: Text.PlainText
                                            font.pixelSize: 14
                                            color: root.cTextDim
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: false
                                            enabled: root.btPowered && root.busyMac === ""
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.forgetDevice(devWrap.modelData)
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: devList.count === 0
                            text: root.btPowered ? "NO SIGNAL // PRESS SCAN" : "ADAPTER OFF // FLIP SWITCH TO LINK"
                            textFormat: Text.PlainText
                            font.family: root.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: root.cTextDim
                        }
                    }

                    // =====================================================
                    // === EDITORIAL FOOTER
                    // =====================================================
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            Layout.fillWidth: true
                            text: root.errorText !== ""
                                  ? ("ERR // " + root.errorText)
                                  : (root.statusText !== "" ? root.statusText : "SUPER+B TOGGLE  •  ESC CLOSE")
                            textFormat: Text.PlainText
                            font.family: root.fontMono
                            font.pixelSize: 10
                            font.bold: root.errorText !== ""
                            color: root.errorText !== "" ? root.cDanger : root.cTextDim
                            elide: Text.ElideRight
                        }
                        Text {
                            text: "DEVX // BT"
                            textFormat: Text.PlainText
                            font.family: root.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.cTextDim
                            opacity: 0.55
                        }
                    }
                }
            }
        }
    }
}
