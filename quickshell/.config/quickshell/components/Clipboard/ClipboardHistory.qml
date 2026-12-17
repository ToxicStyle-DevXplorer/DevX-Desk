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
    property bool animShown: false
    property real viewReveal: 1.0
    property int tabDir: 1

    // Системная палитра (из matugen colors.json для пресета "system")
    property color sysBgBase: "#11131A"
    property color sysBgCard: "#181B24"
    property color sysBgElevated: "#222634"
    property color sysAccent: "#CBA6F7"
    property color sysSecondary: "#89B4FA"
    property color sysText: "#CDD6F4"
    property color sysSubtext: "#9399B2"
    property color sysBorder: "#2E3244"

    readonly property var uiCfgKeys: [
        "stylePreset", "colorMode", "autoDarkFrom", "autoDarkTo", "accentMode", "customAccent", "dynamicColor",
        "radiusOverride", "opacityOverride", "fontScale", "density", "iconStyle", "selStyle",
        "fontOverride", "winScale", "solidSurfaces",
        "animProfile", "animSpeed", "overshootMul", "reduceMotion", "animWindow", "animTabs", "animHover", "tabAnimOverride", "perfMode"
    ]

    readonly property var stylePresets: [
        { id: "system",   name: "DevX System",  accent: "",        r: 1.0,  op: 0.92, card: 1.0,  font: "sans-serif",             icon: "circle",   sel: "tint",      anim: "oneui",   border: 1, title: 24, dyn: false, dark: { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }, light: { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" } },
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
        { id: "oneui",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 1.15, tab: "slideUp", openScale: 0.92, openY: 0 },
        { id: "m3",      mul: 1.15, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.7,  tab: "slideX",  openScale: 0.86, openY: 0 },
        { id: "coloros", mul: 1.2,  std: Easing.OutQuint, emph: Easing.OutBack,  ov: 0.9,  tab: "zoom",    openScale: 0.88, openY: 0 },
        { id: "hyperos", mul: 0.95, std: Easing.OutExpo,  emph: Easing.OutBack,  ov: 1.0,  tab: "slideUp", openScale: 0.90, openY: 0 },
        { id: "ios",     mul: 1.1,  std: Easing.OutQuart, emph: Easing.OutBack,  ov: 1.3,  tab: "slideX",  openScale: 0.96, openY: 40 },
        { id: "fluent",  mul: 0.8,  std: Easing.OutQuart, emph: Easing.OutCubic, ov: 0.0,  tab: "slideUp", openScale: 0.98, openY: 24 },
        { id: "macos",   mul: 1.0,  std: Easing.OutCubic, emph: Easing.OutBack,  ov: 0.6,  tab: "fade",    openScale: 0.97, openY: 0 },
        { id: "gnome",   mul: 0.9,  std: Easing.OutCubic, emph: Easing.OutCubic, ov: 0.0,  tab: "slideX",  openScale: 0.95, openY: 0 },
        { id: "kde",     mul: 0.85, std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 0.96, openY: 0 },
        { id: "playful", mul: 1.3,  std: Easing.OutBack,  emph: Easing.OutBack,  ov: 2.4,  tab: "zoom",    openScale: 0.70, openY: 0 },
        { id: "minimal", mul: 0.6,  std: Easing.OutQuad,  emph: Easing.OutQuad,  ov: 0.0,  tab: "fade",    openScale: 1.0,  openY: 0 },
        { id: "off",     mul: 0.0,  std: Easing.Linear,   emph: Easing.Linear,   ov: 0.0,  tab: "none",    openScale: 1.0,  openY: 0 }
    ]

    readonly property var sty: findById(stylePresets, stylePreset, 1)
    readonly property var mot: findById(animProfiles, reduceMotion ? "minimal" : (animProfile === "auto" ? sty.anim : animProfile), 0)
    readonly property int nowHour: new Date(nowMs).getHours()
    readonly property bool isDark: colorMode === "dark" || (colorMode === "auto" && inRange(nowHour, autoDarkFrom, autoDarkTo))
    readonly property color baseAccent: (accentMode === "system" || (accentMode === "preset" && sty.id === "system")) ? sysAccent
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
        if (sty.id === "system" && isDark) return { bg: sysBgBase, surface: sysBgCard, text: sysText, dim: sysSubtext };
        return isDark ? (sty.dark || { bg: "#0f1014", surface: "#17181e", text: "#f2f2f5", dim: "#8e8e9a" }) : (sty.light || { bg: "#f6f4ef", surface: "#fcfbf9", text: "#18181b", dim: "#686873" });
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: pal.surface
    readonly property color cBgElevated: Qt.lighter(pal.surface, isDark ? 1.18 : 0.96)
    readonly property color cAccent: accent
    readonly property color cSecondary: sty.id === "system" ? sysSecondary : "#38BDF8"
    readonly property color cText: pal.text
    readonly property color cSubtext: pal.dim
    readonly property color cBorder: Qt.alpha(pal.text, 0.14)
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"
    readonly property color cGold: "#F59E0B"
    readonly property color cCyan: "#00F0FF"
    readonly property color cCrimson: "#FF0055"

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
    readonly property string tabAnim: (!animTabs || durMul === 0) ? "none" : (tabAnimOverride !== "auto" ? tabAnimOverride : mot.tab)
    readonly property bool hoverFx: animHover && !perfMode && durMul > 0

    // Предохранитель тяжёлых эффектов NLE Deck
    readonly property bool fxHeavy: !perfMode && !reduceMotion && durMul > 0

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
    function glass(c, alpha) {
        return Qt.alpha(c, Math.max(0, Math.min(1, alpha * sty.card)));
    }
    function r(n) { return Math.max(0, Math.round(n * rMul)); }
    function fs(n) { return Math.max(8, Math.round(n * fontScale)); }
    function dur(ms) { return Math.round(ms * durMul); }
    function applyUiCfg(d) {
        if (!d) return;
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i];
            if (d[k] !== undefined && d[k] !== null) root[k] = d[k];
        }
    }
    function pad2(n) {
        const v = Math.max(0, Math.floor(n));
        return v < 10 ? "0" + v : "" + v;
    }

    // =====================================================================
    // ===  NLE MOTION ENGINE — АНИМАЦИИ МОНТАЖНОГО СТОЛА + AE WHIP-CUT    ===
    // =====================================================================
    property int navDir: 1
    property int prevSelectedIndex: 0
    property real whipProgress: 1.0
    property real snapPulse: 1.0
    property real wipeProgress: 1.0

    property real eqEnergy: 0.0
    property int eqSeed: 0
    property real velocityStretch: 0.0
    property real razorSliceProgress: 0.0
    property real chromaticSplit: 0.0
    property real impactFlash: 0.0
    property real ocrScanPos: 0.0
    property real ocrCompleteDiamond: 0.0
    property real keyframeDropScale: 1.0
    property real keyframeDropY: 0.0
    property string keyframeDropId: ""
    property string deletingItemId: ""
    property real deleteCollapseProgress: 0.0
    property bool exporting: false
    property real exportSlamProgress: 0.0
    property string lastHotkey: ""

    // 1. Directional Whip-Cut в 16:9 мониторе
    NumberAnimation {
        id: whipCutAnim
        target: root
        property: "whipProgress"
        from: 0.0
        to: 1.0
        duration: 135
        easing.type: Easing.OutExpo
    }

    // 2. Микро-хроматический сдвиг на каждом стыке клипов
    SequentialAnimation {
        id: microChromaAnim
        NumberAnimation {
            target: root
            property: "chromaticSplit"
            from: 0.0
            to: 2.4
            duration: 24
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "chromaticSplit"
            to: 0.0
            duration: 70
            easing.type: Easing.OutExpo
        }
    }

    // 3. Магнитный щелчок центрального плейхеда и уголков видоискателя
    NumberAnimation {
        id: snapPulseAnim
        target: root
        property: "snapPulse"
        from: 1.28
        to: 1.0
        duration: 190
        easing.type: Easing.OutBack
        easing.overshoot: 1.6
    }

    // 4. After Effects Linear Wipe при трансформации текста и завершении OCR
    NumberAnimation {
        id: linearWipeAnim
        target: root
        property: "wipeProgress"
        from: 0.0
        to: 1.0
        duration: 185
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: viewRevealAnim
        target: root
        property: "viewReveal"
        from: 0.0
        to: 1.0
        duration: root.dur(240)
        easing.type: root.easeStd
    }

    NumberAnimation {
        id: eqDecayAnim
        target: root
        property: "eqEnergy"
        from: 1.0
        to: 0.0
        duration: 260
        easing.type: Easing.OutQuad
    }

    NumberAnimation {
        id: velocityDecayAnim
        target: root
        property: "velocityStretch"
        to: 0.0
        duration: 200
        easing.type: Easing.OutBack
        easing.overshoot: 1.2
    }

    ParallelAnimation {
        id: razorSliceAnim
        NumberAnimation {
            target: root
            property: "razorSliceProgress"
            from: 0.0
            to: 1.0
            duration: 180
            easing.type: Easing.OutExpo
        }
        SequentialAnimation {
            NumberAnimation {
                target: root
                property: "chromaticSplit"
                from: 0.0
                to: 3.5
                duration: 30
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: root
                property: "chromaticSplit"
                to: 0.0
                duration: 75
                easing.type: Easing.OutExpo
            }
        }
    }

    NumberAnimation {
        id: impactFlashAnim
        target: root
        property: "impactFlash"
        from: 0.22
        to: 0.0
        duration: 65
        easing.type: Easing.OutQuad
    }

    SequentialAnimation {
        id: ocrScannerLoop
        running: root.ocrRunning && root.fxHeavy
        loops: Animation.Infinite
        NumberAnimation {
            target: root
            property: "ocrScanPos"
            from: 0.0
            to: 1.0
            duration: 850
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: root
            property: "ocrScanPos"
            from: 1.0
            to: 0.0
            duration: 850
            easing.type: Easing.InOutSine
        }
    }

    NumberAnimation {
        id: ocrDiamondDropAnim
        target: root
        property: "ocrCompleteDiamond"
        from: 1.8
        to: 1.0
        duration: 280
        easing.type: Easing.OutBack
        easing.overshoot: 1.8
    }

    ParallelAnimation {
        id: keyframeDropAnim
        NumberAnimation {
            target: root
            property: "keyframeDropScale"
            from: 1.7
            to: 1.0
            duration: 260
            easing.type: Easing.OutBack
            easing.overshoot: 1.9
        }
        NumberAnimation {
            target: root
            property: "keyframeDropY"
            from: -16
            to: 0
            duration: 260
            easing.type: Easing.OutBack
            easing.overshoot: 1.6
        }
    }

    SequentialAnimation {
        id: rippleDeleteAnim
        property string targetId: ""
        NumberAnimation {
            target: root
            property: "deleteCollapseProgress"
            from: 0.0
            to: 1.0
            duration: 165
            easing.type: Easing.OutExpo
        }
        ScriptAction {
            script: {
                const delId = rippleDeleteAnim.targetId;
                root.deletingItemId = "";
                root.deleteCollapseProgress = 0.0;
                if (delId !== "") {
                    Quickshell.execDetached(["python3", root.compDir + "/clip_daemon.py", "--delete", delId]);
                    reloadTimer.restart();
                }
            }
        }
    }

    SequentialAnimation {
        id: beatDropExportAnim
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "exportSlamProgress"
                from: 0.0
                to: 1.0
                duration: 220
                easing.type: Easing.OutExpo
            }
            NumberAnimation {
                target: root
                property: "impactFlash"
                from: 0.28
                to: 0.0
                duration: 65
                easing.type: Easing.OutQuad
            }
        }
        PauseAnimation { duration: 160 }
        ScriptAction { script: Qt.quit() }
    }

    Timer {
        id: hotkeyFlashTimer
        interval: 220
        onTriggered: root.lastHotkey = ""
    }

    function triggerHotkeyFlash(tag) {
        lastHotkey = tag;
        hotkeyFlashTimer.restart();
    }

    function triggerWhipCut() {
        if (!fxHeavy) {
            whipProgress = 1.0;
            snapPulse = 1.0;
            return;
        }
        whipProgress = 0.0;
        whipCutAnim.restart();
        snapPulse = 1.28;
        snapPulseAnim.restart();
        if (!razorSliceAnim.running) {
            microChromaAnim.restart();
        }
    }

    function triggerLinearWipe() {
        if (!fxHeavy) {
            wipeProgress = 1.0;
            return;
        }
        wipeProgress = 0.0;
        linearWipeAnim.restart();
    }

    function triggerEqPulse() {
        if (!fxHeavy) {
            eqEnergy = 0.0;
            return;
        }
        eqSeed = (eqSeed + 1) % 16;
        eqEnergy = 1.0;
        eqDecayAnim.restart();
    }

    function addVelocityImpulse(amount) {
        if (!fxHeavy) return;
        velocityStretch = Math.min(1.0, velocityStretch * 0.45 + Math.abs(amount));
        velocityDecayAnim.restart();
    }

    function triggerRazorSlice() {
        if (!fxHeavy) return;
        razorSliceAnim.restart();
    }

    function triggerViewReveal(dir) {
        if (root.tabAnim === "none" && !fxHeavy) {
            root.viewReveal = 1.0;
            return;
        }
        root.tabDir = dir || 1;
        root.viewReveal = 0.0;
        viewRevealAnim.restart();
    }

    function finishWithExportSlam() {
        if (exporting) return;
        exporting = true;
        if (fxHeavy) {
            chromaticSplit = 3.5;
            beatDropExportAnim.restart();
        } else {
            Qt.quit();
        }
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ И ЛОГИКА БУФЕРА ОБМЕНА                             ===
    // =====================================================================
    property var allItems: []
    property string searchQuery: ""
    property int activeTab: 0 // 0: main, 1: pin | 2: text, 3: img, 4: ocr
    property int selectedIndex: 0
    property string viewMode: "timeline" // "timeline" | "dopesheet" | "mediabin"
    property real clipZoom: 1.0

    // Состояние OCR для изображений
    property string activeOcrMode: "text" // "text" | "latex"
    property string ocrDraftText: ""
    property string ocrEngineLabel: ""
    property bool ocrRunning: false
    property string ocrForItemId: ""

    // Буфер редактирования и быстрых 1-клик трансформаций текста
    property string textDraft: ""
    property string textForItemId: ""

    // 2-шаговое подтверждение очистки
    property bool confirmClearPending: false
    Timer {
        id: confirmClearTimer
        interval: 2500
        onTriggered: root.confirmClearPending = false
    }

    readonly property var tabNames: ["main", "pin", "text", "img", "ocr"]
    readonly property var leftTabs: [0, 1]
    readonly property var rightTabs: [2, 3, 4]

    readonly property string clipDir: Quickshell.env("HOME") + "/.local/share/quickshell/clipboard"
    readonly property string compDir: Quickshell.env("HOME") + "/.config/quickshell/components/Clipboard"

    readonly property string normQuery: searchQuery.trim().toLowerCase().replace(/ё/g, "е")

    // Живые счётчики для вкладок медиа-пула и заголовков дорожек
    readonly property var poolCounts: {
        let total = allItems.length;
        let pin = 0, txt = 0, img = 0, ocr = 0;
        for (let i = 0; i < allItems.length; i++) {
            const it = allItems[i];
            if (it.pinned) pin++;
            if (it.type === "image") {
                img++;
                if ((it.ocrText || "") !== "" || (it.ocrLatex || "") !== "") ocr++;
            } else {
                txt++;
                if (it.type === "ocr") ocr++;
            }
        }
        return [total, pin, txt, img, ocr];
    }

    // Фильтрация с поддержкой префиксов #pin, #img, #ocr, #url
    readonly property var filteredItems: {
        if (activeTab === 0 && normQuery === "") return allItems;

        let reqPin = (activeTab === 1);
        let reqType = "";
        if (activeTab === 2) reqType = "text";
        else if (activeTab === 3) reqType = "image";
        else if (activeTab === 4) reqType = "ocr";
        let reqUrl = false;

        let tokens = [];
        if (normQuery !== "") {
            const rawTokens = normQuery.split(/\s+/);
            for (let t = 0; t < rawTokens.length; t++) {
                const tok = rawTokens[t];
                if (tok === "#pin") reqPin = true;
                else if (tok === "#img" || tok === "#image") reqType = "image";
                else if (tok === "#ocr" || tok === "#tex") reqType = "ocr";
                else if (tok === "#url" || tok === "#link") reqUrl = true;
                else if (tok !== "") tokens.push(tok);
            }
        }

        let out = [];
        for (let i = 0; i < allItems.length; i++) {
            const it = allItems[i];
            if (reqPin && !it.pinned) continue;
            if (reqType === "text" && it.type !== "text" && it.type !== "ocr") continue;
            if (reqType === "image" && it.type !== "image") continue;
            if (reqType === "ocr") {
                const hasImageOcr = (it.type === "image") && ((it.ocrText || "") !== "" || (it.ocrLatex || "") !== "");
                if (it.type !== "ocr" && !hasImageOcr) continue;
            }
            if (reqUrl) {
                const isUrl = (it.subtype === "url") || /^https?:\/\//i.test((it.content || "").trim());
                if (!isUrl) continue;
            }

            if (tokens.length > 0) {
                const hay = ((it.content || "") + " " + (it.ocrText || "") + " " + (it.ocrLatex || "") + " " + (it.subtype || "")).toLowerCase().replace(/ё/g, "е");
                let matchedAll = true;
                for (let k = 0; k < tokens.length; k++) {
                    if (hay.indexOf(tokens[k]) === -1) {
                        matchedAll = false;
                        break;
                    }
                }
                if (!matchedAll) continue;
            }
            out.push(it);
        }
        return out;
    }

    readonly property var curItem: (filteredItems.length > 0 && selectedIndex >= 0 && selectedIndex < filteredItems.length)
                                   ? filteredItems[selectedIndex]
                                   : null

    // Живой таймкод NLE (TC 00:MM:SS:FF)
    readonly property string liveTimecode: {
        const totalFrames = selectedIndex * 18;
        const fps = 24;
        const ff = totalFrames % fps;
        const totalSec = Math.floor(totalFrames / fps);
        const ss = totalSec % 60;
        const mm = Math.floor(totalSec / 60) % 60;
        return "TC 00:" + pad2(mm) + ":" + pad2(ss) + ":" + pad2(ff);
    }

    onSearchQueryChanged: {
        prevSelectedIndex = 0;
        selectedIndex = 0;
        syncInspectorForCurrent();
        triggerEqPulse();
        triggerWhipCut();
    }

    onActiveTabChanged: {
        prevSelectedIndex = 0;
        selectedIndex = 0;
        syncInspectorForCurrent();
        triggerViewReveal(1);
        triggerRazorSlice();
        triggerEqPulse();
        triggerWhipCut();
    }

    onSelectedIndexChanged: {
        navDir = (selectedIndex >= prevSelectedIndex) ? 1 : -1;
        prevSelectedIndex = selectedIndex;
        wipeProgress = 1.0;

        if (viewMode === "timeline" && timelineLoader.item && timelineLoader.item.listRef && filteredItems.length > 0) {
            if (timelineLoader.item.listRef.currentIndex !== selectedIndex) {
                timelineLoader.item.listRef.currentIndex = selectedIndex;
            }
        } else if (viewMode === "dopesheet" && dopesheetLoader.item && dopesheetLoader.item.listRef && filteredItems.length > 0) {
            dopesheetLoader.item.listRef.positionViewAtIndex(selectedIndex, ListView.Contain);
        } else if (viewMode === "mediabin" && mediabinLoader.item && mediabinLoader.item.gridRef && filteredItems.length > 0) {
            mediabinLoader.item.gridRef.positionViewAtIndex(selectedIndex, GridView.Contain);
        }
        syncInspectorForCurrent();
        triggerEqPulse();
        triggerWhipCut();
    }

    onCurItemChanged: {
        syncInspectorForCurrent();
    }

    function syncInspectorForCurrent() {
        if (!curItem) {
            ocrForItemId = "";
            ocrDraftText = "";
            ocrEngineLabel = "";
            textForItemId = "";
            textDraft = "";
            return;
        }
        if (curItem.type === "image") {
            textForItemId = "";
            textDraft = "";
            if (ocrForItemId !== curItem.id) {
                ocrForItemId = curItem.id;
                ocrCompleteDiamond = 0.0;
                if ((curItem.ocrLatex || "") !== "" && (curItem.ocrText || "") === "") {
                    activeOcrMode = "latex";
                    ocrDraftText = curItem.ocrLatex;
                    ocrEngineLabel = "CACHED LATEX";
                } else if ((curItem.ocrText || "") !== "") {
                    activeOcrMode = "text";
                    ocrDraftText = curItem.ocrText;
                    ocrEngineLabel = "CACHED TEXT";
                } else {
                    ocrDraftText = "";
                    ocrEngineLabel = "";
                }
            }
        } else {
            ocrForItemId = "";
            ocrDraftText = "";
            ocrEngineLabel = "";
            if (textForItemId !== curItem.id) {
                textForItemId = curItem.id;
                textDraft = curItem.content || "";
            }
        }
    }

    // Быстрые 1-клик трансформации текста в Инспекторе + AE Linear Wipe
    function applyTextTransform(kind) {
        if (!curItem || curItem.type === "image") return;
        let s = textDraft;
        if (kind === "trim") {
            s = s.trim().replace(/\n\s*\n+/g, "\n");
        } else if (kind === "oneline") {
            s = s.replace(/\s*\n+\s*/g, " ").replace(/[ \t]{2,}/g, " ").trim();
        } else if (kind === "case") {
            if (/[a-zа-яё]/.test(s)) s = s.toUpperCase();
            else s = s.toLowerCase();
        } else if (kind === "tex") {
            const trimmed = s.trim();
            if (trimmed.startsWith("$$") && trimmed.endsWith("$$") && trimmed.length >= 4) {
                s = trimmed.slice(2, -2).trim();
            } else {
                s = "$$\n" + trimmed + "\n$$";
            }
        }
        textDraft = s;
        triggerEqPulse();
        triggerLinearWipe();
    }

    Component.onCompleted: {
        uiCfgFile.reload();
        stateFile.reload();
        colorsFile.reload();
        historyFile.reload();
        captureNowProc.running = true;
        Qt.callLater(() => {
            root.animShown = true;
            root.triggerEqPulse();
        });
    }

    function setViewMode(mode) {
        if (mode !== "timeline" && mode !== "dopesheet" && mode !== "mediabin") return;
        if (root.viewMode !== mode) {
            root.viewMode = mode;
            triggerViewReveal(1);
            triggerRazorSlice();
        }
        const payload = JSON.stringify({ viewMode: mode });
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "sh", stateFile.path, payload
        ]);
    }

    function cycleViewMode() {
        if (viewMode === "timeline") setViewMode("dopesheet");
        else if (viewMode === "dopesheet") setViewMode("mediabin");
        else setViewMode("timeline");
    }

    function adjustClipZoom(delta) {
        clipZoom = Math.max(0.7, Math.min(1.5, Math.round((clipZoom + delta) * 10) / 10));
    }

    function moveSelection(delta) {
        if (filteredItems.length === 0) return;
        addVelocityImpulse(Math.min(1.0, Math.abs(delta) * 0.45));
        selectedIndex = Math.max(0, Math.min(filteredItems.length - 1, selectedIndex + delta));
    }

    function jumpToBoundary(toEnd) {
        if (filteredItems.length === 0) return;
        addVelocityImpulse(0.95);
        selectedIndex = toEnd ? (filteredItems.length - 1) : 0;
    }

    function runOcr(mode) {
        if (!curItem || curItem.type !== "image" || !curItem.imagePath) return;
        activeOcrMode = mode;
        ocrForItemId = curItem.id;
        ocrRunning = true;
        ocrCompleteDiamond = 0.0;
        ocrEngineLabel = mode === "latex" ? "SCANNING LATEX..." : "SCANNING TEXT...";
        ocrProc.command = [
            "python3", compDir + "/ocr_helper.py",
            "--image", curItem.imagePath,
            "--mode", mode,
            "--id", curItem.id
        ];
        ocrProc.running = true;
    }

    function copyAndSaveOcr() {
        if (!curItem || curItem.type !== "image") return;
        const txt = ocrDraftText.trim();
        if (txt === "") return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        Quickshell.execDetached([
            "python3", compDir + "/clip_daemon.py",
            "--save-ocr", activeOcrMode, txt, curItem.id
        ]);
        finishWithExportSlam();
    }

    function activateCurrentItem(forceRawImage) {
        if (!curItem || exporting) return;
        if (curItem.type === "image") {
            if (!forceRawImage && ocrDraftText.trim() !== "") {
                copyAndSaveOcr();
                return;
            }
            if (curItem.imagePath) {
                Quickshell.execDetached([
                    "sh", "-c",
                    "wl-copy --type image/png < \"$1\"",
                    "sh", curItem.imagePath
                ]);
            }
            finishWithExportSlam();
            return;
        }
        const finalTxt = textDraft !== "" ? textDraft : (curItem.content || "");
        Quickshell.execDetached(["wl-copy", "--", finalTxt]);
        finishWithExportSlam();
    }

    function togglePinItem(item) {
        if (!item) return;
        if (fxHeavy) {
            keyframeDropId = item.id;
            keyframeDropAnim.restart();
        }
        Quickshell.execDetached(["python3", compDir + "/clip_daemon.py", "--pin", item.id]);
        reloadTimer.restart();
    }

    function deleteHistoryItem(item) {
        if (!item) return;
        if (fxHeavy && deletingItemId === "") {
            deletingItemId = item.id;
            rippleDeleteAnim.targetId = item.id;
            rippleDeleteAnim.restart();
        } else {
            Quickshell.execDetached(["python3", compDir + "/clip_daemon.py", "--delete", item.id]);
            reloadTimer.restart();
        }
    }

    function requestClearUnpinned() {
        if (!confirmClearPending) {
            confirmClearPending = true;
            confirmClearTimer.restart();
            return;
        }
        confirmClearPending = false;
        confirmClearTimer.stop();
        Quickshell.execDetached(["python3", compDir + "/clip_daemon.py", "--clear"]);
        reloadTimer.restart();
    }

    Timer {
        id: reloadTimer
        interval: 110
        onTriggered: historyFile.reload()
    }

    Process {
        id: captureNowProc
        command: ["python3", root.compDir + "/clip_daemon.py", "--capture-now"]
        onExited: historyFile.reload()
    }

    Process {
        id: ocrProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.ocrRunning = false;
                try {
                    const res = JSON.parse(text.trim() || "{}");
                    root.ocrDraftText = res.result || "";
                    root.ocrEngineLabel = (res.engine || "OCR").toUpperCase();
                    if (root.fxHeavy && root.ocrDraftText !== "") {
                        ocrDiamondDropAnim.restart();
                        root.triggerLinearWipe();
                    } else if (root.ocrDraftText !== "") {
                        root.ocrCompleteDiamond = 1.0;
                    }
                    historyFile.reload();
                } catch (e) {
                    root.ocrEngineLabel = "OCR ERROR";
                }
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

    FileView {
        id: stateFile
        path: root.compDir + "/clipboard_state.json"
        onLoaded: {
            try {
                const d = JSON.parse(text().trim() || "{}");
                if (d.viewMode === "timeline" || d.viewMode === "dopesheet" || d.viewMode === "mediabin") {
                    root.viewMode = d.viewMode;
                } else if (d.viewMode === "split") {
                    root.viewMode = "timeline";
                } else if (d.viewMode === "accordion") {
                    root.viewMode = "dopesheet";
                } else if (d.viewMode === "masonry") {
                    root.viewMode = "mediabin";
                }
            } catch (e) {}
        }
    }

    FileView {
        id: historyFile
        path: root.clipDir + "/history.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text().trim() || "[]");
                root.allItems = Array.isArray(d) ? d : [];
                if (root.selectedIndex >= root.filteredItems.length) {
                    root.selectedIndex = Math.max(0, root.filteredItems.length - 1);
                }
                root.syncInspectorForCurrent();
            } catch (e) {
                root.allItems = [];
            }
        }
    }

    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text().trim() || "{}");
                const c = d.colors || d;
                if (c.surface || c.bgBase || c.background) root.sysBgBase = c.surface || c.bgBase || c.background;
                if (c.surface_container || c.bgCard) root.sysBgCard = c.surface_container || c.bgCard;
                if (c.surface_container_high || c.bgElevated) root.sysBgElevated = c.surface_container_high || c.bgElevated;
                if (c.primary || c.accentPrimary) root.sysAccent = c.primary || c.accentPrimary;
                if (c.tertiary || c.secondary) root.sysSecondary = c.tertiary || c.secondary;
                if (c.on_surface || c.textPrimary) root.sysText = c.on_surface || c.textPrimary;
                if (c.on_surface_variant || c.textSecondary) root.sysSubtext = c.on_surface_variant || c.textSecondary;
                if (c.outline_variant || c.borderDefault) root.sysBorder = c.outline_variant || c.borderDefault;
            } catch (e) {}
        }
    }

    PanelWindow {
        id: clipWin
        visible: true
        WlrLayershell.namespace: "quickshell-clipboard"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: Qt.alpha(root.cBgBase, root.solid ? 0.96 : 0.88)

        MouseArea {
            anchors.fill: parent
            onClicked: Qt.quit()
        }

        FocusScope {
            id: mainScope
            anchors.fill: parent
            focus: true
            Component.onCompleted: searchInput.forceActiveFocus()

            // Контейнер монтажного стола NLE Deck (фиксированный эталонный холст + пропорциональный fitScale)
            Rectangle {
                id: nleDeckFrame
                readonly property real designW: 1340
                readonly property real designH: 820
                readonly property real fitScale: Math.max(0.42, Math.min((parent.width - 32) / designW, (parent.height - 32) / designH, root.winScale))
                anchors.centerIn: parent
                width: designW
                height: designH
                radius: root.r(24)
                color: Qt.alpha(root.cBgBase, root.solid ? 0.98 : 0.90)
                border.width: 1
                border.color: root.cBorder
                clip: true

                opacity: (!root.animWindow || !root.fxHeavy || root.animShown) ? 1.0 : 0.0
                scale: ((!root.animWindow || !root.fxHeavy || root.animShown) ? 1.0 : 0.96) * fitScale
                transformOrigin: Item.Center
                Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }

                // Поглощаем фоновые клики внутри монтажного стола
                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(14 * root.densK)
                    spacing: Math.round(12 * root.densK)

                    // =========================================================
                    // ЗОНА А — ВЕРХНИЙ TRANSPORT BAR (height: 46px)
                    // =========================================================
                    Rectangle {
                        id: transportBar
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46
                        radius: root.r(16)
                        color: Qt.alpha(root.cBgCard, 0.94)
                        border.width: 1
                        border.color: root.cBorder

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 10

                            // СЛЕВА: MAIN и PIN со скользящей пружинной подложкой + счётчики
                            Item {
                                Layout.preferredWidth: leftTabRow.implicitWidth
                                Layout.preferredHeight: 32

                                Rectangle {
                                    readonly property Item targetItem: leftTabRepeater.count > 0
                                                                       ? leftTabRepeater.itemAt(Math.min(1, Math.max(0, root.activeTab)))
                                                                       : null
                                    visible: root.activeTab <= 1 && targetItem !== null
                                    x: targetItem ? Math.round(targetItem.x) : 0
                                    y: 0
                                    width: targetItem ? Math.round(targetItem.width) : 0
                                    height: 32
                                    radius: root.r(12)
                                    color: root.cAccent

                                    Behavior on x {
                                        enabled: root.fxHeavy && root.activeTab <= 1
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                    Behavior on width {
                                        enabled: root.fxHeavy && root.activeTab <= 1
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                }

                                Row {
                                    id: leftTabRow
                                    spacing: 4
                                    Repeater {
                                        id: leftTabRepeater
                                        model: root.leftTabs
                                        Item {
                                            required property int modelData
                                            readonly property int tabIdx: modelData
                                            readonly property bool active: root.activeTab === tabIdx
                                            width: Math.round(lChipTxt.implicitWidth + 18)
                                            height: 32
                                            scale: lChipM.pressed ? 0.95 : 1.0

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: root.r(12)
                                                color: parent.active
                                                       ? (root.fxHeavy ? "transparent" : root.cAccent)
                                                       : (lChipM.containsMouse ? Qt.alpha(root.cText, 0.08) : "transparent")
                                                border.width: parent.active ? 0 : 1
                                                border.color: parent.active ? "transparent" : (lChipM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.6))
                                            }

                                            Text {
                                                id: lChipTxt
                                                anchors.centerIn: parent
                                                text: root.tabNames[parent.tabIdx].toUpperCase() + " · " + root.pad2(root.poolCounts[parent.tabIdx])
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: true
                                                color: parent.active ? root.onAccent : (lChipM.containsMouse ? root.cText : root.cSubtext)
                                            }

                                            MouseArea {
                                                id: lChipM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.activeTab = parent.tabIdx;
                                                    searchInput.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // ПО ЦЕНТРУ: КАПСУЛА ПОИСКА + 10-ПОЛОСНЫЙ ЭКВАЛАЙЗЕР + ТАЙМКОД
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                radius: root.r(12)
                                color: Qt.alpha(root.cBgBase, 0.82)
                                border.width: 1
                                border.color: searchInput.activeFocus ? Qt.alpha(root.cAccent, 0.7) : root.cBorder

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Text {
                                        text: "\uf002"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(13)
                                        color: searchInput.activeFocus ? root.cAccent : root.cSubtext
                                    }

                                    TextInput {
                                        id: searchInput
                                        Layout.fillWidth: true
                                        focus: true
                                        text: root.searchQuery
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(13)
                                        color: root.cText
                                        clip: true
                                        onTextChanged: root.searchQuery = text

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "Search pool or #pin #img #ocr #url..."
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(12)
                                            color: root.cSubtext
                                            opacity: 0.75
                                            visible: searchInput.text === ""
                                        }

                                        Keys.onPressed: {
                                            if (event.key === Qt.Key_Escape) {
                                                root.triggerHotkeyFlash("esc close");
                                                if (root.searchQuery !== "") {
                                                    root.searchQuery = "";
                                                    root.triggerEqPulse();
                                                } else {
                                                    Qt.quit();
                                                }
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                                                root.triggerHotkeyFlash("alt+v mode");
                                                root.cycleViewMode();
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_T) {
                                                root.triggerHotkeyFlash("alt+t/m ocr");
                                                root.runOcr("text");
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_M) {
                                                root.triggerHotkeyFlash("alt+t/m ocr");
                                                root.runOcr("latex");
                                                event.accepted = true;
                                            } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_P) {
                                                root.triggerHotkeyFlash("alt+p pin");
                                                if (root.curItem) root.togglePinItem(root.curItem);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Delete) {
                                                root.triggerHotkeyFlash("del ripple");
                                                if (root.curItem) root.deleteHistoryItem(root.curItem);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                                const forceImg = Boolean(event.modifiers & Qt.ControlModifier);
                                                root.triggerHotkeyFlash(forceImg ? "ctrl+↵ png" : "↵ copy");
                                                root.activateCurrentItem(forceImg);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Tab) {
                                                root.triggerHotkeyFlash("tab filter");
                                                root.activeTab = (root.activeTab + 1) % root.tabNames.length;
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Backtab) {
                                                root.triggerHotkeyFlash("tab filter");
                                                root.activeTab = (root.activeTab + root.tabNames.length - 1) % root.tabNames.length;
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Home && (searchInput.text === "" || (event.modifiers & Qt.ControlModifier))) {
                                                root.triggerHotkeyFlash("home/end");
                                                root.jumpToBoundary(false);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_End && (searchInput.text === "" || (event.modifiers & Qt.ControlModifier))) {
                                                root.triggerHotkeyFlash("home/end");
                                                root.jumpToBoundary(true);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Left) {
                                                if (searchInput.text === "" || searchInput.cursorPosition === 0 || (event.modifiers & Qt.ControlModifier)) {
                                                    root.triggerHotkeyFlash("←→ scrub");
                                                    root.moveSelection(-1);
                                                    event.accepted = true;
                                                }
                                            } else if (event.key === Qt.Key_Right) {
                                                if (searchInput.text === "" || searchInput.cursorPosition === searchInput.length || (event.modifiers & Qt.ControlModifier)) {
                                                    root.triggerHotkeyFlash("←→ scrub");
                                                    root.moveSelection(1);
                                                    event.accepted = true;
                                                }
                                            } else if (event.key === Qt.Key_Up) {
                                                root.triggerHotkeyFlash("←→ scrub");
                                                root.moveSelection(root.viewMode === "mediabin" ? -2 : -1);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_Down) {
                                                root.triggerHotkeyFlash("←→ scrub");
                                                root.moveSelection(root.viewMode === "mediabin" ? 2 : 1);
                                                event.accepted = true;
                                            }
                                        }
                                    }

                                    // Кнопка сброса поиска \uf00d
                                    Rectangle {
                                        visible: root.searchQuery !== ""
                                        width: 20
                                        height: 20
                                        radius: root.r(7)
                                        color: clrSearchM.containsMouse ? Qt.alpha(root.cAccent, 0.25) : Qt.alpha(root.cText, 0.08)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "\uf00d"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            color: clrSearchM.containsMouse ? root.cAccent : root.cSubtext
                                        }

                                        MouseArea {
                                            id: clrSearchM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.searchQuery = "";
                                                searchInput.forceActiveFocus();
                                            }
                                        }
                                    }

                                    // Разделитель перед эквалайзером
                                    Rectangle {
                                        width: 1
                                        height: 16
                                        color: root.cBorder
                                    }

                                    // Живой 10-полосный мини-эквалайзер
                                    Row {
                                        Layout.alignment: Qt.AlignVCenter
                                        height: 18
                                        spacing: 2

                                        Repeater {
                                            model: 10
                                            Item {
                                                required property int index
                                                width: 2.5
                                                height: 18

                                                readonly property var weights: [0.45, 0.85, 0.62, 1.0, 0.74, 0.92, 0.55, 0.88, 0.66, 0.48]
                                                readonly property real wVal: weights[(index + root.eqSeed) % 10]
                                                readonly property real barH: root.fxHeavy
                                                                           ? Math.round(3 + root.eqEnergy * 15 * wVal)
                                                                           : 3

                                                Rectangle {
                                                    anchors.bottom: parent.bottom
                                                    width: 2.5
                                                    height: parent.barH
                                                    radius: 1.25
                                                    color: (root.fxHeavy && root.eqEnergy > 0.1 && (parent.index === 3 || parent.index === 5))
                                                           ? root.cCyan
                                                           : root.cAccent
                                                }
                                            }
                                        }
                                    }

                                    // Живой счётчик таймкода TC 00:00:XX:XX
                                    Rectangle {
                                        width: Math.round(tcBadgeTxt.implicitWidth + 12)
                                        height: 22
                                        radius: root.r(7)
                                        color: Qt.alpha(root.cAccent, 0.14)
                                        border.width: 1
                                        border.color: Qt.alpha(root.cAccent, 0.4)

                                        Text {
                                            id: tcBadgeTxt
                                            anchors.centerIn: parent
                                            text: root.liveTimecode
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            font.bold: true
                                            color: root.cAccent
                                        }
                                    }
                                }
                            }

                            // СПРАВА: TEXT, IMG, OCR со скользящей подложкой + кнопка закрытия
                            Item {
                                Layout.preferredWidth: rightTabRow.implicitWidth
                                Layout.preferredHeight: 32

                                Rectangle {
                                    readonly property Item targetItem: rightTabRepeater.count > 0
                                                                       ? rightTabRepeater.itemAt(Math.min(2, Math.max(0, root.activeTab - 2)))
                                                                       : null
                                    visible: root.activeTab >= 2 && targetItem !== null
                                    x: targetItem ? Math.round(targetItem.x) : 0
                                    y: 0
                                    width: targetItem ? Math.round(targetItem.width) : 0
                                    height: 32
                                    radius: root.r(12)
                                    color: root.cAccent

                                    Behavior on x {
                                        enabled: root.fxHeavy && root.activeTab >= 2
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                    Behavior on width {
                                        enabled: root.fxHeavy && root.activeTab >= 2
                                        SpringAnimation { spring: 4.8; damping: 0.36; epsilon: 0.2 }
                                    }
                                }

                                Row {
                                    id: rightTabRow
                                    spacing: 4
                                    Repeater {
                                        id: rightTabRepeater
                                        model: root.rightTabs
                                        Item {
                                            required property int modelData
                                            readonly property int tabIdx: modelData
                                            readonly property bool active: root.activeTab === tabIdx
                                            width: Math.round(rChipTxt.implicitWidth + 16)
                                            height: 32
                                            scale: rChipM.pressed ? 0.95 : 1.0

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: root.r(12)
                                                color: parent.active
                                                       ? (root.fxHeavy ? "transparent" : root.cAccent)
                                                       : (rChipM.containsMouse ? Qt.alpha(root.cText, 0.08) : "transparent")
                                                border.width: parent.active ? 0 : 1
                                                border.color: parent.active ? "transparent" : (rChipM.containsMouse ? root.cAccent : Qt.alpha(root.cBorder, 0.6))
                                            }

                                            Text {
                                                id: rChipTxt
                                                anchors.centerIn: parent
                                                text: root.tabNames[parent.tabIdx].toUpperCase() + " · " + root.pad2(root.poolCounts[parent.tabIdx])
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: true
                                                color: parent.active ? root.onAccent : (rChipM.containsMouse ? root.cText : root.cSubtext)
                                            }

                                            MouseArea {
                                                id: rChipM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.activeTab = parent.tabIdx;
                                                    searchInput.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Кнопка закрытия деки \uf00d
                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: root.r(12)
                                color: closeDeckM.containsMouse ? Qt.alpha(root.cDanger, 0.22) : Qt.alpha(root.cBgBase, 0.72)
                                border.width: 1
                                border.color: closeDeckM.containsMouse ? root.cDanger : root.cBorder

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf00d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(12)
                                    color: closeDeckM.containsMouse ? root.cDanger : root.cSubtext
                                }

                                MouseArea {
                                    id: closeDeckM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Qt.quit()
                                }
                            }
                        }
                    }

                    // =========================================================
                    // ЗОНА Б — ВЕРХНЯЯ СЦЕНА (58% ВЫСОТЫ): 16:9 MONITOR + INSPECTOR
                    // =========================================================
                    RowLayout {
                        id: upperStage
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round((nleDeckFrame.height - 96) * 0.58)
                        spacing: 14

                        // -----------------------------------------------------
                        // 16:9 PREVIEW MONITOR (СЛЕВА / ПО ЦЕНТРУ)
                        // -----------------------------------------------------
                        Rectangle {
                            id: previewMonitorFrame
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: root.r(20)
                            color: Qt.alpha(root.cBgCard, 0.94)
                            border.width: 1
                            border.color: root.cBorder
                            clip: true

                            // Chromatic Split (Cyan / Crimson) на стыках Whip-Cut / Razor Slice / Export Slam
                            Rectangle {
                                visible: root.fxHeavy && root.chromaticSplit > 0.1
                                x: Math.round(-root.chromaticSplit)
                                y: 0
                                width: parent.width
                                height: parent.height
                                radius: parent.radius
                                color: "transparent"
                                border.width: 2
                                border.color: Qt.alpha(root.cCyan, 0.75)
                            }
                            Rectangle {
                                visible: root.fxHeavy && root.chromaticSplit > 0.1
                                x: Math.round(root.chromaticSplit)
                                y: 0
                                width: parent.width
                                height: parent.height
                                radius: parent.radius
                                color: "transparent"
                                border.width: 2
                                border.color: Qt.alpha(root.cCrimson, 0.75)
                            }

                            // Центрированный 16:9 экран монитора с безопасными зонами
                            Rectangle {
                                id: screen16x9
                                readonly property real availW: parent.width - 24
                                readonly property real availH: parent.height - 24
                                readonly property real fitW: Math.min(availW, Math.round(availH * 16.0 / 9.0))
                                readonly property real fitH: Math.round(fitW * 9.0 / 16.0)
                                readonly property int cornerKick: root.fxHeavy ? Math.round((root.snapPulse - 1.0) * 14) : 0

                                anchors.centerIn: parent
                                width: Math.max(260, Math.round(fitW))
                                height: Math.max(150, Math.round(fitH))
                                radius: root.r(14)
                                color: Qt.alpha(root.cBgBase, 0.95)
                                border.width: 1
                                border.color: Qt.alpha(root.cAccent, 0.35)
                                clip: true
                                scale: 1.0 + root.exportSlamProgress * 0.03

                                // Направляющая безопасной зоны (Action Safe 90%)
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.round(parent.width * 0.90)
                                    height: Math.round(parent.height * 0.88)
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Qt.alpha(root.cText, 0.07)
                                    visible: !root.perfMode
                                }

                                // Перекрестие видоискателя в центре
                                Item {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    opacity: 0.22
                                    visible: !root.perfMode
                                    Rectangle { anchors.centerIn: parent; width: 16; height: 1; color: root.cText }
                                    Rectangle { anchors.centerIn: parent; width: 1; height: 16; color: root.cText }
                                }

                                // 4 угловых маркера кадра (⌜ ⌝ ⌞ ⌟) с магнитным отскоком при привязке клипа
                                Rectangle { x: 8 - screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 12; height: 2; color: root.cAccent }
                                Rectangle { x: 8 - screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 2; height: 12; color: root.cAccent }
                                Rectangle { x: parent.width - 20 + screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 12; height: 2; color: root.cAccent }
                                Rectangle { x: parent.width - 10 + screen16x9.cornerKick; y: 8 - screen16x9.cornerKick; width: 2; height: 12; color: root.cAccent }
                                Rectangle { x: 8 - screen16x9.cornerKick; y: parent.height - 10 + screen16x9.cornerKick; width: 12; height: 2; color: root.cAccent }
                                Rectangle { x: 8 - screen16x9.cornerKick; y: parent.height - 20 + screen16x9.cornerKick; width: 2; height: 12; color: root.cAccent }
                                Rectangle { x: parent.width - 20 + screen16x9.cornerKick; y: parent.height - 10 + screen16x9.cornerKick; width: 12; height: 2; color: root.cAccent }
                                Rectangle { x: parent.width - 10 + screen16x9.cornerKick; y: parent.height - 20 + screen16x9.cornerKick; width: 2; height: 12; color: root.cAccent }

                                // Верхняя телеметрия монитора + кнопки PIN / DEL
                                RowLayout {
                                    id: monitorHudTop
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.topMargin: 14
                                    anchors.leftMargin: 18
                                    anchors.rightMargin: 18
                                    spacing: 8
                                    z: 20

                                    Rectangle {
                                        width: Math.round(monTagTxt.implicitWidth + 14)
                                        height: 22
                                        radius: root.r(8)
                                        color: Qt.alpha(root.cBgCard, 0.85)
                                        border.width: 1
                                        border.color: root.cBorder

                                        Text {
                                            id: monTagTxt
                                            anchors.centerIn: parent
                                            text: "MONITOR // 16:9"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: root.cAccent
                                        }
                                    }

                                    Rectangle {
                                        visible: root.curItem !== null
                                        width: Math.round(monSpecTxt.implicitWidth + 14)
                                        height: 22
                                        radius: root.r(8)
                                        color: Qt.alpha(root.cBgCard, 0.85)
                                        border.width: 1
                                        border.color: root.cBorder

                                        Text {
                                            id: monSpecTxt
                                            anchors.centerIn: parent
                                            text: {
                                                if (!root.curItem) return "";
                                                if (root.curItem.type === "image") {
                                                    const dim = root.curItem.width > 0 ? (root.curItem.width + "x" + root.curItem.height) : "RAW";
                                                    return "PNG " + dim + " // " + (root.curItem.timestamp || "");
                                                }
                                                const len = root.textDraft.length;
                                                const sub = (root.curItem.subtype || "TXT").toUpperCase().replace("OCR_", "");
                                                return sub + " // " + len + " CHARS // UTF-8";
                                            }
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            color: root.cSubtext
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        visible: root.filteredItems.length > 0
                                        text: "CLIP " + root.pad2(root.selectedIndex + 1) + " / " + root.pad2(root.filteredItems.length)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(10)
                                        font.bold: true
                                        color: root.cSubtext
                                    }

                                    // Кнопка-печать PIN (Alt+P)
                                    Rectangle {
                                        visible: root.curItem !== null
                                        width: Math.round(pinStampTxt.implicitWidth + 14)
                                        height: 24
                                        radius: root.r(8)
                                        readonly property bool isPinned: Boolean(root.curItem && root.curItem.pinned)
                                        color: isPinned ? Qt.alpha(root.cGold, 0.22) : (pinMonM.containsMouse ? Qt.alpha(root.cText, 0.1) : Qt.alpha(root.cBgCard, 0.85))
                                        border.width: 1
                                        border.color: isPinned ? root.cGold : root.cBorder

                                        Text {
                                            id: pinStampTxt
                                            anchors.centerIn: parent
                                            text: (parent.isPinned ? "◆ PINNED" : "◆ PIN (Alt+P)")
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: parent.isPinned ? root.cGold : root.cSubtext
                                        }

                                        MouseArea {
                                            id: pinMonM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.togglePinItem(root.curItem)
                                        }
                                    }

                                    // Кнопка-печать DEL (Del)
                                    Rectangle {
                                        visible: root.curItem !== null
                                        width: Math.round(delStampTxt.implicitWidth + 14)
                                        height: 24
                                        radius: root.r(8)
                                        color: delMonM.containsMouse ? Qt.alpha(root.cDanger, 0.22) : Qt.alpha(root.cBgCard, 0.85)
                                        border.width: 1
                                        border.color: delMonM.containsMouse ? root.cDanger : root.cBorder

                                        Text {
                                            id: delStampTxt
                                            anchors.centerIn: parent
                                            text: "\uf1f8 DEL"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: delMonM.containsMouse ? root.cDanger : root.cSubtext
                                        }

                                        MouseArea {
                                            id: delMonM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.deleteHistoryItem(root.curItem)
                                        }
                                    }
                                }

                                // СЦЕНА КОНТЕНТА С DIRECTIONAL WHIP-CUT ПЕРЕХОДОМ
                                Item {
                                    id: monitorMediaStage
                                    anchors.top: monitorHudTop.bottom
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.margins: 16

                                    readonly property real whipK: 1.0 - root.whipProgress
                                    scale: root.fxHeavy ? (1.0 + whipK * 0.055) : 1.0
                                    opacity: root.fxHeavy ? (0.45 + root.whipProgress * 0.55) : 1.0
                                    transform: Translate {
                                        x: root.fxHeavy ? Math.round(monitorMediaStage.whipK * 30 * root.navDir) : 0
                                    }

                                    // КОНТЕНТ МОНИТОРА: ИЗОБРАЖЕНИЕ + ЛАЗЕРНЫЙ СКАНЕР OCR
                                    Item {
                                        anchors.fill: parent
                                        visible: root.curItem !== null && root.curItem.type === "image"

                                        Image {
                                            id: monitorImagePreview
                                            anchors.fill: parent
                                            source: (root.curItem && root.curItem.type === "image" && root.curItem.imagePath)
                                                    ? ("file://" + root.curItem.imagePath)
                                                    : ""
                                            sourceSize: Qt.size(960, 540)
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                        }

                                        // Неоновый лазерный сканер во время ocrRunning
                                        Item {
                                            anchors.fill: parent
                                            visible: root.ocrRunning && root.fxHeavy

                                            Rectangle {
                                                y: Math.round(parent.height * root.ocrScanPos) - 18
                                                width: parent.width
                                                height: 20
                                                gradient: Gradient {
                                                    orientation: Gradient.Vertical
                                                    GradientStop { position: 0.0; color: "transparent" }
                                                    GradientStop { position: 0.85; color: Qt.alpha(root.cCyan, 0.25) }
                                                    GradientStop { position: 1.0; color: root.cCyan }
                                                }
                                            }
                                        }

                                        // Ромб ключевого кадра ◆ после завершения OCR
                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.margins: 6
                                            width: Math.round(ocrDoneBadge.implicitWidth + 14)
                                            height: 24
                                            radius: root.r(8)
                                            color: Qt.alpha(root.cBgCard, 0.92)
                                            border.width: 1
                                            border.color: root.cGold
                                            visible: root.ocrDraftText !== "" && !root.ocrRunning
                                            scale: root.ocrCompleteDiamond > 0.1 ? root.ocrCompleteDiamond : 1.0

                                            Text {
                                                id: ocrDoneBadge
                                                anchors.centerIn: parent
                                                text: "◆ " + (root.activeOcrMode === "latex" ? "LATEX EXTRACTED" : "OCR EXTRACTED")
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(9)
                                                font.bold: true
                                                color: root.cGold
                                            }
                                        }
                                    }

                                    // КОНТЕНТ МОНИТОРА: ТЕКСТ / КОД / URL + AE LINEAR WIPE ШТОРКА
                                    Item {
                                        id: textWipeContainer
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.left: parent.left
                                        width: root.fxHeavy ? Math.round(parent.width * root.wipeProgress) : parent.width
                                        visible: root.curItem !== null && root.curItem.type !== "image"
                                        clip: true

                                        Flickable {
                                            id: monitorTextFlick
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            width: monitorMediaStage.width
                                            contentWidth: width
                                            contentHeight: monitorTextBody.paintedHeight
                                            clip: true
                                            boundsBehavior: Flickable.StopAtBounds

                                            TextEdit {
                                                id: monitorTextBody
                                                width: monitorTextFlick.width
                                                readOnly: true
                                                selectByMouse: true
                                                text: (root.curItem && root.curItem.type !== "image") ? root.textDraft : ""
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(13)
                                                color: root.cText
                                                wrapMode: TextEdit.Wrap
                                            }
                                        }

                                        // Неоновая кромка среза Linear Wipe при трансформации текста
                                        Rectangle {
                                            visible: root.fxHeavy && root.wipeProgress < 0.995
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: 2
                                            color: root.cCyan
                                        }
                                    }
                                }

                                // Заглушка пустого монитора
                                Text {
                                    anchors.centerIn: parent
                                    visible: root.curItem === null
                                    text: "NO SIGNAL // MEDIA POOL EMPTY"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(13)
                                    font.bold: true
                                    color: root.cSubtext
                                }

                                // 65ms Impact Frame вспышка при копировании (Enter)
                                Rectangle {
                                    anchors.fill: parent
                                    color: root.isDark ? "#ffffff" : "#000000"
                                    opacity: root.impactFlash
                                    visible: root.fxHeavy && root.impactFlash > 0.001
                                    z: 40
                                }

                                // Штамп Beat-Drop Export Slam
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.round(exportStampTxt.implicitWidth + 36)
                                    height: 44
                                    radius: root.r(12)
                                    color: root.cAccent
                                    visible: root.exporting
                                    scale: 1.06 - root.exportSlamProgress * 0.06
                                    z: 50

                                    Text {
                                        id: exportStampTxt
                                        anchors.centerIn: parent
                                        text: "COPIED TO CLIPBOARD"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(13)
                                        font.bold: true
                                        color: root.onAccent
                                    }
                                }
                            }
                        }

                        // -----------------------------------------------------
                        // DOCKED INSPECTOR (EFFECTS & OCR CONTROLS, width: 375px)
                        // -----------------------------------------------------
                        Rectangle {
                            id: dockedInspector
                            readonly property int targetW: root.curItem !== null ? Math.round(375 * root.winScale) : 0
                            Layout.preferredWidth: targetW
                            Layout.fillHeight: true
                            visible: Layout.preferredWidth > 8
                            radius: root.r(20)
                            color: Qt.alpha(root.cBgCard, 0.94)
                            border.width: 1
                            border.color: root.cBorder
                            clip: true

                            Behavior on Layout.preferredWidth {
                                enabled: root.fxHeavy
                                NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10
                                visible: root.curItem !== null

                                // Заголовок инспектора
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: (root.curItem && root.curItem.type === "image") ? "OCR // LATEX INSPECTOR" : "TEXT FX // INSPECTOR"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(10)
                                        font.bold: true
                                        color: root.cAccent
                                    }

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        visible: (root.curItem && root.curItem.type === "image" && root.ocrEngineLabel !== "")
                                                 || (root.curItem && root.curItem.type !== "image" && root.textDraft !== (root.curItem.content || ""))
                                        width: Math.round(inspStatusTxt.implicitWidth + 12)
                                        height: 20
                                        radius: root.r(6)
                                        color: Qt.alpha(root.cAccent, 0.16)

                                        Text {
                                            id: inspStatusTxt
                                            anchors.centerIn: parent
                                            text: (root.curItem && root.curItem.type === "image") ? root.ocrEngineLabel : "MODIFIED"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: root.cAccent
                                        }
                                    }
                                }

                                // ---------------------------------------------
                                // ВЕТКА 1: ИНСПЕКТОР ИЗОБРАЖЕНИЯ (OCR / LATEX)
                                // ---------------------------------------------
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    visible: root.curItem !== null && root.curItem.type === "image"
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 32
                                            radius: root.r(10)
                                            readonly property bool isActive: root.activeOcrMode === "text" && (root.ocrDraftText !== "" || root.ocrRunning)
                                            color: isActive ? root.cAccent : (ocrTxtBtnM.containsMouse ? Qt.alpha(root.cText, 0.08) : Qt.alpha(root.cBgBase, 0.85))
                                            border.width: 1
                                            border.color: root.activeOcrMode === "text" ? root.cAccent : root.cBorder

                                            Text {
                                                anchors.centerIn: parent
                                                text: "TEXT (Alt+T)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: true
                                                color: parent.isActive ? root.onAccent : root.cText
                                            }

                                            MouseArea {
                                                id: ocrTxtBtnM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runOcr("text")
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 32
                                            radius: root.r(10)
                                            readonly property bool isActive: root.activeOcrMode === "latex" && (root.ocrDraftText !== "" || root.ocrRunning)
                                            color: isActive ? root.cAccent : (ocrTexBtnM.containsMouse ? Qt.alpha(root.cText, 0.08) : Qt.alpha(root.cBgBase, 0.85))
                                            border.width: 1
                                            border.color: root.activeOcrMode === "latex" ? root.cAccent : root.cBorder

                                            Text {
                                                anchors.centerIn: parent
                                                text: "LATEX (Alt+M)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: true
                                                color: parent.isActive ? root.onAccent : root.cText
                                            }

                                            MouseArea {
                                                id: ocrTexBtnM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runOcr("latex")
                                            }
                                        }
                                    }

                                    // Редактор распознанного текста / формулы с AE Linear Wipe
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: root.r(12)
                                        color: Qt.alpha(root.cBgBase, 0.85)
                                        border.width: ocrDraftEdit.activeFocus ? 1.5 : 1
                                        border.color: ocrDraftEdit.activeFocus ? root.cAccent : root.cBorder
                                        clip: true

                                        Item {
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            width: root.fxHeavy ? Math.round(parent.width * root.wipeProgress) : parent.width
                                            clip: true

                                            Flickable {
                                                id: ocrDraftFlick
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                anchors.left: parent.left
                                                anchors.margins: 10
                                                width: parent.parent.width - 20
                                                contentWidth: width
                                                contentHeight: Math.max(height, ocrDraftEdit.paintedHeight)
                                                clip: true

                                                TextEdit {
                                                    id: ocrDraftEdit
                                                    width: ocrDraftFlick.width
                                                    height: Math.max(ocrDraftFlick.height, paintedHeight)
                                                    text: root.ocrDraftText
                                                    onTextChanged: {
                                                        if (root.ocrDraftText !== text) root.ocrDraftText = text;
                                                    }
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(12)
                                                    color: root.cText
                                                    wrapMode: TextEdit.Wrap

                                                    Keys.onPressed: {
                                                        if (event.key === Qt.Key_Escape) {
                                                            searchInput.forceActiveFocus();
                                                            event.accepted = true;
                                                        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                                            root.copyAndSaveOcr();
                                                            event.accepted = true;
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: root.ocrDraftText === "" && !root.ocrRunning
                                            text: "Press Alt+T for Text\nor Alt+M for LaTeX"
                                            horizontalAlignment: Text.AlignHCenter
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(11)
                                            color: root.cSubtext
                                        }
                                    }

                                    // Кнопки копирования OCR & SAVE и CTRL+ENTER RAW PNG
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 36
                                            radius: root.r(11)
                                            color: root.cAccent
                                            scale: copyOcrMainM.pressed ? 0.96 : 1.0

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.ocrDraftText.trim() !== "" ? "\u21b5 COPY OCR & SAVE" : "\u21b5 COPY IMAGE (PNG)"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: true
                                                color: root.onAccent
                                            }

                                            MouseArea {
                                                id: copyOcrMainM
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.activateCurrentItem(false)
                                            }
                                        }

                                        Rectangle {
                                            visible: root.ocrDraftText.trim() !== ""
                                            width: Math.round(rawPngTxt.implicitWidth + 16)
                                            height: 36
                                            radius: root.r(11)
                                            color: rawPngM.containsMouse ? Qt.alpha(root.cText, 0.12) : Qt.alpha(root.cBgBase, 0.85)
                                            border.width: 1
                                            border.color: root.cBorder

                                            Text {
                                                id: rawPngTxt
                                                anchors.centerIn: parent
                                                text: "CTRL+\u21b5 PNG"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(9)
                                                font.bold: true
                                                color: root.cText
                                            }

                                            MouseArea {
                                                id: rawPngM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.activateCurrentItem(true)
                                            }
                                        }
                                    }
                                }

                                // ---------------------------------------------
                                // ВЕТКА 2: ИНСПЕКТОР ТЕКСТА (1-КЛИК ТРАНСФОРМАЦИИ + РЕДАКТОР)
                                // ---------------------------------------------
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    visible: root.curItem !== null && root.curItem.type !== "image"
                                    spacing: 8

                                    // Панель 4 быстрых 1-клик трансформаций
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 5

                                        Repeater {
                                            model: [
                                                { label: "TRIM",   kind: "trim" },
                                                { label: "1-LINE", kind: "oneline" },
                                                { label: "Aa",     kind: "case" },
                                                { label: "$$ TeX $$", kind: "tex" }
                                            ]
                                            Rectangle {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                height: 28
                                                radius: root.r(8)
                                                color: fxBtnM.containsMouse ? Qt.alpha(root.cAccent, 0.22) : Qt.alpha(root.cBgBase, 0.85)
                                                border.width: 1
                                                border.color: fxBtnM.containsMouse ? root.cAccent : root.cBorder
                                                scale: fxBtnM.pressed ? 0.94 : 1.0

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: parent.modelData.label
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(9)
                                                    font.bold: true
                                                    color: fxBtnM.containsMouse ? root.cAccent : root.cText
                                                }

                                                MouseArea {
                                                    id: fxBtnM
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.applyTextTransform(parent.modelData.kind)
                                                }
                                            }
                                        }
                                    }

                                    // Редактируемое текстовое поле перед копированием
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: root.r(12)
                                        color: Qt.alpha(root.cBgBase, 0.85)
                                        border.width: textDraftEdit.activeFocus ? 1.5 : 1
                                        border.color: textDraftEdit.activeFocus ? root.cAccent : root.cBorder
                                        clip: true

                                        Flickable {
                                            id: textDraftFlick
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            contentWidth: width
                                            contentHeight: Math.max(height, textDraftEdit.paintedHeight)
                                            clip: true

                                            TextEdit {
                                                id: textDraftEdit
                                                width: textDraftFlick.width
                                                height: Math.max(textDraftFlick.height, paintedHeight)
                                                text: root.textDraft
                                                onTextChanged: {
                                                    if (root.textDraft !== text) root.textDraft = text;
                                                }
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(12)
                                                color: root.cText
                                                wrapMode: TextEdit.Wrap

                                                Keys.onPressed: {
                                                    if (event.key === Qt.Key_Escape) {
                                                        searchInput.forceActiveFocus();
                                                        event.accepted = true;
                                                    } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                                                        root.activateCurrentItem(false);
                                                        event.accepted = true;
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Кнопка копирования текста
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 36
                                        radius: root.r(11)
                                        color: root.cAccent
                                        scale: copyTxtMainM.pressed ? 0.96 : 1.0

                                        Text {
                                            anchors.centerIn: parent
                                            text: "\u21b5 COPY TO CLIPBOARD"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            font.bold: true
                                            color: root.onAccent
                                        }

                                        MouseArea {
                                            id: copyTxtMainM
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.activateCurrentItem(false)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =========================================================
                    // ЗОНА В — НИЖНЯЯ СЦЕНА (34% ВЫСОТЫ): MULTI-TRACK TIMELINE / MODES
                    // =========================================================
                    Item {
                        id: lowerTimelineStage
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        opacity: (root.tabAnim === "none" && !root.fxHeavy) ? 1.0 : root.viewReveal
                        transform: [
                            Scale {
                                origin.x: lowerTimelineStage.width / 2
                                origin.y: lowerTimelineStage.height / 2
                                xScale: root.tabAnim === "zoom" ? (0.96 + 0.04 * root.viewReveal) : 1.0
                                yScale: root.tabAnim === "zoom" ? (0.96 + 0.04 * root.viewReveal) : 1.0
                            },
                            Translate {
                                x: root.tabAnim === "slideX" ? Math.round((1.0 - root.viewReveal) * 28 * root.tabDir) : 0
                                y: root.tabAnim === "slideUp" ? Math.round((1.0 - root.viewReveal) * 16) : 0
                            }
                        ]

                        Loader {
                            id: timelineLoader
                            anchors.fill: parent
                            active: root.viewMode === "timeline"
                            visible: active
                            sourceComponent: timelineDeckComp
                        }

                        Loader {
                            id: dopesheetLoader
                            anchors.fill: parent
                            active: root.viewMode === "dopesheet"
                            visible: active
                            sourceComponent: dopesheetComp
                        }

                        Loader {
                            id: mediabinLoader
                            anchors.fill: parent
                            active: root.viewMode === "mediabin"
                            visible: active
                            sourceComponent: mediabinComp
                        }
                    }

                    // =========================================================
                    // НИЖНИЙ СТАТУС-БАР (height: 28px)
                    // =========================================================
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        spacing: 12

                        Row {
                            spacing: 14
                            Repeater {
                                model: ["←→ scrub", "↵ copy", "ctrl+↵ png", "alt+t/m ocr", "alt+p pin", "del ripple", "alt+v mode", "esc close"]
                                Text {
                                    required property string modelData
                                    readonly property bool lit: root.lastHotkey === modelData
                                    text: modelData
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: lit
                                    color: lit ? root.cAccent : root.cSubtext
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Зум клипов таймлайна [- / +]
                        Row {
                            visible: root.viewMode === "timeline"
                            spacing: 4

                            Rectangle {
                                width: 22; height: 22; radius: root.r(6)
                                color: zOutM.containsMouse ? Qt.alpha(root.cText, 0.1) : Qt.alpha(root.cBgCard, 0.9)
                                border.width: 1; border.color: root.cBorder
                                Text { anchors.centerIn: parent; text: "-"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cText }
                                MouseArea { id: zOutM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.adjustClipZoom(-0.15) }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Math.round(root.clipZoom * 100) + "%"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(9)
                                color: root.cSubtext
                            }

                            Rectangle {
                                width: 22; height: 22; radius: root.r(6)
                                color: zInM.containsMouse ? Qt.alpha(root.cText, 0.1) : Qt.alpha(root.cBgCard, 0.9)
                                border.width: 1; border.color: root.cBorder
                                Text { anchors.centerIn: parent; text: "+"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cText }
                                MouseArea { id: zInM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.adjustClipZoom(0.15) }
                            }
                        }

                        // Переключатель 3 режимов: TIMELINE | DOPESHEET | MEDIABIN
                        Row {
                            spacing: 4
                            Repeater {
                                model: ["timeline", "dopesheet", "mediabin"]
                                Rectangle {
                                    required property string modelData
                                    readonly property bool active: root.viewMode === modelData
                                    width: Math.round(vmTxt.implicitWidth + 14)
                                    height: 24
                                    radius: root.r(8)
                                    color: active ? root.cAccent : (vmM.containsMouse ? Qt.alpha(root.cText, 0.1) : Qt.alpha(root.cBgCard, 0.9))
                                    border.width: active ? 0 : 1
                                    border.color: vmM.containsMouse ? root.cAccent : root.cBorder

                                    Text {
                                        id: vmTxt
                                        anchors.centerIn: parent
                                        text: parent.modelData.toUpperCase()
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(9)
                                        font.bold: true
                                        color: parent.active ? root.onAccent : root.cSubtext
                                    }

                                    MouseArea {
                                        id: vmM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.setViewMode(parent.modelData);
                                            searchInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                        // 2-шаговая кнопка очистки CLEAR -> CONFIRM?
                        Rectangle {
                            width: Math.round(clrBtnTxt.implicitWidth + 16)
                            height: 24
                            radius: root.r(8)
                            color: root.confirmClearPending
                                   ? root.cDanger
                                   : (clrM.containsMouse ? Qt.alpha(root.cDanger, 0.22) : Qt.alpha(root.cBgCard, 0.9))
                            border.width: 1
                            border.color: (root.confirmClearPending || clrM.containsMouse) ? root.cDanger : root.cBorder

                            Text {
                                id: clrBtnTxt
                                anchors.centerIn: parent
                                text: root.confirmClearPending ? "CONFIRM CLEAR?" : "CLEAR"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(9)
                                font.bold: true
                                color: root.confirmClearPending ? "#ffffff" : (clrM.containsMouse ? root.cDanger : root.cSubtext)
                            }

                            MouseArea {
                                id: clrM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.requestClearUnpinned()
                            }
                        }
                    }
                }
            }
        }
    }

    // =====================================================================
    // ===  РЕЖИМ 1: MULTI-TRACK MAGNETIC TIMELINE (NLE DECK)              ===
    // =====================================================================
    Component {
        id: timelineDeckComp
        Rectangle {
            property alias listRef: timelineList
            radius: root.r(20)
            color: Qt.alpha(root.cBgCard, 0.92)
            border.width: 1
            border.color: root.cBorder
            clip: true

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // ---------------------------------------------------------
                // СЛЕВА (width: 96px): INTERACTIVE TRACK CONTROL HEADERS
                // ---------------------------------------------------------
                Rectangle {
                    Layout.preferredWidth: 96
                    Layout.fillHeight: true
                    color: Qt.alpha(root.cBgBase, 0.72)

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        // Угол линейки времени (26px)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            color: Qt.alpha(root.cBgCard, 0.95)

                            Text {
                                anchors.centerIn: parent
                                text: "24 FPS"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(9)
                                font.bold: true
                                color: root.cSubtext
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 1
                                color: root.cBorder
                            }
                        }

                        // ДОРОЖКА V1 // IMG (Клик переключает фильтр IMG / MAIN)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property bool v1Filtered: root.activeTab === 3

                            Rectangle {
                                anchors.fill: parent
                                color: parent.v1Filtered
                                       ? Qt.alpha(root.cSecondary, 0.22)
                                       : (v1HdrM.containsMouse ? Qt.alpha(root.cText, 0.06) : "transparent")
                            }

                            // Левый цветовой индикатор дорожки V1
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 4
                                color: root.cSecondary
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 3

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "V1 // IMG"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                    color: parent.parent.v1Filtered ? root.cSecondary : root.cText
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.pad2(root.poolCounts[3]) + " CLIPS"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(8)
                                    color: root.cSubtext
                                }
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 1
                                color: root.cBorder
                            }

                            MouseArea {
                                id: v1HdrM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeTab = (root.activeTab === 3) ? 0 : 3;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }

                        // ДОРОЖКА T1 // TXT (Клик переключает фильтр TEXT / MAIN)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property bool t1Filtered: root.activeTab === 2

                            Rectangle {
                                anchors.fill: parent
                                color: parent.t1Filtered
                                       ? Qt.alpha(root.cAccent, 0.22)
                                       : (t1HdrM.containsMouse ? Qt.alpha(root.cText, 0.06) : "transparent")
                            }

                            // Левый цветовой индикатор дорожки T1
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 4
                                color: root.cAccent
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 3

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "T1 // TXT"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                    color: parent.parent.t1Filtered ? root.cAccent : root.cText
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.pad2(root.poolCounts[2]) + " CLIPS"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(8)
                                    color: root.cSubtext
                                }
                            }

                            MouseArea {
                                id: t1HdrM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeTab = (root.activeTab === 2) ? 0 : 2;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }

                    // Вертикальный разделитель заголовков дорожек
                    Rectangle {
                        anchors.right: parent.right
                        width: 1
                        height: parent.height
                        color: root.cBorder
                    }
                }

                // ---------------------------------------------------------
                // СПРАВА: ЛИНЕЙКА ТАЙМКОДА + МОНТАЖНАЯ ЛЕНТА + PLAYHEAD
                // ---------------------------------------------------------
                Item {
                    id: timelineTrackViewport
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    readonly property int baseClipWidth: Math.round(182 * root.clipZoom)
                    readonly property int clipGap: 6
                    readonly property int clipPitch: baseClipWidth + clipGap

                    // 1. ЛИНЕЙКА ТАЙМКОДА (TIMECODE RULER, height: 26px)
                    Rectangle {
                        id: timecodeRuler
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 26
                        color: Qt.alpha(root.cBgBase, 0.88)
                        z: 10

                        // Кадровые и секундные риски, привязанные к смещению ленты
                        Row {
                            id: rulerTickStrip
                            readonly property real offsetMod: timelineList.contentX % 120
                            x: Math.round(-offsetMod) - 120
                            height: parent.height
                            spacing: 0

                            Repeater {
                                model: Math.ceil(timelineTrackViewport.width / 120) + 4
                                Item {
                                    required property int index
                                    width: 120
                                    height: 26

                                    // Секундная риска
                                    Rectangle {
                                        x: 0
                                        anchors.bottom: parent.bottom
                                        width: 1
                                        height: 11
                                        color: Qt.alpha(root.cText, 0.35)
                                    }

                                    // Мелкие кадровые деления
                                    Repeater {
                                        model: 5
                                        Rectangle {
                                            required property int index
                                            x: (index + 1) * 20
                                            anchors.bottom: parent.bottom
                                            width: 1
                                            height: 5
                                            color: Qt.alpha(root.cText, 0.16)
                                        }
                                    }
                                }
                            }
                        }

                        // Тонкая золотая линия интерполяции ключевых кадров на линейке
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 1
                            color: Qt.alpha(root.cGold, 0.25)
                            visible: root.poolCounts[1] > 0
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: root.cBorder
                        }
                    }

                    // Разделитель между дорожками V1 и T1
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        y: 26 + Math.round((parent.height - 26) / 2)
                        height: 1
                        color: Qt.alpha(root.cBorder, 0.65)
                        z: 2
                    }

                    // 2. ГОРИЗОНТАЛЬНАЯ МОНТАЖНАЯ ЛЕНТА КЛИПОВ
                    ListView {
                        id: timelineList
                        anchors.fill: parent
                        orientation: ListView.Horizontal
                        model: root.filteredItems
                        currentIndex: root.selectedIndex
                        onCurrentIndexChanged: {
                            if (root.viewMode === "timeline" && currentIndex >= 0 && root.selectedIndex !== currentIndex) {
                                root.selectedIndex = currentIndex;
                            }
                        }

                        preferredHighlightBegin: Math.max(0, Math.round((width - timelineTrackViewport.clipPitch) / 2))
                        preferredHighlightEnd: Math.max(0, Math.round((width + timelineTrackViewport.clipPitch) / 2))
                        highlightRangeMode: ListView.StrictlyEnforceRange
                        highlightMoveDuration: root.dur(220)
                        boundsBehavior: Flickable.DragAndOvershootBounds
                        z: 5

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            property real accum: 0
                            onWheel: function(event) {
                                const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                            ? event.angleDelta.x : event.angleDelta.y;
                                if (event.modifiers & Qt.ControlModifier) {
                                    root.adjustClipZoom(delta > 0 ? 0.15 : -0.15);
                                    event.accepted = true;
                                    return;
                                }
                                root.addVelocityImpulse(Math.min(1.0, Math.abs(delta) / 140.0));
                                accum += delta;
                                while (accum >= 75) {
                                    timelineList.decrementCurrentIndex();
                                    accum -= 75;
                                }
                                while (accum <= -75) {
                                    timelineList.incrementCurrentIndex();
                                    accum += 75;
                                }
                                event.accepted = true;
                            }
                        }

                        delegate: Item {
                            id: clipSlot
                            required property var modelData
                            required property int index

                            readonly property bool isSel: index === root.selectedIndex
                            readonly property bool isImg: modelData.type === "image"
                            readonly property bool isPinned: Boolean(modelData.pinned)
                            readonly property bool isDeleting: root.deletingItemId === modelData.id
                            readonly property real collapseK: isDeleting ? (1.0 - root.deleteCollapseProgress) : 1.0

                            width: Math.round(timelineTrackViewport.clipPitch * collapseK)
                            height: timelineList.height
                            opacity: collapseK

                            // Velocity Time-Remap Stretch при быстрой прокрутке
                            scale: root.fxHeavy ? (1.0 + root.velocityStretch * 0.04) : 1.0

                            // Золотой ромб ключевого кадра ◆ на линейке таймкода (сверху)
                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 6 + (root.keyframeDropId === clipSlot.modelData.id ? root.keyframeDropY : 0)
                                width: 14
                                height: 14
                                visible: clipSlot.isPinned
                                scale: root.keyframeDropId === clipSlot.modelData.id ? root.keyframeDropScale : 1.0
                                z: 20

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 9
                                    height: 9
                                    rotation: 45
                                    color: root.cGold
                                    border.width: 1
                                    border.color: "#ffffff"
                                }
                            }

                            // ДВЕ ДОРОЖКИ ВНУТРИ СЛОТА (V1 сверху, T1 снизу)
                            ColumnLayout {
                                anchors.top: parent.top
                                anchors.topMargin: 26
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.rightMargin: timelineTrackViewport.clipGap
                                spacing: 0

                                // -----------------------------------------
                                // ДОРОЖКА V1 (VISUAL: СКРИНШОТЫ + OCR/TeX)
                                // -----------------------------------------
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    // Пустая направляющая дорожки, если клип текстовый
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        radius: root.r(8)
                                        color: Qt.alpha(root.cText, 0.02)
                                        visible: !clipSlot.isImg
                                    }

                                    // Активный клип V1 (Изображение)
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        visible: clipSlot.isImg
                                        radius: root.r(10)
                                        color: clipSlot.isSel ? Qt.alpha(root.cBgElevated, 0.98) : Qt.alpha(root.cBgBase, 0.88)
                                        border.width: clipSlot.isSel ? 2 : 1
                                        border.color: clipSlot.isSel ? root.cAccent : Qt.alpha(root.cSecondary, 0.55)
                                        clip: true

                                        // Левый цветной торец V1
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: 4
                                            color: root.cSecondary
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 6
                                            anchors.topMargin: 5
                                            anchors.bottomMargin: 5
                                            spacing: 7

                                            // Киноплёночная миниатюра скриншота
                                            Rectangle {
                                                Layout.preferredWidth: Math.min(68, Math.round(parent.height * 1.4))
                                                Layout.fillHeight: true
                                                radius: root.r(6)
                                                color: root.cBgCard
                                                clip: true

                                                Image {
                                                    anchors.fill: parent
                                                    source: (clipSlot.isImg && clipSlot.modelData.imagePath)
                                                            ? ("file://" + clipSlot.modelData.imagePath) : ""
                                                    sourceSize: Qt.size(160, 100)
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: clipSlot.modelData.width > 0
                                                          ? (clipSlot.modelData.width + "x" + clipSlot.modelData.height)
                                                          : "PNG"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(10)
                                                    font.bold: true
                                                    color: clipSlot.isSel ? root.cText : root.cSubtext
                                                    elide: Text.ElideRight
                                                }

                                                // Ярлык OCR или TeX, если текст уже распознан
                                                Rectangle {
                                                    readonly property bool hasTex: (clipSlot.modelData.ocrLatex || "") !== ""
                                                    readonly property bool hasOcr: (clipSlot.modelData.ocrText || "") !== ""
                                                    visible: hasTex || hasOcr
                                                    width: Math.round(v1OcrTag.implicitWidth + 8)
                                                    height: 15
                                                    radius: root.r(4)
                                                    color: Qt.alpha(root.cAccent, 0.22)

                                                    Text {
                                                        id: v1OcrTag
                                                        anchors.centerIn: parent
                                                        text: parent.hasTex ? "TeX" : "OCR"
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: root.fs(8)
                                                        font.bold: true
                                                        color: root.cAccent
                                                    }
                                                }
                                            }
                                        }

                                        // Угловой золотой ромб ◆ у закреплённого клипа
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 4
                                            width: 7
                                            height: 7
                                            rotation: 45
                                            color: root.cGold
                                            visible: clipSlot.isPinned
                                        }
                                    }
                                }

                                // -----------------------------------------
                                // ДОРОЖКА T1 (TEXT: АУДИОВОЛНА + ЦВЕТНОЙ ТОРЕЦ)
                                // -----------------------------------------
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    // Пустая направляющая дорожки, если клип — изображение
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        radius: root.r(8)
                                        color: Qt.alpha(root.cText, 0.02)
                                        visible: clipSlot.isImg
                                    }

                                    // Активный клип T1 (Текст / Код / URL / OCR)
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        visible: !clipSlot.isImg
                                        radius: root.r(10)
                                        color: clipSlot.isSel ? Qt.alpha(root.cBgElevated, 0.98) : Qt.alpha(root.cBgBase, 0.88)
                                        border.width: clipSlot.isSel ? 2 : 1
                                        border.color: clipSlot.isSel ? root.cAccent : root.cBorder
                                        clip: true

                                        readonly property string subType: (clipSlot.modelData.subtype || "txt").toLowerCase()
                                        readonly property color edgeColor: {
                                            if (subType === "code") return "#38BDF8";
                                            if (subType === "url") return "#34D399";
                                            if (subType.indexOf("ocr") !== -1 || subType.indexOf("latex") !== -1) return "#F472B6";
                                            return root.cAccent;
                                        }

                                        // Цветной левый торец подтипа (CODE / URL / LATEX / TXT)
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: 4
                                            color: parent.edgeColor
                                        }

                                        // Процедурная аудиоволна внутри текстового клипа (детерминированная по тексту)
                                        Row {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 6
                                            anchors.bottomMargin: 4
                                            height: 20
                                            spacing: 2
                                            opacity: clipSlot.isSel ? 0.52 : 0.28

                                            Repeater {
                                                model: 24
                                                Item {
                                                    required property int index
                                                    width: Math.max(2, Math.floor((parent.width - 46) / 24))
                                                    height: 20

                                                    readonly property string txtStr: clipSlot.modelData.content || "clip"
                                                    readonly property int codeVal: txtStr.charCodeAt(index % Math.max(1, txtStr.length)) || 65
                                                    readonly property real normAmp: (((codeVal * 37 + index * 19 + txtStr.length * 7) % 100) / 100.0)

                                                    Rectangle {
                                                        anchors.bottom: parent.bottom
                                                        width: parent.width
                                                        height: Math.max(3, Math.round(3 + parent.normAmp * 16))
                                                        radius: 1
                                                        color: clipSlot.isSel ? root.cAccent : parent.parent.parent.edgeColor
                                                    }
                                                }
                                            }
                                        }

                                        // Текстовый заголовок клипа и тег
                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 9
                                            anchors.rightMargin: 8
                                            anchors.topMargin: 5
                                            anchors.bottomMargin: 5
                                            spacing: 2

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 4

                                                Text {
                                                    text: parent.parent.parent.subType.toUpperCase().replace("OCR_", "")
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(8)
                                                    font.bold: true
                                                    color: parent.parent.parent.edgeColor
                                                }

                                                Item { Layout.fillWidth: true }

                                                Text {
                                                    text: clipSlot.modelData.timestamp || ""
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: root.fs(8)
                                                    color: root.cSubtext
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: (clipSlot.modelData.content || "").replace(/\s+/g, " ")
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: root.fs(10)
                                                font.bold: clipSlot.isSel
                                                color: clipSlot.isSel ? root.cText : root.cSubtext
                                                elide: Text.ElideRight
                                            }

                                            Item { Layout.fillHeight: true }
                                        }

                                        // Угловой золотой ромб ◆ у закреплённого клипа
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 4
                                            width: 7
                                            height: 7
                                            rotation: 45
                                            color: root.cGold
                                            visible: clipSlot.isPinned
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (clipSlot.isSel) {
                                        root.activateCurrentItem(false);
                                    } else {
                                        timelineList.currentIndex = clipSlot.index;
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // 3. НЕПОДВИЖНЫЙ ЦЕНТРАЛЬНЫЙ ПЛЕЙХЕД («RAZOR BLADE») С МАГНИТНЫМ ЩЕЛЧКОМ
                    Item {
                        id: centerPlayhead
                        x: Math.round(parent.width / 2) - 8
                        y: 0
                        width: 16
                        height: parent.height
                        z: 50

                        // Световой ореол плейхеда
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 12
                            width: 10
                            height: parent.height - 12
                            color: Qt.alpha(root.cAccent, 0.18 + Math.max(0, (root.snapPulse - 1.0) * 0.45))
                        }

                        // Прострел Razor Slice при смене фильтров
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 0
                            width: 4
                            height: parent.height
                            color: root.cCyan
                            opacity: root.fxHeavy ? (1.0 - root.razorSliceProgress) * 0.85 : 0.0
                            visible: root.fxHeavy && root.razorSliceProgress > 0.001 && root.razorSliceProgress < 0.999
                        }

                        // Вертикальная акцентная линия 2px
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 12
                            width: 2
                            height: parent.height - 12
                            color: root.cAccent
                        }

                        // Пятиугольная шапка плейхеда (▼) с пружинным щелчком snapPulse
                        Canvas {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 2
                            width: 14
                            height: 13
                            scale: root.fxHeavy ? root.snapPulse : 1.0
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                const ac = root.cAccent;
                                ctx.fillStyle = Qt.rgba(ac.r, ac.g, ac.b, 1.0).toString();
                                ctx.beginPath();
                                ctx.moveTo(1, 0);
                                ctx.lineTo(13, 0);
                                ctx.lineTo(13, 7);
                                ctx.lineTo(7, 13);
                                ctx.lineTo(1, 7);
                                ctx.closePath();
                                ctx.fill();
                            }

                            Connections {
                                target: root
                                function onCAccentChanged() { parent.requestPaint(); }
                            }
                        }
                    }

                    // Пустое состояние таймлайна
                    Text {
                        anchors.centerIn: parent
                        visible: root.filteredItems.length === 0
                        text: root.allItems.length === 0
                              ? "Clipboard history is empty — copy text or take a screenshot"
                              : "No clips match current filter"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: root.fs(12)
                        color: root.cSubtext
                        z: 30
                    }
                }
            }
        }
    }

    // =====================================================================
    // ===  РЕЖИМ 2: DOPESHEET (КОМПАКТНАЯ МОНТАЖНАЯ ВЕДОМОСТЬ)            ===
    // =====================================================================
    Component {
        id: dopesheetComp
        Rectangle {
            property alias listRef: dopeList
            radius: root.r(20)
            color: Qt.alpha(root.cBgCard, 0.92)
            border.width: 1
            border.color: root.cBorder
            clip: true

            ListView {
                id: dopeList
                anchors.fill: parent
                anchors.margins: 10
                clip: true
                spacing: 5
                cacheBuffer: 240
                model: root.filteredItems
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: dRow
                    required property var modelData
                    required property int index
                    readonly property bool isSel: index === root.selectedIndex
                    readonly property bool isImg: modelData.type === "image"

                    width: dopeList.width
                    height: 44
                    radius: root.r(11)
                    color: isSel ? Qt.alpha(root.cBgElevated, 0.96) : (dRowM.containsMouse ? Qt.alpha(root.cText, 0.06) : Qt.alpha(root.cBgBase, 0.72))
                    border.width: isSel ? 1.5 : 1
                    border.color: isSel ? root.cAccent : root.cBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            Layout.preferredWidth: 26
                            text: root.pad2(dRow.index + 1)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(10)
                            font.bold: dRow.isSel
                            color: dRow.isSel ? root.cAccent : root.cSubtext
                        }

                        Rectangle {
                            width: 34
                            height: 20
                            radius: root.r(6)
                            color: dRow.isImg ? Qt.alpha(root.cSecondary, 0.18) : Qt.alpha(root.cAccent, 0.18)
                            Text {
                                anchors.centerIn: parent
                                text: dRow.isImg ? "V1" : "T1"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(9)
                                font.bold: true
                                color: dRow.isImg ? root.cSecondary : root.cAccent
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: dRow.isImg
                                  ? ("Screenshot PNG " + (dRow.modelData.width > 0 ? (dRow.modelData.width + "x" + dRow.modelData.height) : ""))
                                  : (dRow.modelData.content || "").replace(/\s+/g, " ")
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(11)
                            font.bold: dRow.isSel
                            color: dRow.isSel ? root.cText : root.cSubtext
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: Boolean(dRow.modelData.pinned)
                            text: "◆"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(11)
                            color: root.cGold
                        }

                        Text {
                            text: dRow.modelData.timestamp || ""
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(10)
                            color: root.cSubtext
                        }
                    }

                    MouseArea {
                        id: dRowM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = dRow.index
                        onClicked: {
                            if (dRow.isSel) root.activateCurrentItem(false);
                            else root.selectedIndex = dRow.index;
                            searchInput.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }

    // =====================================================================
    // ===  РЕЖИМ 3: MEDIABIN (ДВУХКОЛОНОЧНАЯ СЕТКА МЕДИА-ПУЛА)            ===
    // =====================================================================
    Component {
        id: mediabinComp
        Rectangle {
            property alias gridRef: binGrid
            radius: root.r(20)
            color: Qt.alpha(root.cBgCard, 0.92)
            border.width: 1
            border.color: root.cBorder
            clip: true

            GridView {
                id: binGrid
                anchors.fill: parent
                anchors.margins: 10
                clip: true
                cacheBuffer: 240
                cellWidth: Math.max(1, Math.floor(width / 2))
                cellHeight: 112
                model: root.filteredItems
                boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                    id: binCell
                    required property var modelData
                    required property int index
                    readonly property bool isSel: index === root.selectedIndex
                    readonly property bool isImg: modelData.type === "image"

                    width: binGrid.cellWidth
                    height: binGrid.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 5
                        radius: root.r(14)
                        color: binCell.isSel ? Qt.alpha(root.cBgElevated, 0.96) : Qt.alpha(root.cBgBase, 0.78)
                        border.width: binCell.isSel ? 2 : 1
                        border.color: binCell.isSel ? root.cAccent : root.cBorder
                        clip: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: binCell.isImg ? 92 : 44
                                Layout.fillHeight: true
                                radius: root.r(10)
                                color: root.cBgCard
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    visible: binCell.isImg
                                    source: (binCell.isImg && binCell.modelData.imagePath) ? ("file://" + binCell.modelData.imagePath) : ""
                                    sourceSize: Qt.size(200, 140)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !binCell.isImg
                                    text: (binCell.modelData.subtype || "TXT").toUpperCase().replace("OCR_", "")
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                    color: binCell.isSel ? root.cAccent : root.cSubtext
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: (binCell.isImg ? "V1 // PNG" : "T1 // TXT") + " · " + (binCell.modelData.timestamp || "")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(9)
                                        font.bold: true
                                        color: binCell.isSel ? root.cAccent : root.cSubtext
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        visible: Boolean(binCell.modelData.pinned)
                                        text: "◆"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(11)
                                        color: root.cGold
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    text: binCell.isImg
                                          ? (binCell.modelData.width > 0 ? (binCell.modelData.width + "x" + binCell.modelData.height + " Screenshot") : "Clipboard Image")
                                          : (binCell.modelData.content || "").replace(/\s+/g, " ")
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(11)
                                    color: binCell.isSel ? root.cText : root.cSubtext
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = binCell.index
                            onClicked: {
                                if (binCell.isSel) root.activateCurrentItem(false);
                                else root.selectedIndex = binCell.index;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }
}