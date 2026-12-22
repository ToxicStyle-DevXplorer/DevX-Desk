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

    // ===  DEVX STYLE ENGINE (синхронизируется с ~/.config/quickshell/devx-ui.json)

    // =====================================================================

    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"

    readonly property string helperPath: decodeURIComponent(

        Qt.resolvedUrl("../../scripts/blueteeth_helper.py").toString().replace(/^file:\/\//, "")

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

    property real nowMs: Date.now()



    readonly property var uiCfgKeys: [

        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo",

        "accentMode", "customAccent", "dynamicColor",

        "radiusOverride", "opacityOverride", "fontScale", "density",

        "fontOverride", "solidSurfaces", "animProfile", "animSpeed",

        "overshootMul", "reduceMotion", "animWindow", "animHover", "perfMode"

    ]



    readonly property var stylePresets: [

        { id: "system",   name: "DevX System",  accent: "",        r: 0.48, op: 0.96, card: 1.0,  font: "sans-serif",

          anim: "manga",   border: 1, dyn: false,

          dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },

          light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },

        { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",

          anim: "oneui",   border: 0, dyn: false,

          dark:  { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" },

          light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },

        { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",

          anim: "m3",      border: 0, dyn: true,

          dark:  { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" },

          light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },

        { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",

          anim: "coloros", border: 0, dyn: false,

          dark:  { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" },

          light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },

        { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",

          anim: "hyperos", border: 0, dyn: false,

          dark:  { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" },

          light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },

        { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.80, card: 0.85, font: "SF Pro Display",

          anim: "ios",     border: 1, dyn: false,

          dark:  { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" },

          light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },

        { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",

          anim: "minimal", border: 1, dyn: false,

          dark:  { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" },

          light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },

        { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text",

          anim: "fluent",  border: 1, dyn: false,

          dark:  { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" },

          light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },

        { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",

          anim: "macos",   border: 1, dyn: false,

          dark:  { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" },

          light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },

        { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",

          anim: "gnome",   border: 0, dyn: false,

          dark:  { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" },

          light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },

        { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",

          anim: "kde",     border: 1, dyn: false,

          dark:  { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" },

          light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },

        { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",

          anim: "off",     border: 1, dyn: false,

          dark:  { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" },

          light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }

    ]



    readonly property var animProfiles: [

        { id: "manga",   mul: 0.95, std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.12, openScale: 0.95, openY: 10 },

        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, openScale: 0.93, openY: 0 },

        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.5,  openScale: 0.89, openY: 0 },

        { id: "coloros", mul: 1.15, std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  openScale: 0.90, openY: 0 },

        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  openScale: 0.92, openY: 0 },

        { id: "ios",     mul: 1.05, std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.2,  openScale: 0.96, openY: 28 },

        { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.98, openY: 18 },

        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  openScale: 0.97, openY: 0 },

        { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  openScale: 0.96, openY: 0 },

        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 0.97, openY: 0 },

        { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  openScale: 1.0,  openY: 0 },

        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  openScale: 1.0,  openY: 0 }

    ]



    function findById(list, id, fallbackIdx) {

        for (let i = 0; i < list.length; i++) if (list[i].id === id) return list[i];

        return list[fallbackIdx];

    }

    function inRange(h, from, to) {

        if (from === to) return false;

        return from < to ? (h >= from && h < to) : (h >= from || h < to);

    }

    function onColor(c) {

        const col = Qt.lighter(c, 1.0);

        return (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.62 ? "#101114" : "#ffffff";

    }

    function r(n) { return Math.max(0, Math.round(n * rMul)); }

    function fs(n) { return Math.max(8, Math.round(n * fontScale)); }

    function dur(ms) { return Math.round(ms * durMul); }



    readonly property var sty: findById(stylePresets, stylePreset, 0)

    // Манга-эдит визуал всегда активен в DevX System и мягко подстраивается под остальные пресеты

    readonly property bool isManga: stylePreset === "system"

    readonly property bool editFx: !reduceMotion && !perfMode && durMul > 0

    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)

    readonly property int nowHour: new Date(nowMs).getHours()

    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))

    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? Theme.accentPrimary

                                       : (accentMode === "custom" ? customAccent : sty.accent)

    readonly property color accent: {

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



    readonly property color cBg: pal.bg

    readonly property color cSurface: pal.surface

    readonly property color cText: pal.text

    readonly property color cTextDim: pal.dim

    readonly property color onAccent: onColor(accent)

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



    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)

    readonly property int easeStd: mot.std

    readonly property int easeEmph: perfMode ? mot.std : mot.emph

    readonly property real overshoot: mot.ov * overshootMul



    // =====================================================================

    // ===  BLUETOOTH & AUDIO STATE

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



    readonly property int connectedCount: {

        let c = 0;

        for (let i = 0; i < devices.length; i++) {

            if (devices[i] && devices[i].connected) c++;

        }

        return c;

    }



    visible: overlayVisible || container.opacity > 0.01

    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-blueteeth"

    WlrLayershell.layer: WlrLayer.Overlay

    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None



    function applyUiCfg(d) {

        if (!d) return;

        for (let i = 0; i < uiCfgKeys.length; i++) {

            const k = uiCfgKeys[i];

            if (d[k] !== undefined && d[k] !== null) {

                root[k] = (k === "stylePreset" && d[k] === "devx-system") ? "system" : d[k];

            }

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



    Component.onCompleted: {

        uiCfgFile.reload();

        nowMs = Date.now();

    }



    function triggerEditSlash() {

        if (!editFx) return;

        slashAnim.restart();

        chromaAnim.restart();

    }



    function open() {

        nowMs = Date.now();

        overlayVisible = true;

        errorText = "";

        refreshStatus();

        triggerEditSlash();

        keyCatcher.forceActiveFocus();

    }



    function close() {

        overlayVisible = false;

    }



    function toggle() {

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



    function applyPayload(data) {

        if (!data) return;

        if (data.error) {

            errorText = String(data.error);

            return;

        }

        errorText = "";

        if (data.message) statusText = String(data.message);

        if (data.controller) {

            adapterAvailable = Boolean(data.controller.available);

            btPowered = Boolean(data.controller.powered);

            adapterName = data.controller.name || "Bluetooth";

        }

        if (Array.isArray(data.devices)) devices = data.devices;

        if (Array.isArray(data.sinks)) sinks = data.sinks;

        activeSink = data.activeSink || null;

    }



    function runCmd(args, onDone) {

        const proc = helperFactory.createObject(root, {

            command: ["python3", root.helperPath].concat(args)

        });

        proc.finished.connect(out => {

            try {

                const parsed = JSON.parse((out || "").trim() || "{}");

                applyPayload(parsed);

                if (onDone) onDone(parsed);

            } catch (e) {

                errorText = "Helper parse error";

                if (onDone) onDone(null);

            }

            proc.destroy();

        });

        proc.running = true;

    }



    function refreshStatus() {

        runCmd(["status"], null);

    }



    function togglePower() {

        if (busy) return;

        busy = true;

        triggerEditSlash();

        statusText = btPowered ? "CUTTING SIGNAL..." : "POWERING ADAPTER...";

        runCmd(["power", btPowered ? "off" : "on"], () => { busy = false; });

    }



    function startScan() {

        if (scanning || !btPowered) return;

        scanning = true;

        triggerEditSlash();

        statusText = "SCANNING FREQUENCIES (6S)...";

        runCmd(["scan"], () => { scanning = false; });

    }



    function toggleDevice(dev) {

        if (!dev || busyMac !== "") return;

        busyMac = dev.mac;

        triggerEditSlash();

        const action = dev.connected ? "disconnect" : "connect";

        statusText = (dev.connected ? "UNLINKING " : "LINKING ") + dev.name + "...";

        runCmd([action, dev.mac], () => { busyMac = ""; });

    }



    function forgetDevice(dev) {

        if (!dev || busyMac !== "") return;

        busyMac = dev.mac;

        statusText = "PURGING " + dev.name + "...";

        runCmd(["remove", dev.mac], () => { busyMac = ""; });

    }



    function switchSink(sink) {

        if (!sink || sink.isDefault) return;

        triggerEditSlash();

        statusText = "ROUTING AUDIO → " + sink.name;

        runCmd(["set-sink", String(sink.id)], null);

    }



    function setVolume(pct) {

        runCmd(["set-volume", String(Math.round(pct))], null);

    }



    function toggleMute() {

        triggerEditSlash();

        runCmd(["toggle-mute"], null);

    }



    function deviceGlyph(dev) {

        const ic = (dev && dev.icon ? dev.icon : "").toLowerCase();

        if (ic.indexOf("head") >= 0 || (dev && dev.isAudio)) return "\uf025";

        if (ic.indexOf("keyboard") >= 0) return "\uf11c";

        if (ic.indexOf("mouse") >= 0) return "\uf245";

        if (ic.indexOf("phone") >= 0) return "\uf10b";

        if (ic.indexOf("gaming") >= 0 || ic.indexOf("joypad") >= 0) return "\uf11b";

        return "\uf293";

    }



    function sinkGlyph(sink) {

        if (!sink) return "\uf028";

        if (sink.kind === "bluetooth") return "\uf025";

        if (sink.kind === "external") return "\uf108";

        return "\uf109";

    }



    Component {

        id: helperFactory

        Process {

            id: p

            property string buf: ""

            signal finished(string output)

            stdout: SplitParser {

                splitMarker: ""

                onRead: chunk => { p.buf += chunk; }

            }

            onExited: p.finished(p.buf)

        }

    }



    Timer {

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



        // Dimmed backdrop — click outside to close

        Rectangle {

            anchors.fill: parent

            color: Qt.alpha("#000000", root.isDark ? 0.46 : 0.24)

            opacity: container.opacity

            MouseArea {

                anchors.fill: parent

                onClicked: root.close()

            }

        }



        // Main Manga-Edit Floating Frame

        Item {

            id: container

            width: Math.min(540, parent.width - 36)

            height: Math.min(690, parent.height - 44)

            anchors.centerIn: parent



            layer.enabled: root.windowAnimating

            layer.smooth: true

            opacity: root.animShown ? 1.0 : 0.0

            scale: (root.animShown || !root.animWindow) ? 1.0 : root.mot.openScale

            transform: Translate {

                y: (root.animShown || !root.animWindow) ? 0 : root.mot.openY

                Behavior on y {

                    enabled: root.durMul > 0

                    NumberAnimation {

                        duration: root.animWindow ? root.dur(260) : 0

                        easing.type: root.overlayVisible ? root.easeEmph : root.easeStd

                        easing.overshoot: root.overlayVisible ? root.overshoot : 0

                    }

                }

            }

            Behavior on opacity { NumberAnimation { duration: root.animWindow ? root.dur(root.overlayVisible ? 190 : 140) : 0; easing.type: root.easeStd } }

            Behavior on scale {

                enabled: root.durMul > 0

                NumberAnimation {

                    duration: root.animWindow ? root.dur(root.overlayVisible ? 275 : 160) : 0

                    easing.type: root.overlayVisible ? root.easeEmph : root.easeStd

                    easing.overshoot: root.overlayVisible ? root.overshoot : 0

                }

            }



            // TikTok Anime-Edit chromatic split ghost frames on action pulse

            Rectangle {

                visible: root.chromaFlash > 0.01

                x: -4 * root.chromaFlash

                y: 2 * root.chromaFlash

                width: parent.width

                height: parent.height

                radius: root.r(24)

                color: "transparent"

                border.width: 2

                border.color: Qt.alpha(root.cChromaA, 0.55 * root.chromaFlash)

            }

            Rectangle {

                visible: root.chromaFlash > 0.01

                x: 4 * root.chromaFlash

                y: -2 * root.chromaFlash

                width: parent.width

                height: parent.height

                radius: root.r(24)

                color: "transparent"

                border.width: 2

                border.color: Qt.alpha(root.cChromaB, 0.55 * root.chromaFlash)

            }



            // Hard manga paper-offset drop shadow

            Rectangle {

                x: 5

                y: 5

                width: parent.width

                height: parent.height

                radius: root.r(24)

                color: root.btPowered ? root.hardShadowActive : root.hardShadow

            }



            // Main ink-framed panel

            Rectangle {

                id: mainPanel

                anchors.fill: parent

                radius: root.r(24)

                color: Qt.alpha(root.cBg, root.panelAlpha)

                border.width: 2

                border.color: root.btPowered ? root.inkBorderActive : root.inkBorder

                clip: true



                // Absorb clicks inside panel

                MouseArea {

                    anchors.fill: parent

                    onClicked: {}

                }



                // Manga screentone halftone dot grid + diagonal speed accents (GPU-cached)

                Canvas {

                    id: screentone

                    anchors.fill: parent

                    opacity: root.isDark ? 0.09 : 0.08

                    layer.enabled: true

                    property bool dirty: true

                    function repaintIfReady() {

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

                        // Halftone dots concentrated toward top-right & bottom-left

                        ctx.fillStyle = root.isDark ? "#ffffff" : "#111116";

                        for (let x = 8; x < width; x += 14) {

                            for (let y = 8; y < height; y += 14) {

                                const cornerBias = (x / width) * 0.65 + (1 - y / height) * 0.35;

                                if (cornerBias > 0.42) {

                                    const sz = cornerBias > 0.78 ? 2.4 : 1.5;

                                    ctx.fillRect(x, y, sz, sz);

                                }

                            }

                        }

                        // Crisp manga speed lines at top-right corner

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



                // Tilted Japanese manga editorial watermark

                Text {

                    anchors.right: parent.right

                    anchors.bottom: parent.bottom

                    anchors.rightMargin: -12

                    anchors.bottomMargin: 28

                    text: "ブルートゥース // 02"

                    rotation: -11

                    color: root.cText

                    opacity: root.isDark ? 0.045 : 0.055

                    font.family: root.fontMono

                    font.pixelSize: 42

                    font.bold: true

                }



                // Katana slash sweep effect across panel

                Item {

                    visible: root.slashProg >= 0.0

                    y: -30

                    x: -80 + root.slashProg * (mainPanel.width + 180)

                    width: 34

                    height: mainPanel.height + 60

                    rotation: -16

                    z: 40

                    Rectangle {

                        anchors.fill: parent

                        color: Qt.alpha(root.accent, 0.24)

                    }

                    Rectangle {

                        anchors.horizontalCenter: parent.horizontalCenter

                        width: 4

                        height: parent.height

                        color: Qt.alpha("#ffffff", 0.65)

                    }

                }



                ColumnLayout {

                    anchors.fill: parent

                    anchors.margins: 18

                    spacing: 14



                    // =====================================================

                    // ===  HEADER BAR (Window Controls + Editorial Title)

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

                                isMaximized: false

                                onCloseRequested: root.close()

                                onMinimizeRequested: root.close()

                                onMaximizeToggled: {}

                            }



                            Text {

                                text: "VOL. 02 // WIRELESS LINK"

                                color: root.cTextDim

                                opacity: 0.72

                                font.family: root.fontMono

                                font.pixelSize: 10

                                font.bold: true

                                font.letterSpacing: 1.8

                            }



                            Item { Layout.fillWidth: true }



                            // Live status badge pill

                            Rectangle {

                                height: 22

                                implicitWidth: statePillTxt.implicitWidth + 16

                                radius: root.r(8)

                                color: root.btPowered

                                       ? (root.connectedCount > 0 ? Qt.alpha(root.cOk, 0.16) : Qt.alpha(root.accent, 0.16))

                                       : Qt.alpha(root.cTextDim, 0.14)

                                border.width: 1

                                border.color: root.btPowered

                                              ? (root.connectedCount > 0 ? Qt.alpha(root.cOk, 0.6) : Qt.alpha(root.accent, 0.55))

                                              : root.inkBorder

                                Text {

                                    id: statePillTxt

                                    anchors.centerIn: parent

                                    text: !root.adapterAvailable

                                          ? "NO ADAPTER"

                                          : (root.scanning

                                             ? "SCANNING"

                                             : (root.btPowered

                                                ? (root.connectedCount > 0 ? "LINKED • " + root.connectedCount : "STANDBY")

                                                : "OFFLINE"))

                                    font.family: root.fontMono

                                    font.pixelSize: 10

                                    font.bold: true

                                    font.letterSpacing: 1.0

                                    color: root.btPowered

                                           ? (root.connectedCount > 0 ? root.cOk : root.accent)

                                           : root.cTextDim

                                }

                            }

                        }



                        // Main Title + Power / Scan / Refresh buttons

                        RowLayout {

                            Layout.fillWidth: true

                            spacing: 8



                            // Chromatic title stack

                            Item {

                                Layout.fillWidth: true

                                implicitHeight: 34



                                Text {

                                    visible: root.chromaFlash > 0.01

                                    x: -2.5 * root.chromaFlash

                                    y: 1

                                    text: "BLUETEETH"

                                    font.family: root.fontUi

                                    font.pixelSize: root.fs(23)

                                    font.bold: true

                                    font.letterSpacing: 1.6

                                    color: Qt.alpha(root.cChromaA, 0.7 * root.chromaFlash)

                                }

                                Text {

                                    visible: root.chromaFlash > 0.01

                                    x: 2.5 * root.chromaFlash

                                    y: -1

                                    text: "BLUETEETH"

                                    font.family: root.fontUi

                                    font.pixelSize: root.fs(23)

                                    font.bold: true

                                    font.letterSpacing: 1.6

                                    color: Qt.alpha(root.cChromaB, 0.7 * root.chromaFlash)

                                }

                                RowLayout {

                                    anchors.verticalCenter: parent.verticalCenter

                                    spacing: 6

                                    Text {

                                        text: "BLUETEETH"

                                        font.family: root.fontUi

                                        font.pixelSize: root.fs(23)

                                        font.bold: true

                                        font.letterSpacing: 1.6

                                        color: root.cText

                                    }

                                    Text {

                                        text: "//"

                                        font.family: root.fontMono

                                        font.pixelSize: root.fs(16)

                                        font.bold: true

                                        color: root.accent

                                    }

                                    Text {

                                        text: root.adapterName

                                        font.family: root.fontMono

                                        font.pixelSize: root.fs(11)

                                        color: root.cTextDim

                                        elide: Text.ElideRight

                                        Layout.maximumWidth: 110

                                    }

                                }

                            }



                            // Manga Power Switch

                            Item {

                                width: 58

                                height: 30

                                Rectangle {

                                    x: 2; y: 2

                                    width: parent.width - 2; height: parent.height - 2

                                    radius: root.r(10)

                                    color: root.btPowered ? root.hardShadowActive : root.hardShadow

                                }

                                Rectangle {

                                    x: pwrMa.pressed ? 1 : 0

                                    y: pwrMa.pressed ? 1 : 0

                                    width: parent.width - 2; height: parent.height - 2

                                    radius: root.r(10)

                                    color: root.btPowered ? root.accent : root.cardColor

                                    border.width: 1.5

                                    border.color: root.btPowered ? root.inkBorderActive : root.inkBorder

                                    opacity: root.busy ? 0.6 : 1.0

                                    Behavior on color { ColorAnimation { duration: root.dur(160) } }



                                    Text {

                                        anchors.verticalCenter: parent.verticalCenter

                                        anchors.left: parent.left

                                        anchors.leftMargin: 7

                                        visible: root.btPowered

                                        text: "ON"

                                        font.family: root.fontMono

                                        font.pixelSize: 9

                                        font.bold: true

                                        color: root.onAccent

                                    }

                                    Text {

                                        anchors.verticalCenter: parent.verticalCenter

                                        anchors.right: parent.right

                                        anchors.rightMargin: 6

                                        visible: !root.btPowered

                                        text: "OFF"

                                        font.family: root.fontMono

                                        font.pixelSize: 9

                                        font.bold: true

                                        color: root.cTextDim

                                    }

                                    Rectangle {

                                        width: 18

                                        height: 18

                                        radius: root.r(6)

                                        y: 5

                                        x: root.btPowered ? parent.width - width - 5 : 5

                                        color: root.btPowered ? root.onAccent : root.cTextDim

                                        Behavior on x { NumberAnimation { duration: root.dur(170); easing.type: Easing.OutBack; easing.overshoot: 1.1 } }

                                    }

                                }

                                MouseArea {

                                    id: pwrMa

                                    anchors.fill: parent

                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: root.togglePower()

                                }

                            }



                            // Manga Scan Button

                            Item {

                                height: 30

                                implicitWidth: scanLbl.implicitWidth + 24

                                Rectangle {

                                    x: 2; y: 2

                                    width: parent.width - 2; height: parent.height - 2

                                    radius: root.r(10)

                                    color: root.scanning ? root.hardShadowActive : root.hardShadow

                                }

                                Rectangle {

                                    x: scanMa.pressed ? 1 : 0

                                    y: scanMa.pressed ? 1 : 0

                                    width: parent.width - 2; height: parent.height - 2

                                    radius: root.r(10)

                                    color: root.scanning ? root.accent : root.cardColor

                                    border.width: 1.5

                                    border.color: root.scanning ? root.inkBorderActive : root.inkBorder

                                    opacity: root.btPowered ? 1.0 : 0.45

                                    Text {

                                        id: scanLbl

                                        anchors.centerIn: parent

                                        text: root.scanning ? "SCAN..." : "SCAN"

                                        font.family: root.fontMono

                                        font.pixelSize: 11

                                        font.bold: true

                                        font.letterSpacing: 0.8

                                        color: root.scanning ? root.onAccent : root.cText

                                    }

                                }

                                MouseArea {

                                    id: scanMa

                                    anchors.fill: parent

                                    enabled: root.btPowered && !root.scanning

                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: root.startScan()

                                }

                            }



                            // Refresh Button

                            Item {

                                width: 30

                                height: 30

                                Rectangle {

                                    x: 2; y: 2

                                    width: 28; height: 28

                                    radius: root.r(10)

                                    color: root.hardShadow

                                }

                                Rectangle {

                                    x: refMa.pressed ? 1 : 0

                                    y: refMa.pressed ? 1 : 0

                                    width: 28; height: 28

                                    radius: root.r(10)

                                    color: root.cardColor

                                    border.width: 1.5

                                    border.color: root.inkBorder

                                    Text {

                                        anchors.centerIn: parent

                                        text: "↻"

                                        font.pixelSize: 14

                                        font.bold: true

                                        color: root.cText

                                    }

                                }

                                MouseArea {

                                    id: refMa

                                    anchors.fill: parent

                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: { root.triggerEditSlash(); root.refreshStatus(); }

                                }

                            }

                        }

                    }



                    // Crisp manga ink divider

                    Rectangle {

                        Layout.fillWidth: true

                        height: 1.5

                        color: root.inkBorder

                    }



                    // =====================================================

                    // ===  CH.01 // AUDIO OUTPUT (Laptop vs Bluetooth)

                    // =====================================================

                    Item {

                        Layout.fillWidth: true

                        implicitHeight: audioCard.implicitHeight + 3



                        Rectangle {

                            x: 3; y: 3

                            width: parent.width - 3

                            height: audioCard.implicitHeight

                            radius: root.r(16)

                            color: root.hardShadow

                        }



                        Rectangle {

                            id: audioCard

                            width: parent.width - 3

                            implicitHeight: audioCol.implicitHeight + 22

                            radius: root.r(16)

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

                                        font.family: root.fontMono

                                        font.pixelSize: 10

                                        font.bold: true

                                        color: root.accent

                                    }

                                    Text {

                                        text: "AUDIO OUTPUT"

                                        font.family: root.fontMono

                                        font.pixelSize: 11

                                        font.bold: true

                                        font.letterSpacing: 1.2

                                        color: root.cText

                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {

                                        visible: root.activeSink !== null

                                        height: 20

                                        implicitWidth: volTag.implicitWidth + 14

                                        radius: root.r(6)

                                        color: root.activeSink && root.activeSink.muted ? Qt.alpha(root.cDanger, 0.18) : Qt.alpha(root.accent, 0.16)

                                        border.width: 1

                                        border.color: root.activeSink && root.activeSink.muted ? Qt.alpha(root.cDanger, 0.6) : Qt.alpha(root.accent, 0.45)

                                        Text {

                                            id: volTag

                                            anchors.centerIn: parent

                                            text: root.activeSink ? (root.activeSink.muted ? "MUTED" : ("VOL " + root.activeSink.volume + "%")) : ""

                                            font.family: root.fontMono

                                            font.pixelSize: 10

                                            font.bold: true

                                            color: root.activeSink && root.activeSink.muted ? root.cDanger : root.accent

                                        }

                                    }

                                }



                                // Output sink cards (Laptop / Bluetooth / External)

                                Flow {

                                    Layout.fillWidth: true

                                    spacing: 8

                                    Repeater {

                                        model: root.sinks

                                        delegate: Item {

                                            id: sinkWrap

                                            required property var modelData

                                            height: 40

                                            width: Math.min(audioCol.width, Math.max(150, sinkRow.implicitWidth + 28))



                                            Rectangle {

                                                x: 2; y: 2

                                                width: parent.width - 2; height: parent.height - 2

                                                radius: root.r(12)

                                                color: sinkWrap.modelData.isDefault ? root.hardShadowActive : root.hardShadow

                                            }



                                            Rectangle {

                                                x: sinkMa.pressed ? 1 : 0

                                                y: sinkMa.pressed ? 1 : 0

                                                width: parent.width - 2; height: parent.height - 2

                                                radius: root.r(12)

                                                color: sinkWrap.modelData.isDefault

                                                       ? Qt.alpha(root.accent, 0.16)

                                                       : (sinkMa.containsMouse ? Qt.alpha(root.cText, 0.06) : Qt.alpha(root.cBg, 0.85))

                                                border.width: sinkWrap.modelData.isDefault ? 1.5 : 1

                                                border.color: sinkWrap.modelData.isDefault ? root.inkBorderActive : root.inkBorder



                                                // Left vertical manga accent strip

                                                Rectangle {

                                                    visible: sinkWrap.modelData.isDefault

                                                    width: 3

                                                    height: parent.height * 0.52

                                                    radius: 1.5

                                                    anchors.left: parent.left

                                                    anchors.leftMargin: 4

                                                    anchors.verticalCenter: parent.verticalCenter

                                                    color: root.accent

                                                }



                                                RowLayout {

                                                    id: sinkRow

                                                    anchors.fill: parent

                                                    anchors.leftMargin: sinkWrap.modelData.isDefault ? 12 : 10

                                                    anchors.rightMargin: 10

                                                    spacing: 7

                                                    Text {

                                                        text: root.sinkGlyph(sinkWrap.modelData)

                                                        font.family: root.fontMono

                                                        font.pixelSize: 13

                                                        color: sinkWrap.modelData.isDefault ? root.accent : root.cTextDim

                                                    }

                                                    Text {

                                                        Layout.fillWidth: true

                                                        text: sinkWrap.modelData.name

                                                        font.family: root.fontUi

                                                        font.pixelSize: root.fs(12)

                                                        font.bold: sinkWrap.modelData.isDefault

                                                        color: sinkWrap.modelData.isDefault ? root.cText : root.cTextDim

                                                        elide: Text.ElideRight

                                                    }

                                                    Text {

                                                        visible: sinkWrap.modelData.isDefault

                                                        text: "ON"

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

                                                hoverEnabled: true

                                                cursorShape: Qt.PointingHandCursor

                                                onClicked: root.switchSink(sinkWrap.modelData)

                                            }

                                        }

                                    }

                                }



                                Text {

                                    visible: root.sinks.length === 0

                                    text: "No audio outputs detected"

                                    font.family: root.fontMono

                                    font.pixelSize: 11

                                    color: root.cTextDim

                                }



                                // Volume bar + Mute button

                                RowLayout {

                                    Layout.fillWidth: true

                                    visible: root.activeSink !== null

                                    spacing: 10



                                    Rectangle {

                                        width: 32

                                        height: 28

                                        radius: root.r(8)

                                        color: root.activeSink && root.activeSink.muted ? Qt.alpha(root.cDanger, 0.18) : Qt.alpha(root.cBg, 0.85)

                                        border.width: 1

                                        border.color: root.activeSink && root.activeSink.muted ? root.cDanger : root.inkBorder

                                        Text {

                                            anchors.centerIn: parent

                                            text: root.activeSink && root.activeSink.muted ? "\uf6a9" : "\uf028"

                                            font.family: root.fontMono

                                            font.pixelSize: 12

                                            color: root.activeSink && root.activeSink.muted ? root.cDanger : root.cText

                                        }

                                        MouseArea {

                                            anchors.fill: parent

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

                                        value: root.activeSink ? Math.min(100, root.activeSink.volume) : 50

                                        onMoved: root.setVolume(value)

                                        background: Rectangle {

                                            x: volSlider.leftPadding

                                            y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2

                                            width: volSlider.availableWidth

                                            height: 6

                                            radius: 3

                                            color: Qt.alpha(root.cText, 0.12)

                                            Rectangle {

                                                width: volSlider.visualPosition * parent.width

                                                height: parent.height

                                                radius: 3

                                                color: root.activeSink && root.activeSink.muted ? root.cDanger : root.accent

                                            }

                                        }

                                        handle: Rectangle {

                                            x: volSlider.leftPadding + volSlider.visualPosition * (volSlider.availableWidth - width)

                                            y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2

                                            width: 14

                                            height: 14

                                            radius: root.r(5)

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

                    // ===  CH.02 // BLUETOOTH DEVICES

                    // =====================================================

                    RowLayout {

                        Layout.fillWidth: true

                        spacing: 6

                        Text {

                            text: "CH.02 //"

                            font.family: root.fontMono

                            font.pixelSize: 10

                            font.bold: true

                            color: root.accent

                        }

                        Text {

                            text: "DEVICES"

                            font.family: root.fontMono

                            font.pixelSize: 11

                            font.bold: true

                            font.letterSpacing: 1.2

                            color: root.cText

                        }

                        Item { Layout.fillWidth: true }

                        Text {

                            text: "COUNT: " + (root.devices.length < 10 ? "0" : "") + root.devices.length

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



                        delegate: Item {

                            id: devWrap

                            required property var modelData

                            required property int index

                            width: devList.width

                            height: Math.round(64 * root.densK)

                            readonly property bool isBusy: root.busyMac === modelData.mac



                            // Manga hard paper shadow

                            Rectangle {

                                x: 3; y: 3

                                width: parent.width - 3

                                height: parent.height - 3

                                radius: root.r(14)

                                color: devWrap.modelData.connected ? root.hardShadowActive : root.hardShadow

                            }



                            Rectangle {

                                width: parent.width - 3

                                height: parent.height - 3

                                radius: root.r(14)

                                color: devWrap.modelData.connected

                                       ? Qt.alpha(root.accent, 0.13)

                                       : (rowMa.containsMouse ? Qt.alpha(root.cText, 0.06) : root.cardColor)

                                border.width: devWrap.modelData.connected ? 1.5 : 1

                                border.color: devWrap.modelData.connected ? root.inkBorderActive : root.inkBorder

                                clip: true



                                // Left vertical manga marker

                                Rectangle {

                                    width: 3.5

                                    radius: 2

                                    height: devWrap.modelData.connected ? parent.height * 0.54 : 0

                                    anchors.left: parent.left

                                    anchors.leftMargin: 4

                                    anchors.verticalCenter: parent.verticalCenter

                                    color: root.accent

                                    Behavior on height { NumberAnimation { duration: root.dur(240); easing.type: Easing.OutBack; easing.overshoot: 1.1 } }

                                }



                                MouseArea {

                                    id: rowMa

                                    anchors.fill: parent

                                    hoverEnabled: true

                                    acceptedButtons: Qt.NoButton

                                }



                                RowLayout {

                                    anchors.fill: parent

                                    anchors.leftMargin: 13

                                    anchors.rightMargin: 10

                                    spacing: 10



                                    // Slight tilted manga icon badge

                                    Rectangle {

                                        Layout.preferredWidth: 36

                                        Layout.preferredHeight: 36

                                        radius: root.r(9)

                                        color: devWrap.modelData.connected ? Qt.alpha(root.accent, 0.20) : Qt.alpha(root.cText, 0.07)

                                        border.width: 1

                                        border.color: devWrap.modelData.connected ? Qt.alpha(root.accent, 0.55) : root.inkBorder

                                        rotation: devWrap.modelData.connected ? -4 : 0

                                        Behavior on rotation { NumberAnimation { duration: root.dur(240); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                                        Text {

                                            anchors.centerIn: parent

                                            text: root.deviceGlyph(devWrap.modelData)

                                            font.family: root.fontMono

                                            font.pixelSize: 15

                                            color: devWrap.modelData.connected ? root.accent : root.cTextDim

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

                                                font.family: root.fontUi

                                                font.pixelSize: root.fs(13)

                                                font.bold: true

                                                color: root.cText

                                                elide: Text.ElideRight

                                                Layout.fillWidth: true

                                            }

                                            Rectangle {

                                                visible: devWrap.modelData.battery >= 0

                                                height: 18

                                                implicitWidth: batTxt.implicitWidth + 10

                                                radius: root.r(5)

                                                color: Qt.alpha(root.cOk, 0.16)

                                                border.width: 1

                                                border.color: Qt.alpha(root.cOk, 0.45)

                                                Text {

                                                    id: batTxt

                                                    anchors.centerIn: parent

                                                    text: devWrap.modelData.battery + "%"

                                                    font.family: root.fontMono

                                                    font.pixelSize: 9

                                                    font.bold: true

                                                    color: root.cOk

                                                }

                                            }

                                        }

                                        Text {

                                            text: (devWrap.modelData.connected ? "LINKED" : (devWrap.modelData.paired ? "PAIRED" : "NEARBY")) + " // " + devWrap.modelData.mac

                                            font.family: root.fontMono

                                            font.pixelSize: 10

                                            color: devWrap.modelData.connected ? root.cOk : root.cTextDim

                                            elide: Text.ElideRight

                                            Layout.fillWidth: true

                                        }

                                    }



                                    // Tactile LINK / UNLINK button

                                    Item {

                                        height: 30

                                        implicitWidth: actTxt.implicitWidth + 22

                                        Rectangle {

                                            x: 2; y: 2

                                            width: parent.width - 2; height: parent.height - 2

                                            radius: root.r(9)

                                            color: devWrap.modelData.connected ? Qt.alpha(root.cDanger, 0.25) : root.hardShadowActive

                                        }

                                        Rectangle {

                                            x: actMa.pressed ? 1 : 0

                                            y: actMa.pressed ? 1 : 0

                                            width: parent.width - 2; height: parent.height - 2

                                            radius: root.r(9)

                                            color: devWrap.modelData.connected ? Qt.alpha(root.cDanger, 0.16) : root.accent

                                            border.width: 1.5

                                            border.color: devWrap.modelData.connected ? Qt.alpha(root.cDanger, 0.65) : root.inkBorderActive

                                            opacity: devWrap.isBusy ? 0.6 : 1.0

                                            Text {

                                                id: actTxt

                                                anchors.centerIn: parent

                                                text: devWrap.isBusy

                                                      ? "..."

                                                      : (devWrap.modelData.connected ? "UNLINK" : "LINK")

                                                font.family: root.fontMono

                                                font.pixelSize: 11

                                                font.bold: true

                                                font.letterSpacing: 0.6

                                                color: devWrap.modelData.connected ? root.cDanger : root.onAccent

                                            }

                                        }

                                        MouseArea {

                                            id: actMa

                                            anchors.fill: parent

                                            enabled: root.btPowered && root.busyMac === ""

                                            cursorShape: Qt.PointingHandCursor

                                            onClicked: root.toggleDevice(devWrap.modelData)

                                        }

                                    }



                                    // Forget paired device button

                                    Rectangle {

                                        visible: devWrap.modelData.paired

                                        width: 28

                                        height: 28

                                        radius: root.r(8)

                                        color: Qt.alpha(root.cBg, 0.85)

                                        border.width: 1

                                        border.color: root.inkBorder

                                        Text {

                                            anchors.centerIn: parent

                                            text: "×"

                                            font.pixelSize: 14

                                            color: root.cTextDim

                                        }

                                        MouseArea {

                                            anchors.fill: parent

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

                            visible: root.devices.length === 0

                            text: root.btPowered

                                  ? "NO SIGNAL // PRESS SCAN"

                                  : "ADAPTER OFF // FLIP SWITCH TO LINK"

                            font.family: root.fontMono

                            font.pixelSize: 11

                            font.bold: true

                            color: root.cTextDim

                        }

                    }



                    // =====================================================

                    // ===  EDITORIAL FOOTER

                    // =====================================================

                    RowLayout {

                        Layout.fillWidth: true

                        spacing: 8

                        Text {

                            Layout.fillWidth: true

                            text: root.errorText !== ""

                                  ? ("ERR // " + root.errorText)

                                  : (root.statusText !== "" ? root.statusText : "SUPER+B TOGGLE  •  ESC CLOSE")

                            font.family: root.fontMono

                            font.pixelSize: 10

                            font.bold: root.errorText !== ""

                            color: root.errorText !== "" ? root.cDanger : root.cTextDim

                            elide: Text.ElideRight

                        }

                        Text {

                            text: "DEVX // BT"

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

