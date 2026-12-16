import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland
import "../../theme"

WlSessionLockSurface {
    id: root

    required property var auth
    property string layout: "EN"
    property bool capsLockOn: false
    property bool hasBattery: bat && bat.isLaptopBattery
    property int batteryPercent: bat ? Math.round(bat.percentage * 100) : 100

    signal powerActionRequested(string action)

    // =====================================================================
    // ===  СТИЛЬ-ДВИЖОК (синхронизируется с ~/.config/quickshell/devx-ui.json)
    // =====================================================================
    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"

    property string stylePreset: "oneui"
    property string colorMode: "dark"          // dark | light | auto
    property int autoDarkFrom: 19
    property int autoDarkTo: 7
    property string accentMode: "preset"       // preset | system | custom
    property color customAccent: "#3e91ff"
    property bool dynamicColor: false
    property real radiusOverride: -1
    property real opacityOverride: -1
    property real fontScale: 1.0
    property string density: "normal"
    property string iconStyle: "preset"
    property string selStyle: "preset"
    property string fontOverride: ""
    property bool solidSurfaces: false

    property string animProfile: "auto"
    property real animSpeed: 1.0
    property real overshootMul: 1.0
    property bool reduceMotion: false
    property bool animHover: true
    property bool perfMode: false

    readonly property var stylePresets: [
        { id: "system",   name: "DevX System",  accent: "",        r: 1.0,  op: 0.92, card: 1.0,  font: "sans-serif",
          icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, dyn: false, dark: null, light: null },
        { id: "oneui",    name: "One UI 8",     accent: "#3e91ff", r: 1.0,  op: 0.96, card: 1.3,  font: "SamsungOne",
          icon: "circle",   sel: "tint",      anim: "oneui",   border: 0, dyn: false,
          dark:  { bg: "#0a0a0c", surface: "#1c1c1f", text: "#f5f5f7", dim: "#9b9ba1" },
          light: { bg: "#f2f2f4", surface: "#ffffff", text: "#111113", dim: "#6c6c72" } },
        { id: "material", name: "Material You", accent: "#6750a4", r: 1.2,  op: 0.97, card: 1.25, font: "Google Sans",
          icon: "plain",    sel: "fill",      anim: "m3",      border: 0, dyn: true,
          dark:  { bg: "#141218", surface: "#211f26", text: "#e6e0e9", dim: "#cac4d0" },
          light: { bg: "#fef7ff", surface: "#f3edf7", text: "#1d1b20", dim: "#49454f" } },
        { id: "coloros",  name: "ColorOS 17",   accent: "#1cb36b", r: 1.1,  op: 0.95, card: 1.25, font: "OPPO Sans",
          icon: "squircle", sel: "tint",      anim: "coloros", border: 0, dyn: false,
          dark:  { bg: "#0d0f10", surface: "#1d2022", text: "#f2f4f5", dim: "#949a9e" },
          light: { bg: "#f3f5f6", surface: "#ffffff", text: "#121416", dim: "#6b7176" } },
        { id: "hyperos",  name: "HyperOS 3",    accent: "#3482ff", r: 1.05, op: 0.95, card: 1.25, font: "MiSans",
          icon: "squircle", sel: "fill",      anim: "hyperos", border: 0, dyn: false,
          dark:  { bg: "#000000", surface: "#1a1a1a", text: "#ffffff", dim: "#8c8c8c" },
          light: { bg: "#f7f7f7", surface: "#ffffff", text: "#000000", dim: "#7a7a7a" } },
        { id: "ios",      name: "iOS 26",       accent: "#0a84ff", r: 1.1,  op: 0.78, card: 0.85, font: "SF Pro Display",
          icon: "squircle", sel: "fill",      anim: "ios",     border: 1, dyn: false,
          dark:  { bg: "#0b0b0f", surface: "#2c2c2e", text: "#ffffff", dim: "#98989f" },
          light: { bg: "#f2f2f7", surface: "#ffffff", text: "#000000", dim: "#6e6e73" } },
        { id: "nothing",  name: "Nothing OS 3", accent: "#d71921", r: 0.7,  op: 1.0,  card: 1.4,  font: "Space Grotesk",
          icon: "plain",    sel: "outline",   anim: "minimal", border: 1, dyn: false,
          dark:  { bg: "#000000", surface: "#141414", text: "#ffffff", dim: "#8a8a8a" },
          light: { bg: "#f4f4f4", surface: "#ffffff", text: "#000000", dim: "#666666" } },
        { id: "fluent",   name: "Windows 11",   accent: "#4cc2ff", r: 0.32, op: 0.93, card: 1.1,  font: "Segoe UI Variable Text",
          icon: "plain",    sel: "indicator", anim: "fluent",  border: 1, dyn: false,
          dark:  { bg: "#202020", surface: "#2d2d2d", text: "#ffffff", dim: "#c5c5c5" },
          light: { bg: "#f3f3f3", surface: "#fbfbfb", text: "#1b1b1b", dim: "#5d5d5d" } },
        { id: "macos",    name: "macOS Tahoe",  accent: "#0a84ff", r: 0.55, op: 0.85, card: 0.95, font: "SF Pro Text",
          icon: "squircle", sel: "fill",      anim: "macos",   border: 1, dyn: false,
          dark:  { bg: "#1e1e20", surface: "#2c2c2f", text: "#f5f5f7", dim: "#a1a1a6" },
          light: { bg: "#ececee", surface: "#ffffff", text: "#1d1d1f", dim: "#6e6e73" } },
        { id: "gnome",    name: "GNOME 49",     accent: "#3584e4", r: 0.55, op: 1.0,  card: 1.15, font: "Adwaita Sans",
          icon: "plain",    sel: "tint",      anim: "gnome",   border: 0, dyn: false,
          dark:  { bg: "#222226", surface: "#2e2e32", text: "#ffffff", dim: "#b4b4b8" },
          light: { bg: "#fafafb", surface: "#ebebed", text: "#1e1e22", dim: "#5e5c64" } },
        { id: "kde",      name: "KDE Plasma 6", accent: "#3daee9", r: 0.25, op: 0.96, card: 1.1,  font: "Noto Sans",
          icon: "plain",    sel: "fill",      anim: "kde",     border: 1, dyn: false,
          dark:  { bg: "#1b1e20", surface: "#292c30", text: "#fcfcfc", dim: "#a1a9b1" },
          light: { bg: "#eff0f1", surface: "#fcfcfc", text: "#232629", dim: "#707d8a" } },
        { id: "lite",     name: "Lite",         accent: "#22c55e", r: 0.35, op: 1.0,  card: 1.2,  font: "sans-serif",
          icon: "square",   sel: "tint",      anim: "off",     border: 1, dyn: false,
          dark:  { bg: "#121212", surface: "#1e1e1e", text: "#eeeeee", dim: "#9e9e9e" },
          light: { bg: "#f5f5f5", surface: "#ffffff", text: "#111111", dim: "#666666" } }
    ]

    readonly property var animProfiles: [
        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15 },
        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7  },
        { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9  },
        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0  },
        { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3  },
        { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0  },
        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6  },
        { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0  },
        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0  },
        { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4  },
        { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0  },
        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0  }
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
    function fs(n) { return Math.max(9, Math.round(n * fontScale)); }
    function dur(ms) { return Math.round(ms * durMul); }
    function glass(c, alpha) { return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card))); }

    readonly property var sty: findById(stylePresets, stylePreset, 1)
    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)
    readonly property int nowHour: now.getHours()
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
        if (sty.id === "system" || !sty.dark) return { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary };
        return isDark ? sty.dark : sty.light;
    }

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"
    readonly property color cWarning: "#f59e0b"
    readonly property color cSuccess: "#22c55e"

    // Инвертируемые цвета для Drop Negative Flash (№6: accent <-> cText)
    readonly property color stripFillColor: root.flash || root.auth.fail
                                            ? root.cDanger
                                            : (root.dropNegative ? root.cText : root.accent)
    readonly property color stripTextColor: root.flash || root.auth.fail
                                            ? "#ffffff"
                                            : (root.dropNegative ? root.accent : root.onAccent)
    readonly property color clockOutlineColor: root.flash || root.auth.fail
                                               ? root.cDanger
                                               : (root.dropNegative ? root.accent : root.cText)

    readonly property string fontUi: fontOverride !== "" ? fontOverride : sty.font
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property bool solid: solidSurfaces || perfMode
    readonly property real panelAlpha: solid ? 1.0 : (opacityOverride >= 0 ? opacityOverride : sty.op)
    readonly property real densK: density === "compact" ? 0.90 : (density === "comfy" ? 1.12 : 1.0)

    readonly property real durMul: mot.mul * animSpeed * (perfMode ? 0.6 : 1.0)
    readonly property int easeStd: mot.std
    readonly property int easeEmph: perfMode ? mot.std : mot.emph
    readonly property real overshoot: mot.ov * overshootMul
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0

    color: cBg

    // =====================================================================
    // ===  СИСТЕМНОЕ СОСТОЯНИЕ И ПРОЦЕССЫ  ================================
    // =====================================================================
    readonly property var bat: UPower.displayDevice
    property date now: new Date()
    property string hostName: "linux"
    property string kernelVer: ""
    property string uptimeStr: "0M"

    property bool mediaActive: false
    property bool mediaPlaying: false
    property string mediaArtist: ""
    property string mediaTitle: ""
    property string lyricPrev: ""
    property string lyricCurr: ""
    property string lyricNext: ""

    function applyCfg(d) {
        if (!d) return;
        const keys = [
            "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
            "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle",
            "fontOverride", "solidSurfaces", "animProfile", "animSpeed", "overshootMul", "reduceMotion",
            "animHover", "perfMode"
        ];
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i];
            if (d[k] !== undefined && d[k] !== null) root[k] = d[k];
        }
    }

    Process {
        id: cfgLoadProc
        running: true
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null || echo '{}'", "sh", root.uiCfgPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.applyCfg(JSON.parse(this.text || "{}")); } catch (e) {}
            }
        }
    }

    Timer {
        running: !root.auth.leaving
        repeat: true
        interval: 50
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    Process {
        id: hostProc
        command: ["uname", "-n"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let h = text.trim();
                if (h !== "") root.hostName = h;
            }
        }
    }

    Process {
        id: sysInfoProc
        command: ["sh", "-c", "uname -r; awk '{m=int($1/60); h=int(m/60); m=m%60; if(h>0) printf \"%dh %02dm\",h,m; else printf \"%dm\",m}' /proc/uptime"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length > 0 && lines[0].trim() !== "") root.kernelVer = lines[0].trim();
                if (lines.length > 1 && lines[1].trim() !== "") root.uptimeStr = lines[1].trim();
            }
        }
    }

    Process {
        id: lyricsProc
        command: ["python3", Qt.resolvedUrl("lyrics_sync.py").toString().replace("file://", "")]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (!raw) return;
                try {
                    let obj = JSON.parse(raw);
                    root.mediaActive = !!obj.active;
                    root.mediaPlaying = !!obj.playing;
                    root.mediaArtist = obj.artist || "";
                    root.mediaTitle = obj.title || "";
                    root.lyricPrev = obj.prev || "";
                    root.lyricCurr = obj.curr || "";
                    root.lyricNext = obj.next || "";
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 420
        running: !root.auth.leaving
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!lyricsProc.running) lyricsProc.running = true
    }

    // =====================================================================
    // ===  CAVA + 3D TILT + CAMERA PUMP + DROP NEGATIVE FLASH  ============
    // =====================================================================
    readonly property int cavaCount: 48
    property var cavaBars: new Array(48).fill(0)
    property real bassEnergy: 0
    property bool cavaHasAudio: false
    property real idlePhase: 0
    property real tunnelPhase: 0

    // Физика Phonk Beat (№4, №5, №6)
    property real tiltX: 0
    property real tiltY: 0
    property real beatPump: 0
    property bool rgbSplitActive: false
    property bool dropNegative: false
    property double lastDropMs: 0
    property real glitchSplitX: 0

    function triggerBeatPhysics(strength, dirSign) {
        if (root.reduceMotion || root.perfMode || root.durMul === 0) return;
        let sgn = dirSign !== 0 ? dirSign : (Math.random() > 0.5 ? 1 : -1);
        beatPump = Math.min(1.0, Math.max(beatPump, strength));
        tiltX = sgn * (2.6 + 3.4 * strength);
        tiltY = -sgn * (3.2 + 4.2 * strength);
        pumpDecayAnim.restart();
        tiltDecayAnim.restart();
    }

    NumberAnimation {
        id: pumpDecayAnim
        target: root
        property: "beatPump"
        to: 0.0
        duration: Math.max(120, root.dur(340))
        easing.type: Easing.OutExpo
    }

    ParallelAnimation {
        id: tiltDecayAnim
        NumberAnimation {
            target: root
            property: "tiltX"
            to: 0.0
            duration: Math.max(140, root.dur(460))
            easing.type: Easing.OutExpo
        }
        NumberAnimation {
            target: root
            property: "tiltY"
            to: 0.0
            duration: Math.max(140, root.dur(460))
            easing.type: Easing.OutExpo
        }
    }

    // 60 мс RGB Split хроматическая аберрация на часах (№5)
    SequentialAnimation {
        id: rgbSplitAnim
        running: false
        PropertyAction { target: root; property: "rgbSplitActive"; value: true }
        PauseAnimation { duration: 60 }
        PropertyAction { target: root; property: "rgbSplitActive"; value: false }
    }

    // 65 мс инверсия плашки и контура часов на сильном бите (№6)
    SequentialAnimation {
        id: dropNegativeAnim
        running: false
        PropertyAction { target: root; property: "dropNegative"; value: true }
        PauseAnimation { duration: 65 }
        PropertyAction { target: root; property: "dropNegative"; value: false }
    }

    // Непрерывный поток перспективного туннеля на фоне (№2)
    Timer {
        running: !root.auth.leaving && !root.reduceMotion && !root.perfMode
        repeat: true
        interval: 25
        onTriggered: {
            let speed = 0.008 + 0.028 * root.bassEnergy + 0.025 * root.beatPump + (root.auth.leaving ? 0.14 : 0);
            root.tunnelPhase = (root.tunnelPhase + speed) % 1.0;
            root.idlePhase = (root.idlePhase + 0.045) % (Math.PI * 2);
            tunnelCanvas.requestPaint();
        }
    }

    Process {
        id: cavaProc
        running: !root.auth.leaving
        command: [
            "sh", "-c",
            "command -v cava >/dev/null 2>&1 || exit 0; " +
            "CFG=/tmp/devx-lock-cava-$$.conf; " +
            "trap 'rm -f \"$CFG\"' EXIT INT TERM; " +
            "printf '[general]\\nframerate = 60\\nbars = 48\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\nbar_delimiter = 59\\n' > \"$CFG\"; " +
            "exec cava -p \"$CFG\""
        ]
        stdout: SplitParser {
            onRead: (line) => {
                if (!line) return;
                let parts = line.trim().split(";");
                let next = root.cavaBars.slice();
                let maxVal = 0;
                let bassSum = 0;
                let n = Math.min(root.cavaCount, parts.length);
                for (let i = 0; i < n; i++) {
                    if (parts[i] === "") continue;
                    let target = Math.max(0, Math.min(100, parseInt(parts[i], 10) || 0)) / 100.0;
                    next[i] = next[i] * 0.42 + target * 0.58;
                    if (next[i] > maxVal) maxVal = next[i];
                    if (i < 6) bassSum += next[i];
                }
                root.cavaBars = next;
                root.cavaHasAudio = maxVal > 0.015;
                let newBass = bassSum / 6.0;

                // Детектор сильного бита (bassEnergy > 0.72, кулдаун 350 мс)
                if (newBass > 0.72 && root.bassEnergy <= 0.72 && !root.reduceMotion && !root.perfMode && !root.auth.leaving) {
                    let nowMs = Date.now();
                    if ((nowMs - root.lastDropMs) > 350) {
                        root.lastDropMs = nowMs;
                        dropNegativeAnim.restart();
                        rgbSplitAnim.restart();
                        root.triggerBeatPhysics(1.0, 0);
                    }
                } else if (newBass - root.bassEnergy > 0.15) {
                    root.triggerBeatPhysics(newBass * 0.85, 0);
                    if (newBass > 0.56) rgbSplitAnim.restart();
                }

                root.bassEnergy = newBass;
                subBassWaveCanvas.requestPaint();
                perimeterEqCanvas.requestPaint();
            }
        }
    }

    // =====================================================================
    // ===  АНИМАЦИИ ВВОДА, ГЛИТЧ-ОШИБКИ И «ПРОВАЛА В ТУННЕЛЬ»  ============
    // =====================================================================
    property real reveal: 0
    property real uiAlpha: 0
    property bool flash: false
    property real keyPulse: 0

    function triggerKeyPulse() {
        if (root.reduceMotion || root.durMul === 0) return;
        keyPulse = 1.0;
        pulseDecay.restart();
        // Лёгкий толчок 3D-наклону всего постера при каждом символе (№13)
        let dir = (root.auth.buffer.length % 2 === 0) ? 1 : -1;
        triggerBeatPhysics(0.45, dir);
    }

    NumberAnimation {
        id: pulseDecay
        target: root
        property: "keyPulse"
        from: 1.0
        to: 0.0
        duration: Math.max(1, root.dur(280))
        easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: bootSequence
        running: false
        PropertyAction { target: root; property: "reveal"; value: root.durMul === 0 ? 1 : 0 }
        PropertyAction { target: root; property: "uiAlpha"; value: root.durMul === 0 ? 1 : 0 }
        PauseAnimation { duration: root.durMul === 0 ? 0 : 40 }
        NumberAnimation {
            target: root
            property: "reveal"
            to: 1
            duration: Math.max(1, root.dur(500))
            easing.type: Easing.OutExpo
        }
        NumberAnimation {
            target: root
            property: "uiAlpha"
            to: 1
            duration: Math.max(1, root.dur(240))
            easing.type: root.easeStd
        }
    }

    // №14. Глитч-сбой при неверном пароле (auth.fail)
    ParallelAnimation {
        id: deniedGlitchAnim
        PropertyAction { target: root; property: "rgbSplitActive"; value: true }
        SequentialAnimation {
            PropertyAction { target: root; property: "flash"; value: true }
            NumberAnimation { target: root; property: "glitchSplitX"; to: 28; duration: 42; easing.type: Easing.OutQuad }
            PropertyAction { target: root; property: "flash"; value: false }
            NumberAnimation { target: root; property: "glitchSplitX"; to: -24; duration: 48; easing.type: Easing.InOutQuad }
            PropertyAction { target: root; property: "flash"; value: true }
            NumberAnimation { target: root; property: "glitchSplitX"; to: 16; duration: 42; easing.type: Easing.InOutQuad }
            PropertyAction { target: root; property: "flash"; value: false }
            NumberAnimation { target: root; property: "glitchSplitX"; to: -9; duration: 40; easing.type: Easing.InOutQuad }
            NumberAnimation { target: root; property: "glitchSplitX"; to: 0; duration: 90; easing.type: Easing.OutExpo }
            PropertyAction { target: root; property: "rgbSplitActive"; value: false }
        }
    }

    Connections {
        target: root.auth
        function onFailChanged() {
            if (root.auth.fail) {
                deniedGlitchAnim.restart();
                triggerBeatPhysics(0.95, 1);
                stage.forceActiveFocus();
            }
        }
    }

    Component.onCompleted: {
        bootSequence.restart();
        stage.forceActiveFocus();
    }

    onVisibleChanged: {
        if (visible) {
            root.glitchSplitX = 0;
            root.rgbSplitActive = false;
            root.dropNegative = false;
            cfgLoadProc.running = false;
            cfgLoadProc.running = true;
            bootSequence.restart();
            stage.forceActiveFocus();
        }
    }

    // =====================================================================
    // ===  МЕНЮ ПИТАНИЯ (клавиатура ↑ ←→ Enter ↓ + мышь)  =================
    // =====================================================================
    readonly property var powerActions: [
        { t: "SLEEP",     act: "suspend",  icon: "\uf186", color: "#8b5cf6" },
        { t: "RESTART",   act: "reboot",   icon: "\uf01e", color: "#10b981" },
        { t: "SHUT DOWN", act: "poweroff", icon: "\uf011", color: "#ef4444" }
    ]
    property int pm: -1

    function handleKey(e) {
        if (pm >= 0) {
            if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) {
                let d = e.key === Qt.Key_Right ? 1 : -1;
                pm = Math.max(0, Math.min(powerActions.length - 1, pm + d));
                triggerKeyPulse();
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                let p = powerActions[pm];
                pm = -1;
                root.powerActionRequested(p.act);
            } else if (e.key === Qt.Key_Down || e.key === Qt.Key_Escape) {
                pm = -1;
                triggerKeyPulse();
            } else if (e.key !== Qt.Key_Up) {
                pm = -1;
                return false;
            }
            return true;
        }
        if (e.key === Qt.Key_Up) {
            pm = 0;
            triggerKeyPulse();
            return true;
        }
        return false;
    }

    // =====================================================================
    // ===  ОСНОВНОЙ ХОЛСТ 1920×1080  ======================================
    // =====================================================================
    FocusScope {
        id: stage
        focus: true
        readonly property real s: Math.min(root.width / 1920, root.height / 1080)
        width: s > 0 ? root.width / s : 1920
        height: s > 0 ? root.height / s : 1080
        scale: s > 0 ? s : 1
        transformOrigin: Item.TopLeft

        Keys.onPressed: (e) => {
            if (root.auth.leaving || root.auth.busy) {
                e.accepted = true;
                return;
            }
            if (root.handleKey(e)) {
                e.accepted = true;
            } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                root.triggerKeyPulse();
                root.auth.submit();
                e.accepted = true;
            } else if (e.key === Qt.Key_Escape) {
                root.auth.buffer = "";
                root.auth.fail = false;
                root.auth.errorMsg = "";
                root.triggerKeyPulse();
                e.accepted = true;
            } else if (e.key === Qt.Key_Backspace) {
                if (e.modifiers & Qt.ControlModifier) {
                    root.auth.buffer = "";
                } else if (root.auth.buffer.length > 0) {
                    root.auth.buffer = root.auth.buffer.slice(0, -1);
                }
                root.auth.fail = false;
                root.auth.errorMsg = "";
                root.triggerKeyPulse();
                e.accepted = true;
            } else if (e.text && e.text.length > 0 &&
                       !(e.modifiers & Qt.ControlModifier) &&
                       !(e.modifiers & Qt.AltModifier) &&
                       !(e.modifiers & Qt.MetaModifier)) {
                let code = e.text.charCodeAt(0);
                if (code >= 32 && code !== 127) {
                    root.auth.buffer += e.text;
                    root.auth.fail = false;
                    root.auth.errorMsg = "";
                    root.triggerKeyPulse();
                    e.accepted = true;
                }
            }
        }

        // Обои + тонировка в стиль devx-ui.json
        Image {
            id: wallBgImage
            anchors.fill: parent
            source: "file://" + Quickshell.env("HOME") + "/.cache/devx-current-wall.img"
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            visible: !root.solid && status === Image.Ready
            opacity: root.isDark ? 0.36 : 0.28
            scale: 1.0 + 0.04 * root.beatPump + (root.auth.leaving ? 0.25 : 0)
            Behavior on scale { NumberAnimation { duration: Math.max(1, root.dur(380)); easing.type: Easing.OutExpo } }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(root.cBg, root.solid ? 1.0 : (root.isDark ? 0.72 : 0.78))
        }

        MouseArea {
            anchors.fill: parent
            onClicked: stage.forceActiveFocus()
        }

        // =================================================================
        // ===  СЛОЙ 1: БЕСКОНЕЧНЫЙ ПУЛЬСИРУЮЩИЙ ТУННЕЛЬ (№2) + СЕТКА (№3) ==
        // =================================================================
        Item {
            id: backdropLayer
            anchors.fill: parent
            // При входе (auth.leaving) туннель ускоряется навстречу камере (№14)
            scale: root.auth.leaving ? 1.45 : 1.0
            opacity: root.auth.leaving ? 0.0 : root.uiAlpha
            transformOrigin: Item.Center
            Behavior on scale { NumberAnimation { duration: Math.max(1, root.dur(420)); easing.type: Easing.InExpo } }
            Behavior on opacity { NumberAnimation { duration: Math.max(1, root.dur(360)); easing.type: Easing.InQuad } }

            // №2. Бесконечный пульсирующий перспективный туннель (Pulsing Perspective Tunnel)
            Canvas {
                id: tunnelCanvas
                anchors.fill: parent
                visible: !root.perfMode
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var cx = width / 2;
                    var cy = height / 2;
                    var rings = 10;
                    var baseCol = root.flash ? root.cDanger : root.accent;

                    for (var i = 0; i < rings; i++) {
                        // Непрерывный зум от центра к краям экрана
                        var u = (i + root.tunnelPhase) / rings;
                        var scaleFactor = Math.pow(u, 1.85);
                        var rw = width * 1.18 * scaleFactor;
                        var rh = height * 1.18 * scaleFactor;
                        if (rw < 12 || rh < 12) continue;

                        // Плавное появление в центре и затухание у краёв экрана
                        var fadeIn = Math.min(1.0, u * 4.5);
                        var fadeOut = 1.0 - Math.pow(u, 2.6);
                        var alpha = fadeIn * fadeOut * (0.14 + 0.28 * root.bassEnergy + 0.12 * root.beatPump);

                        ctx.strokeStyle = Qt.rgba(baseCol.r, baseCol.g, baseCol.b, Math.max(0, Math.min(0.65, alpha)));
                        ctx.lineWidth = 1.0 + 2.4 * scaleFactor * (0.6 + root.bassEnergy);
                        ctx.strokeRect(cx - rw / 2, cy - rh / 2, rw, rh);
                    }
                }
            }

            // №3. Инженерная разметка монтажного постера (Editorial Safe-Zone Grid)
            Canvas {
                id: safeZoneGridCanvas
                anchors.fill: parent
                opacity: root.isDark ? 0.11 : 0.14
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var col = root.cText;
                    ctx.strokeStyle = col;
                    ctx.fillStyle = col;
                    ctx.lineWidth = 1.0;

                    var m = 36;
                    var cx = width / 2;
                    var cy = height / 2;

                    // Рамка отступов по периметру
                    ctx.strokeRect(m, m, width - m * 2, height - m * 2);

                    // Центральное перекрестие позади часов
                    ctx.beginPath();
                    ctx.moveTo(cx, m);
                    ctx.lineTo(cx, height - m);
                    ctx.moveTo(m, cy);
                    ctx.lineTo(width - m, cy);
                    ctx.stroke();

                    // Деления линейки по бокам (шаг 20 px, крупные каждые 100 px)
                    for (var y = m + 20; y < height - m; y += 20) {
                        var isMajor = ((y - m) % 100 === 0);
                        var tickLen = isMajor ? 14 : 6;
                        ctx.beginPath();
                        ctx.moveTo(m, y);
                        ctx.lineTo(m + tickLen, y);
                        ctx.moveTo(width - m, y);
                        ctx.lineTo(width - m - tickLen, y);
                        ctx.stroke();
                    }

                    // Угловые визирные уголки (crop marks)
                    var cm = 24;
                    var ins = 64;
                    ctx.lineWidth = 1.5;
                    ctx.beginPath();
                    // Top-Left
                    ctx.moveTo(ins, ins + cm); ctx.lineTo(ins, ins); ctx.lineTo(ins + cm, ins);
                    // Top-Right
                    ctx.moveTo(width - ins - cm, ins); ctx.lineTo(width - ins, ins); ctx.lineTo(width - ins, ins + cm);
                    // Bottom-Left
                    ctx.moveTo(ins, height - ins - cm); ctx.lineTo(ins, height - ins); ctx.lineTo(ins + cm, height - ins);
                    // Bottom-Right
                    ctx.moveTo(width - ins - cm, height - ins); ctx.lineTo(width - ins, height - ins); ctx.lineTo(width - ins, height - ins - cm);
                    ctx.stroke();
                }
            }

            // №11. Симметричная звуковая волна позади контурных цифр (Sub-Bass Wave Backdrop)
            Canvas {
                id: subBassWaveCanvas
                width: 1120
                height: 560
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -20
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var n = root.cavaCount;
                    var cy = height / 2;
                    var stepX = width / (n - 1);
                    var waveCol = root.flash ? root.cDanger : root.accent;

                    var grad = ctx.createLinearGradient(0, cy - 240, 0, cy + 240);
                    grad.addColorStop(0.0, Qt.rgba(waveCol.r, waveCol.g, waveCol.b, 0.04));
                    grad.addColorStop(0.5, Qt.rgba(waveCol.r, waveCol.g, waveCol.b, root.cavaHasAudio ? 0.34 : 0.10));
                    grad.addColorStop(1.0, Qt.rgba(waveCol.r, waveCol.g, waveCol.b, 0.04));

                    // Верхний контур симметричной волны
                    ctx.beginPath();
                    ctx.moveTo(0, cy);
                    for (var i = 0; i < n; i++) {
                        var distC = Math.abs(i - (n / 2 - 0.5));
                        var fIdx = Math.min(n - 1, Math.floor(distC * 1.8));
                        var v = root.cavaHasAudio ? (root.cavaBars[fIdx] || 0) : (0.06 + 0.04 * Math.sin(root.idlePhase + i * 0.25));
                        var env = 1.0 - Math.pow(distC / (n / 2), 1.6);
                        var amp = (14 + v * 230) * (0.25 + 0.75 * env);
                        var x = i * stepX;
                        ctx.lineTo(x, cy - amp);
                    }
                    // Нижний зеркальный контур волны
                    for (var j = n - 1; j >= 0; j--) {
                        var distC2 = Math.abs(j - (n / 2 - 0.5));
                        var fIdx2 = Math.min(n - 1, Math.floor(distC2 * 1.8));
                        var v2 = root.cavaHasAudio ? (root.cavaBars[fIdx2] || 0) : (0.06 + 0.04 * Math.sin(root.idlePhase + j * 0.25));
                        var env2 = 1.0 - Math.pow(distC2 / (n / 2), 1.6);
                        var amp2 = (14 + v2 * 230) * (0.25 + 0.75 * env2);
                        var x2 = j * stepX;
                        ctx.lineTo(x2, cy + amp2);
                    }
                    ctx.closePath();
                    ctx.fillStyle = grad;
                    ctx.fill();

                    ctx.strokeStyle = Qt.rgba(waveCol.r, waveCol.g, waveCol.b, 0.55);
                    ctx.lineWidth = 1.8;
                    ctx.stroke();
                }
            }
        }

        // =================================================================
        // ===  СЛОЙ 2: ЦЕНТРАЛЬНЫЙ 3D-ПОСТЕР (ЧАСЫ + ЦЕНЗУРНАЯ ЛЕНТА)    ===
        // =================================================================
        Item {
            id: poster3DStage
            width: 1920
            height: 1080
            // №5 Camera Pump на басу + №14 Провал в туннель при auth.leaving
            scale: root.auth.leaving
                   ? 1.42
                   : ((0.92 + 0.08 * root.reveal) * (1.0 + 0.055 * root.beatPump))
            opacity: root.auth.leaving ? 0.0 : root.reveal
            transformOrigin: Item.Center

            Behavior on scale {
                enabled: root.auth.leaving
                NumberAnimation { duration: Math.max(1, root.dur(380)); easing.type: Easing.InExpo }
            }
            Behavior on opacity {
                enabled: root.auth.leaving
                NumberAnimation { duration: Math.max(1, root.dur(320)); easing.type: Easing.InQuad }
            }

            // №4. Настоящий 3D-наклон постера в такт басу и нажатиям клавиш
            transform: [
                Rotation {
                    origin.x: 960
                    origin.y: 540
                    axis { x: 1; y: 0; z: 0 }
                    angle: root.tiltX
                },
                Rotation {
                    origin.x: 960
                    origin.y: 540
                    axis { x: 0; y: 1; z: 0 }
                    angle: root.tiltY
                }
            ]

            // -------------------------------------------------------------
            // №1. МОНОЛИТНЫЕ ВЕРТИКАЛЬНЫЕ ЧАСЫ НА ~70% ВЫСОТЫ ЭКРАНА
            // -------------------------------------------------------------
            Item {
                id: stackedClock
                width: 900
                height: 750
                anchors.horizontalCenter: parent.horizontalCenter
                y: 120

                readonly property string hhStr: Qt.formatTime(root.now, "hh")
                readonly property string mmStr: Qt.formatTime(root.now, "mm")
                readonly property int digitPx: root.fs(355)
                readonly property real rgbSplitX: root.rgbSplitActive ? 10 : 0

                // Хроматический двойник: КРАСНЫЙ КАНАЛ (№5 Beat Pump & RGB Split)
                Column {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: -stackedClock.rgbSplitX - root.glitchSplitX * 0.45
                    spacing: -Math.round(stackedClock.digitPx * 0.22)
                    visible: root.rgbSplitActive && !root.perfMode
                    opacity: 0.62

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stackedClock.hhStr
                        color: "#ff1744"
                        font.family: root.fontUi
                        font.pixelSize: stackedClock.digitPx
                        font.weight: Font.Black
                        lineHeight: 0.78
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stackedClock.mmStr
                        color: "#ff1744"
                        font.family: root.fontUi
                        font.pixelSize: stackedClock.digitPx
                        font.weight: Font.Black
                        lineHeight: 0.78
                    }
                }

                // Хроматический двойник: ЦИАНОВЫЙ КАНАЛ (№5 Beat Pump & RGB Split)
                Column {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: stackedClock.rgbSplitX + root.glitchSplitX * 0.45
                    spacing: -Math.round(stackedClock.digitPx * 0.22)
                    visible: root.rgbSplitActive && !root.perfMode
                    opacity: 0.62

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stackedClock.hhStr
                        color: "#00e5ff"
                        font.family: root.fontUi
                        font.pixelSize: stackedClock.digitPx
                        font.weight: Font.Black
                        lineHeight: 0.78
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stackedClock.mmStr
                        color: "#00e5ff"
                        font.family: root.fontUi
                        font.pixelSize: stackedClock.digitPx
                        font.weight: Font.Black
                        lineHeight: 0.78
                    }
                }

                // НИЖНИЙ СЛОЙ ЦИФР: Сплошная заливка accent со жёстким смещением 10×10 px
                Column {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 10 - root.glitchSplitX
                    anchors.verticalCenterOffset: 10
                    spacing: -Math.round(stackedClock.digitPx * 0.22)

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stackedClock.hhStr
                        color: root.flash || root.auth.fail ? root.cDanger : (root.dropNegative ? root.cText : root.accent)
                        font.family: root.fontUi
                        font.pixelSize: stackedClock.digitPx
                        font.weight: Font.Black
                        lineHeight: 0.78
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: stackedClock.mmStr
                        color: root.flash || root.auth.fail ? root.cDanger : (root.dropNegative ? root.cText : root.accent)
                        font.family: root.fontUi
                        font.pixelSize: stackedClock.digitPx
                        font.weight: Font.Black
                        lineHeight: 0.78
                    }
                }

                // ВЕРХНИЙ СЛОЙ ЦИФР: Чёткий контур + полупрозрачная заливка (сквозь них видна волна CAVA)
                Item {
                    anchors.fill: parent
                    x: root.glitchSplitX

                    // Усиление толщины контура (2 px) для гигантского постерного кегля
                    Repeater {
                        model: [
                            { dx: -2, dy: 0 },
                            { dx:  2, dy: 0 },
                            { dx:  0, dy: -2 },
                            { dx:  0, dy: 2 }
                        ]
                        delegate: Column {
                            required property var modelData
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: modelData.dx
                            anchors.verticalCenterOffset: modelData.dy
                            spacing: -Math.round(stackedClock.digitPx * 0.22)

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: stackedClock.hhStr
                                color: root.clockOutlineColor
                                font.family: root.fontUi
                                font.pixelSize: stackedClock.digitPx
                                font.weight: Font.Black
                                lineHeight: 0.78
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: stackedClock.mmStr
                                color: root.clockOutlineColor
                                font.family: root.fontUi
                                font.pixelSize: stackedClock.digitPx
                                font.weight: Font.Black
                                lineHeight: 0.78
                            }
                        }
                    }

                    // TikTok Edit RGB Chromatic Split за гигантскими манга-часами
                    Column {
                        visible: !root.perfMode
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: -4 - (censorStrip.slamScale - 1.0) * 24 - (root.flash ? 8 : 0)
                        spacing: -Math.round(stackedClock.digitPx * 0.22)
                        opacity: 0.34 + Math.min(0.45, Math.abs(censorStrip.slamScale - 1.0) * 1.4) + (root.flash ? 0.45 : 0.0)
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: stackedClock.hhStr; color: "#ff2a6d"; font.family: root.fontUi; font.pixelSize: stackedClock.digitPx; font.weight: Font.Black; lineHeight: 0.78 }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: stackedClock.mmStr; color: "#ff2a6d"; font.family: root.fontUi; font.pixelSize: stackedClock.digitPx; font.weight: Font.Black; lineHeight: 0.78 }
                    }
                    Column {
                        visible: !root.perfMode
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: 4 + (censorStrip.slamScale - 1.0) * 24 + (root.flash ? 8 : 0)
                        spacing: -Math.round(stackedClock.digitPx * 0.22)
                        opacity: 0.34 + Math.min(0.45, Math.abs(censorStrip.slamScale - 1.0) * 1.4) + (root.flash ? 0.45 : 0.0)
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: stackedClock.hhStr; color: "#05d9e8"; font.family: root.fontUi; font.pixelSize: stackedClock.digitPx; font.weight: Font.Black; lineHeight: 0.78 }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: stackedClock.mmStr; color: "#05d9e8"; font.family: root.fontUi; font.pixelSize: stackedClock.digitPx; font.weight: Font.Black; lineHeight: 0.78 }
                    }

                    // Внутренняя сердцевина цифр (просвечивает звуковую волну позади)
                    Column {
                        anchors.centerIn: parent
                        spacing: -Math.round(stackedClock.digitPx * 0.22)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: stackedClock.hhStr
                            color: Qt.alpha(root.cBg, root.solid ? 0.85 : 0.24)
                            style: Text.Outline
                            styleColor: root.clockOutlineColor
                            font.family: root.fontUi
                            font.pixelSize: stackedClock.digitPx
                            font.weight: Font.Black
                            lineHeight: 0.78
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: stackedClock.mmStr
                            color: Qt.alpha(root.cBg, root.solid ? 0.85 : 0.24)
                            style: Text.Outline
                            styleColor: root.clockOutlineColor
                            font.family: root.fontUi
                            font.pixelSize: stackedClock.digitPx
                            font.weight: Font.Black
                            lineHeight: 0.78
                        }
                    }
                }
            }

            // -------------------------------------------------------------
            // №7, №8, №9. КОНТРАСТНАЯ «ЦЕНЗУРНАЯ» ЛЕНТА ПОВЕРХ СТЫКА ЧАСОВ
            //             + УДАРНЫЙ ВЛЁТ ЛИРИКИ + БЕГУЩИЕ ТИКЕРЫ КОНТЕКСТА
            // -------------------------------------------------------------
            Item {
                id: lyricPosterBand
                width: parent.width
                height: 146
                anchors.verticalCenter: stackedClock.verticalCenter
                anchors.verticalCenterOffset: 4

                // Верхняя техническая бегущая строка (lyricPrev Ticker №9)
                Rectangle {
                    id: topTickerStrip
                    width: parent.width
                    height: 26
                    anchors.bottom: censorStrip.top
                    color: Qt.alpha(root.cBg, 0.88)
                    border.width: 1
                    border.color: Qt.alpha(root.cText, 0.22)
                    clip: true
                    visible: root.mediaActive

                    readonly property string tickerLine: {
                        let p = root.lyricPrev !== "" ? root.lyricPrev.toUpperCase() : "STANDBY";
                        let trk = (root.mediaArtist !== "" ? root.mediaArtist + " — " : "") + root.mediaTitle;
                        let chunk = "PREV // " + p + "   >>>   TRACK // " + trk.toUpperCase() + "   ///   ";
                        return chunk + chunk + chunk;
                    }

                    Text {
                        id: topTickerText
                        anchors.verticalCenter: parent.verticalCenter
                        text: topTickerStrip.tickerLine
                        color: root.cTextDim
                        font.family: root.fontMono
                        font.pixelSize: root.fs(11)
                        font.bold: true
                        font.letterSpacing: 1.5

                        NumberAnimation on x {
                            from: 0
                            to: -640
                            duration: 9500
                            loops: Animation.Infinite
                            running: topTickerStrip.visible && !root.reduceMotion
                        }
                    }
                }

                // Главная «цензурная» лента во всю ширину постера (Brutalist Lyric Strip №7 + Edit RGB лучи)
                Rectangle {
                    id: censorStrip
                    width: parent.width
                    height: 78
                    anchors.centerIn: parent
                    color: root.stripFillColor
                    clip: true

                    Rectangle {
                        visible: !root.perfMode
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 2
                        z: 10
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#ff2a6d" }
                            GradientStop { position: 0.5; color: root.accent }
                            GradientStop { position: 1.0; color: "#05d9e8" }
                        }
                    }
                    Rectangle {
                        visible: !root.perfMode
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 2
                        z: 10
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#05d9e8" }
                            GradientStop { position: 0.5; color: "#ffffff" }
                            GradientStop { position: 1.0; color: "#ff2a6d" }
                        }
                    }

                    // Кинетический текст реплики с чередующимся микро-наклоном -1.8° / +1.8° (№8)
                    property real slamScale: 1.0
                    property real slamTilt: -1.8
                    property int lineParity: 1

                    readonly property string bannerHeadline: {
                        if (root.flash || root.auth.fail) return "ACCESS DENIED // INVALID PASSCODE";
                        if (root.mediaActive) {
                            if (root.lyricCurr !== "") return root.lyricCurr.toUpperCase();
                            if (root.mediaTitle !== "") return root.mediaTitle.toUpperCase();
                        }
                        return Qt.locale("en_US").toString(root.now, "dddd · d MMMM yyyy").toUpperCase() + " // DEVX OS";
                    }

                    ParallelAnimation {
                        id: lyricSlamAnim
                        NumberAnimation {
                            target: censorStrip
                            property: "slamScale"
                            from: root.reduceMotion ? 1.0 : 1.32
                            to: 1.0
                            duration: Math.max(1, root.dur(240))
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.7
                        }
                    }

                    Connections {
                        target: root
                        function onLyricCurrChanged() {
                            censorStrip.lineParity = -censorStrip.lineParity;
                            censorStrip.slamTilt = censorStrip.lineParity * 1.8;
                            lyricSlamAnim.restart();
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        width: 1760
                        horizontalAlignment: Text.AlignHCenter
                        text: censorStrip.bannerHeadline
                        color: root.stripTextColor
                        font.family: root.fontUi
                        font.pixelSize: root.fs(34)
                        font.weight: Font.Black
                        font.letterSpacing: 2.0
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        scale: censorStrip.slamScale
                        rotation: censorStrip.slamTilt
                    }
                }

                // Нижняя техническая бегущая строка (lyricNext Ticker №9)
                Rectangle {
                    id: bottomTickerStrip
                    width: 1920
                    height: 26
                    anchors.top: censorStrip.bottom
                    color: Qt.alpha(root.cBg, 0.88)
                    border.width: 1
                    border.color: Qt.alpha(root.cText, 0.22)
                    clip: true
                    visible: root.mediaActive

                    readonly property string tickerLine: {
                        let nxt = root.lyricNext !== "" ? root.lyricNext.toUpperCase() : "END OF SEQUENCE";
                        let st = root.mediaPlaying ? "PLAYING" : "PAUSED";
                        let chunk = "NEXT // " + nxt + "   >>>   STATE // " + st + "   ///   ";
                        return chunk + chunk + chunk;
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: bottomTickerStrip.tickerLine
                        color: root.accent
                        font.family: root.fontMono
                        font.pixelSize: root.fs(11)
                        font.bold: true
                        font.letterSpacing: 1.5

                        NumberAnimation on x {
                            from: -640
                            to: 0
                            duration: 9500
                            loops: Animation.Infinite
                            running: bottomTickerStrip.visible && !root.reduceMotion
                        }
                    }
                }
            }
        }

        // =================================================================
        // ===  СЛОЙ 4: 360° ПЕРИМЕТР-ЭКВАЛАЙЗЕР ПО ВСЕМ 4 ГРАНЯМ (№10)     ===
        // =================================================================
        Canvas {
            id: perimeterEqCanvas
            anchors.fill: parent
            opacity: root.auth.leaving ? 0.0 : root.uiAlpha
            Behavior on opacity { NumberAnimation { duration: Math.max(1, root.dur(280)) } }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);

                // 48 полос распределены по 12 на каждую грань (верх, низ, лево, право)
                // Басовые частоты (индексы 0..5) привязаны к УГЛАМ, высокие (6..11) — к ЦЕНТРАМ сторон
                var perSide = 12;
                var barCol = root.flash || root.auth.fail ? root.cDanger : (root.dropNegative ? root.cText : root.accent);

                function cornerFreqValue(localIdx) {
                    // localIdx: 0..11 -> расстояние от ближайшего угла (0..5)
                    var distFromCorner = Math.min(localIdx, perSide - 1 - localIdx);
                    var freqIdx = Math.min(root.cavaCount - 1, distFromCorner * 4);
                    if (root.cavaHasAudio) {
                        return Math.max(0.05, root.cavaBars[freqIdx] || 0);
                    }
                    return (root.reduceMotion || root.perfMode)
                           ? 0.06
                           : (0.05 + 0.04 * Math.sin(root.idlePhase + distFromCorner * 0.55));
                }

                // 1. ВЕРХНЯЯ И НИЖНЯЯ ГРАНИ (по 12 полос)
                var hStep = width / perSide;
                var hBarW = Math.min(18, hStep * 0.22);
                for (var i = 0; i < perSide; i++) {
                    var val = cornerFreqValue(i);
                    var len = 10 + val * 115;
                    var xCenter = (i + 0.5) * hStep;

                    ctx.fillStyle = Qt.rgba(barCol.r, barCol.g, barCol.b, root.cavaHasAudio ? 0.85 : 0.30);
                    // Сверху вниз
                    ctx.fillRect(xCenter - hBarW / 2, 0, hBarW, len);
                    // Снизу вверх
                    ctx.fillRect(xCenter - hBarW / 2, height - len, hBarW, len);
                }

                // 2. ЛЕВАЯ И ПРАВАЯ ГРАНИ (по 12 полос)
                var vStep = height / perSide;
                var vBarH = Math.min(18, vStep * 0.26);
                for (var j = 0; j < perSide; j++) {
                    var valV = cornerFreqValue(j);
                    var lenV = 10 + valV * 135;
                    var yCenter = (j + 0.5) * vStep;

                    ctx.fillStyle = Qt.rgba(barCol.r, barCol.g, barCol.b, root.cavaHasAudio ? 0.85 : 0.30);
                    // Слева направо
                    ctx.fillRect(0, yCenter - vBarH / 2, lenV, vBarH);
                    // Справа налево
                    ctx.fillRect(width - lenV, yCenter - vBarH / 2, lenV, vBarH);
                }
            }
        }

        // =================================================================
        // ===  СЛОЙ 5: УГЛОВЫЕ ТЕХНИЧЕСКИЕ ШТАМПЫ (№12) + ПРИЦЕЛ ПАРОЛЯ (№13)
        // =================================================================
        Item {
            id: hudOverlay
            anchors.fill: parent
            opacity: root.auth.leaving ? 0.0 : root.uiAlpha
            Behavior on opacity { NumberAnimation { duration: Math.max(1, root.dur(260)) } }

            // Единая рамка видоискателей TikTok Edit × Manga по краям экрана блокировки
            Item {
                visible: !root.perfMode
                anchors.fill: parent
                anchors.margins: 24
                z: 0
                Rectangle { x: 0; y: 0; width: 22; height: 2; color: "#ffffff"; opacity: 0.65 }
                Rectangle { x: 0; y: 0; width: 2; height: 22; color: root.accent; opacity: 0.85 }
                Rectangle { anchors.right: parent.right; y: 0; width: 22; height: 2; color: "#05d9e8"; opacity: 0.85 }
                Rectangle { anchors.right: parent.right; y: 0; width: 2; height: 22; color: "#ffffff"; opacity: 0.65 }
                Rectangle { x: 0; anchors.bottom: parent.bottom; width: 22; height: 2; color: "#ff2a6d"; opacity: 0.85 }
                Rectangle { x: 0; anchors.bottom: parent.bottom; width: 2; height: 22; color: "#ffffff"; opacity: 0.65 }
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 22; height: 2; color: root.accent; opacity: 0.85 }
                Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 2; height: 22; color: "#ffffff"; opacity: 0.65 }
            }

            // ВЕРХНИЙ ЛЕВЫЙ УГОЛ: USR // user@host + аптайм
            Column {
                x: 48
                y: 44
                spacing: 4

                Text {
                    text: "USR // " + (Quickshell.env("USER") || "user") + "@" + root.hostName
                    color: root.cText
                    font.family: root.fontMono
                    font.pixelSize: root.fs(13)
                    font.bold: true
                }
                Text {
                    text: "UP  // " + root.uptimeStr.toUpperCase() + "   ·   " + root.sty.name.toUpperCase()
                    color: root.cTextDim
                    font.family: root.fontMono
                    font.pixelSize: root.fs(11)
                    font.bold: true
                }
            }

            // ВЕРХНИЙ ПРАВЫЙ УГОЛ: KEY // EN + тревожный маркер CAPS
            Column {
                anchors.right: parent.right
                anchors.rightMargin: 48
                y: 44
                spacing: 4

                Text {
                    anchors.right: parent.right
                    text: "KEY // " + root.layout.toUpperCase()
                    color: root.cText
                    font.family: root.fontMono
                    font.pixelSize: root.fs(13)
                    font.bold: true
                }

                Text {
                    anchors.right: parent.right
                    text: root.capsLockOn ? "[!] CAPS LOCK ACTIVE" : "CAPS // OFF"
                    color: root.capsLockOn ? root.cWarning : root.cTextDim
                    font.family: root.fontMono
                    font.pixelSize: root.fs(11)
                    font.bold: true
                }
            }

            // НИЖНИЙ ЛЕВЫЙ УГОЛ: SYS // PWR (переключатель меню питания)
            Column {
                x: 48
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 44
                spacing: 6

                Row {
                    spacing: 12
                    visible: root.pm >= 0

                    Repeater {
                        model: root.powerActions
                        delegate: Text {
                            required property var modelData
                            required property int index
                            readonly property bool sel: root.pm === index || pMa.containsMouse

                            text: (sel ? "[" : " ") + modelData.t + (sel ? "]" : " ")
                            color: sel ? modelData.color : root.cTextDim
                            font.family: root.fontMono
                            font.pixelSize: root.fs(12)
                            font.bold: true

                            MouseArea {
                                id: pMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.powerActionRequested(modelData.act)
                            }
                        }
                    }
                }

                Text {
                    text: root.pm >= 0 ? "SYS // [← →] SELECT · [ENTER] EXEC · [↓] CLOSE" : "SYS // [↑] POWER CONTROLS"
                    color: root.pm >= 0 ? root.accent : root.cTextDim
                    font.family: root.fontMono
                    font.pixelSize: root.fs(11)
                    font.bold: true

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.pm = root.pm >= 0 ? -1 : 0;
                            root.triggerKeyPulse();
                        }
                    }
                }
            }

            // НИЖНИЙ ПРАВЫЙ УГОЛ: PWR // 84% с мини-шкалой заряда
            Column {
                anchors.right: parent.right
                anchors.rightMargin: 48
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 44
                spacing: 6
                visible: root.hasBattery

                Text {
                    anchors.right: parent.right
                    text: "PWR // " + root.batteryPercent + "%"
                    color: root.batteryPercent <= 20 ? root.cDanger : root.cText
                    font.family: root.fontMono
                    font.pixelSize: root.fs(13)
                    font.bold: true
                }

                Rectangle {
                    anchors.right: parent.right
                    width: 110
                    height: 5
                    color: Qt.alpha(root.cText, 0.16)

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, root.batteryPercent / 100.0))
                        height: parent.height
                        color: root.batteryPercent <= 20 ? root.cDanger : root.accent
                    }
                }
            }

            // -------------------------------------------------------------
            // №13. ОПТИЧЕСКИЙ ПРИЦЕЛ ВВОДА ПАРОЛЯ (Tactical Reticle Input)
            // -------------------------------------------------------------
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 42
                spacing: 10

                Item {
                    id: tacticalReticle
                    anchors.horizontalCenter: parent.horizontalCenter
                    // Динамическое расширение засечек при вводе символов и keyPulse
                    readonly property real spread: Math.min(180, root.auth.buffer.length * 9) + root.keyPulse * 18
                    width: 340 + spread
                    height: 46

                    readonly property color reticleColor: root.flash || root.auth.fail
                                                          ? root.cDanger
                                                          : (root.auth.busy || root.auth.buffer.length > 0
                                                             ? root.accent
                                                             : root.cText)

                    // Левая угловая скобка [ и боковая засечка
                    Canvas {
                        anchors.fill: parent
                        property color col: tacticalReticle.reticleColor
                        onColChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            ctx.strokeStyle = col;
                            ctx.lineWidth = 2.5;

                            var bW = 14;
                            var padX = 24;
                            var topY = 4;
                            var botY = height - 4;
                            var midY = height / 2;

                            // Левая скобка [
                            ctx.beginPath();
                            ctx.moveTo(padX + bW, topY);
                            ctx.lineTo(padX, topY);
                            ctx.lineTo(padX, botY);
                            ctx.lineTo(padX + bW, botY);
                            // Левая боковая засечка -
                            ctx.moveTo(0, midY);
                            ctx.lineTo(padX - 6, midY);
                            ctx.stroke();

                            // Правая скобка ]
                            var rX = width - padX;
                            ctx.beginPath();
                            ctx.moveTo(rX - bW, topY);
                            ctx.lineTo(rX, topY);
                            ctx.lineTo(rX, botY);
                            ctx.lineTo(rX - bW, botY);
                            // Правая боковая засечка -
                            ctx.moveTo(width, midY);
                            ctx.lineTo(rX + 6, midY);
                            ctx.stroke();
                        }
                    }

                    // Сегменты-точки введённого пароля внутри прицела
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        visible: root.auth.buffer.length > 0

                        Repeater {
                            model: Math.min(root.auth.buffer.length, 24)
                            delegate: Rectangle {
                                required property int index
                                readonly property bool isHead: index === Math.min(root.auth.buffer.length, 24) - 1
                                width: isHead ? 9 + 3 * root.keyPulse : 7
                                height: isHead ? 9 + 3 * root.keyPulse : 7
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.flash || root.auth.fail
                                       ? root.cDanger
                                       : (isHead ? root.cText : root.accent)
                            }
                        }
                    }

                    // Подсказка в центре при пустом буфере
                    Text {
                        anchors.centerIn: parent
                        visible: root.auth.buffer.length === 0
                        text: root.auth.busy ? "AUTHENTICATING..." : "ENTER PASSCODE"
                        color: root.cTextDim
                        font.family: root.fontMono
                        font.pixelSize: root.fs(12)
                        font.bold: true
                        font.letterSpacing: 2.0
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.auth.buffer.length > 0 && !root.auth.busy
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.auth.submit()
                    }
                }

                // Статусная строка под прицелом
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.family: root.fontMono
                    font.pixelSize: root.fs(11)
                    font.bold: true
                    color: root.flash || root.auth.fail
                           ? root.cDanger
                           : (root.auth.leaving || root.auth.busy ? root.accent : root.cTextDim)
                    text: root.auth.leaving
                          ? "UNLOCKED // ENTERING SESSION"
                          : root.auth.busy
                            ? "VERIFYING CREDENTIALS..."
                            : root.auth.fail
                              ? ("ERR // " + (root.auth.errorMsg || "INVALID PASSCODE").toUpperCase())
                              : root.auth.buffer.length > 0
                                ? ("LEN // " + root.auth.buffer.length + "   ·   [ENTER] UNLOCK   ·   [ESC] CLEAR")
                                : "TYPE TO UNLOCK"
                }
            }
        }
    }
}