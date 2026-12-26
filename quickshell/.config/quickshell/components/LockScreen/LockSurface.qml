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
    signal cavaFrame()
    signal tunnelFrame()

    function focusInput() {
        stage.forceActiveFocus();
    }

    // =====================================================================
    // ===  СТИЛЬ-ДВИЖОК (синхронизируется с ~/.config/quickshell/devx-ui.json)
    // =====================================================================
    readonly property string uiCfgPath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"

    property string stylePreset: "system"
    property string lockStyle: "phonk"         // aether | chrono | phonk | vinyl | editorial | prism | bios | fighter | synth | vault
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
          icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, dyn: false,
          dark:  { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" },
          light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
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

    readonly property var sty: findById(stylePresets, stylePreset, 0)
    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)
    readonly property int nowHour: now.getHours()
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))

    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? Theme.accentPrimary
                                       : (accentMode === "custom" ? customAccent : sty.accent)
    readonly property color accent: {
        const c = baseAccent;
        const h = Math.max(0, c.hslHue), s = c.hslSaturation, l = c.hslLightness;
        if (dynamicColor) return Qt.hsla(h, Math.min(s, 0.75), isDark ? 0.78 : 0.40, 1);
        if (sty.id === "system" && accentMode !== "custom") {
            return (!isDark && l > 0.68) ? Qt.hsla(h, Math.min(0.85, s + 0.08), 0.50, 1) : c;
        }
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
        if (sty.id === "system" && isDark) return { bg: Theme.bgBase, surface: Theme.bgElevated, text: Theme.textPrimary, dim: Theme.textSecondary };
        return isDark ? (sty.dark || { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" })
                      : (sty.light || { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" });
    }

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"
    readonly property color cWarning: "#f59e0b"
    readonly property color cSuccess: "#22c55e"

    // Инвертируемые цвета для Drop Negative Flash (Phonk Tunnel)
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

    // LockScreen style resolver (10 independent concepts in components/LockScreen/)
    readonly property string activeStyleUrl: {
        switch (root.lockStyle) {
            case "aether":    return Qt.resolvedUrl("LockAetherLotus_UI.qml");
            case "chrono":    return Qt.resolvedUrl("LockChronosAstrolabe_UI.qml");
            case "vinyl":     return Qt.resolvedUrl("LockVinylDeck_UI.qml");
            case "editorial": return Qt.resolvedUrl("LockEditorialPoster_UI.qml");
            case "prism":     return Qt.resolvedUrl("LockPrismHud_UI.qml");
            case "bios":      return Qt.resolvedUrl("LockBiosMatrix_UI.qml");
            case "fighter":   return Qt.resolvedUrl("LockFighterHud_UI.qml");
            case "synth":     return Qt.resolvedUrl("LockSynthHorizon_UI.qml");
            case "vault":     return Qt.resolvedUrl("LockCyberVault_UI.qml");
            default:          return Qt.resolvedUrl("LockPhonkTunnel_UI.qml");
        }
    }

    color: cBg

    // =====================================================================
    // ===  СИСТЕМНОЕ СОСТОЯНИЕ И ПРОЦЕССЫ  ================================
    // =====================================================================
    readonly property var bat: UPower.displayDevice
    property date now: new Date()
    property bool colonBlink: true
    readonly property string userName: Quickshell.env("USER") || "user"
    property string hostName: "linux"
    property string kernelVer: ""
    property string uptimeStr: "0M"

    property bool mediaActive: false
    property bool mediaPlaying: false
    property string mediaArtist: ""
    property string mediaTitle: ""
    property string mediaArt: ""
    property int mediaPosMs: 0
    property int mediaDurMs: 0
    property string lyricPrev: ""
    property string lyricCurr: ""
    property string lyricNext: ""

    function applyCfg(d) {
        if (!d) return;
        const ov = (d.componentOverrides && d.componentOverrides["lock-screen"] && d.componentOverrides["lock-screen"].enabled === true)
            ? d.componentOverrides["lock-screen"] : null;
        const keys = [
            "stylePreset", "lockStyle", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
            "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle",
            "fontOverride", "solidSurfaces", "animProfile", "animSpeed", "overshootMul", "reduceMotion",
            "animHover", "perfMode"
        ];
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i];
            const rawVal = (ov && ov[k] !== undefined && ov[k] !== null) ? ov[k] : d[k];
            if (rawVal !== undefined && rawVal !== null && root[k] !== rawVal) root[k] = rawVal;
        }
    }

    FileView {
        id: uiCfgFile
        path: root.uiCfgPath
        blockLoading: true
        watchChanges: true
        property string _lastUiCfgRaw: ""
        onFileChanged: reload()
        onLoaded: {
            const raw = (text() || "").trim();
            if (!raw || raw === _lastUiCfgRaw) return;
            _lastUiCfgRaw = raw;
            try { root.applyCfg(JSON.parse(raw)); } catch (e) {}
        }
    }

    // 500ms tick: toggles colonBlink & updates `now` only once per second
    // NOTE: Never read `root.visible` on WlSessionLockSurface (its QWindow* is null during QML finalize!)
    Timer {
        id: clockTimer
        running: !root.auth.leaving
        repeat: true
        interval: 500
        triggeredOnStart: true
        property int _lastSec: -1
        onTriggered: {
            root.colonBlink = !root.colonBlink;
            const d = new Date();
            const s = d.getSeconds();
            if (s !== _lastSec) {
                _lastSec = s;
                root.now = d;
            }
        }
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

    // Persistent low-CPU lyrics & MPRIS daemon (replaces 420ms Python+playerctl fork storm!)
    Process {
        id: lyricsProc
        running: !root.auth.leaving
        command: ["python3", "-u", Qt.resolvedUrl("lyrics_sync.py").toString().replace("file://", ""), "--daemon"]
        stdout: SplitParser {
            onRead: (line) => {
                if (!line) return;
                try {
                    const obj = JSON.parse(line);
                    const act = !!obj.active;
                    if (root.mediaActive !== act) root.mediaActive = act;
                    const pl = !!obj.playing;
                    if (root.mediaPlaying !== pl) root.mediaPlaying = pl;
                    const ar = obj.artist || "";
                    if (root.mediaArtist !== ar) root.mediaArtist = ar;
                    const ti = obj.title || "";
                    if (root.mediaTitle !== ti) root.mediaTitle = ti;
                    const art = obj.art || "";
                    if (root.mediaArt !== art) root.mediaArt = art;
                    const pos = obj.pos_ms || 0;
                    if (root.mediaPosMs !== pos) root.mediaPosMs = pos;
                    const dur = obj.dur_ms || 0;
                    if (root.mediaDurMs !== dur) root.mediaDurMs = dur;
                    const lp = obj.prev || "";
                    if (root.lyricPrev !== lp) root.lyricPrev = lp;
                    const lc = obj.curr || "";
                    if (root.lyricCurr !== lc) root.lyricCurr = lc;
                    const ln = obj.next || "";
                    if (root.lyricNext !== ln) root.lyricNext = ln;
                } catch (e) {}
            }
        }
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

    SequentialAnimation {
        id: rgbSplitAnim
        running: false
        PropertyAction { target: root; property: "rgbSplitActive"; value: true }
        PauseAnimation { duration: 60 }
        PropertyAction { target: root; property: "rgbSplitActive"; value: false }
    }

    SequentialAnimation {
        id: dropNegativeAnim
        running: false
        PropertyAction { target: root; property: "dropNegative"; value: true }
        PauseAnimation { duration: 65 }
        PropertyAction { target: root; property: "dropNegative"; value: false }
    }

    // Pauses automatically on styles with their own internal 60 FPS loop (`aether`, `chrono`) or static styles (`bios`)
    readonly property bool styleUsesTunnel: root.lockStyle !== "aether" && root.lockStyle !== "chrono"
                                            && (root.lockStyle !== "bios" || (root.mediaActive && !root.cavaHasAudio))
    Timer {
        running: !root.auth.leaving && !root.reduceMotion && !root.perfMode && root.styleUsesTunnel
        repeat: true
        interval: 25
        onTriggered: {
            const speed = 0.008 + 0.028 * root.bassEnergy + 0.025 * root.beatPump + (root.auth.leaving ? 0.14 : 0);
            root.tunnelPhase = (root.tunnelPhase + speed) % 1.0;
            root.idlePhase = (root.idlePhase + 0.045) % (Math.PI * 2);
            root.tunnelFrame();
        }
    }

    property var _cavaWorkBuf: new Array(48).fill(0)
    Process {
        id: cavaProc
        running: !root.auth.leaving && !(root.perfMode && root.lockStyle === "bios" && !root.mediaActive)
        command: [
            Quickshell.env("HOME") + "/.config/quickshell/scripts/music_fast_helper",
            "--cava-run",
            root.perfMode ? "30" : "60"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                if (!line) return;
                const len = line.length;

                // O(1)-style zero-alloc silence fast-path: if already silent and frame has only '0' / ';', do ZERO work & ZERO repaints!
                if (!root.cavaHasAudio) {
                    let nonZero = false;
                    for (let c = 0; c < len; c++) {
                        const ch = line.charCodeAt(c);
                        if (ch >= 49 && ch <= 57) { nonZero = true; break; } // '1'..'9'
                    }
                    if (!nonZero) return;
                }

                // Zero-allocation charCodeAt integer parser (eliminates 49-string split(";") array 60x/sec!)
                const buf = root._cavaWorkBuf;
                let barIdx = 0;
                let acc = 0;
                let hasDigit = false;
                let maxVal = 0;
                let bassSum = 0;

                for (let c = 0; c <= len && barIdx < 48; c++) {
                    const ch = c < len ? line.charCodeAt(c) : 59;
                    if (ch >= 48 && ch <= 57) {
                        acc = acc * 10 + (ch - 48);
                        hasDigit = true;
                    } else if (ch === 59 || ch <= 32) {
                        if (hasDigit) {
                            const target = (acc > 100 ? 100 : acc) * 0.01;
                            let v = buf[barIdx] * 0.42 + target * 0.58;
                            if (v < 0.002) v = 0;
                            buf[barIdx] = v;
                            if (v > maxVal) maxVal = v;
                            if (barIdx < 6) bassSum += v;
                            barIdx++;
                            acc = 0;
                            hasDigit = false;
                        }
                    }
                }

                const nowActive = maxVal >= 0.004;
                if (!nowActive) {
                    for (let z = 0; z < 48; z++) buf[z] = 0;
                }
                root.cavaBars = buf.slice();
                root.cavaHasAudio = nowActive;
                const newBass = nowActive ? (bassSum / 6.0) : 0.0;

                if (newBass > 0.72 && root.bassEnergy <= 0.72 && !root.reduceMotion && !root.perfMode && !root.auth.leaving) {
                    const nowMs = Date.now();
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
                root.cavaFrame();
            }
        }
    }

    // =====================================================================
    // ===  АНИМАЦИИ ВВОДА, ГЛИТЧ-ОШИБКИ И РАСКРЫТИЯ  ======================
    // =====================================================================
    property real reveal: 0
    property real uiAlpha: 0
    property bool flash: false
    property real keyPulse: 0

    function triggerKeyPulse() {
        if (root.reduceMotion || root.durMul === 0) return;
        keyPulse = 1.0;
        pulseDecay.restart();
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
        try { root.applyCfg(JSON.parse(uiCfgFile.text() || "{}")); } catch (e) {}
        bootSequence.restart();
        stage.forceActiveFocus();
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
    // ===  АДАПТИВНЫЙ ХОЛСТ 1920×1080 + ДИНАМИЧЕСКАЯ ЗАГРУЗКА СТИЛЯ        ===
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

        // Wallpaper + adaptive tint capped to 1920x1080 texture (saves ~25MB VRAM on 4K wallpapers!)
        Image {
            id: wallBgImage
            anchors.fill: parent
            source: "file://" + Quickshell.env("HOME") + "/.cache/devx-current-wall.img"
            sourceSize: Qt.size(1920, 1080)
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

        // Динамически загружаемый стиль LockScreen (отдельный QML-файл на каждый концепт)
        Loader {
            id: styleLoader
            anchors.fill: parent
            function loadActiveStyle() {
                setSource(root.activeStyleUrl, { "lock": root });
            }
            Component.onCompleted: loadActiveStyle()
            Connections {
                target: root
                function onActiveStyleUrlChanged() {
                    styleLoader.loadActiveStyle();
                }
            }
        }
    }
}
