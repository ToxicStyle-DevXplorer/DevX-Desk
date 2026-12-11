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
        if (sty.id === "system" || !sty.dark) return { bg: sysBgBase, surface: sysBgCard, text: sysText, dim: sysSubtext }
        return isDark ? sty.dark : sty.light
    }

    readonly property color cBgBase: pal.bg
    readonly property color cBgCard: pal.surface
    readonly property color cBgElevated: Qt.lighter(pal.surface, isDark ? 1.15 : 0.96)
    readonly property color cAccent: accent
    readonly property color cSecondary: sty.id === "system" ? sysSecondary : accent
    readonly property color cText: pal.text
    readonly property color cSubtext: pal.dim
    readonly property color cBorder: glass(pal.text, 0.10)
    readonly property color onAccent: onColor(accent)
    readonly property color cDanger: "#ef4444"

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
    function applyUiCfg(d) {
        if (!d) return
        for (let i = 0; i < uiCfgKeys.length; i++) {
            const k = uiCfgKeys[i]
            if (d[k] !== undefined && d[k] !== null) root[k] = d[k]
        }
    }

    NumberAnimation {
        id: viewRevealAnim
        target: root
        property: "viewReveal"
        from: 0.0
        to: 1.0
        duration: root.dur(260)
        easing.type: root.easeStd
    }

    function triggerViewReveal(dir) {
        if (root.tabAnim === "none") {
            root.viewReveal = 1.0;
            return;
        }
        root.tabDir = dir || 1;
        root.viewReveal = 0.0;
        viewRevealAnim.restart();
    }

    // =====================================================================
    // ===  СОСТОЯНИЕ И ЛОГИКА БУФЕРА ОБМЕНА (ОПТИМИЗИРОВАНО)  =============
    // =====================================================================
    property var allItems: []
    property string searchQuery: ""
    property int activeTab: 0 // 0: main, 1: pin | 2: text, 3: img, 4: ocr
    property int selectedIndex: 0
    property string viewMode: "split" // "split" | "accordion" | "masonry"

    // Состояние OCR для текущего выбранного изображения
    property string activeOcrMode: "text" // "text" | "latex"
    property string ocrDraftText: ""
    property string ocrEngineLabel: ""
    property bool ocrRunning: false
    property string ocrForItemId: ""

    readonly property var tabNames: ["main", "pin", "text", "img", "ocr"]
    readonly property var leftTabs: [0, 1]
    readonly property var rightTabs: [2, 3, 4]

    readonly property string clipDir: Quickshell.env("HOME") + "/.local/share/quickshell/clipboard"
    readonly property string compDir: Quickshell.env("HOME") + "/.config/quickshell/components/Clipboard"

    readonly property string normQuery: searchQuery.trim().toLowerCase().replace(/ё/g, "е")

    readonly property var filteredItems: {
        if (activeTab === 0 && normQuery === "") return allItems;
        let out = [];
        for (let i = 0; i < allItems.length; i++) {
            let it = allItems[i];
            if (activeTab === 1 && !it.pinned) continue;
            if (activeTab === 2 && it.type !== "text") continue;
            if (activeTab === 3 && it.type !== "image") continue;
            if (activeTab === 4) {
                let hasImageOcr = (it.type === "image") && ((it.ocrText || "") !== "" || (it.ocrLatex || "") !== "");
                if (it.type !== "ocr" && !hasImageOcr) continue;
            }
            if (normQuery !== "") {
                let hay = ((it.content || "") + " " + (it.ocrText || "") + " " + (it.ocrLatex || "") + " " + (it.subtype || "")).toLowerCase().replace(/ё/g, "е");
                if (hay.indexOf(normQuery) === -1) continue;
            }
            out.push(it);
        }
        return out;
    }

    readonly property var curItem: (filteredItems.length > 0 && selectedIndex >= 0 && selectedIndex < filteredItems.length)
                                   ? filteredItems[selectedIndex]
                                   : null

    // Распределение карточек на 2 колонки только при активном режиме Masonry
    readonly property var masonryColumns: {
        if (viewMode !== "masonry") return { left: [], right: [] };
        let leftCol = [];
        let rightCol = [];
        let hLeft = 0;
        let hRight = 0;
        for (let i = 0; i < filteredItems.length; i++) {
            let it = filteredItems[i];
            let h = cardHeightForItem(it);
            let entry = { item: it, flatIndex: i, cardHeight: h };
            if (hLeft <= hRight) {
                leftCol.push(entry);
                hLeft += h + 14;
            } else {
                rightCol.push(entry);
                hRight += h + 14;
            }
        }
        return { left: leftCol, right: rightCol };
    }

    function cardHeightForItem(it) {
        if (!it) return 110;
        if (it.type === "image") return 238;
        let len = (it.content || "").length;
        let lines = (it.content || "").split("\n").length;
        if (len < 75 && lines <= 2) return 96;
        if (len < 240 && lines <= 5) return 152;
        return 214;
    }

    onSearchQueryChanged: {
        selectedIndex = 0;
        syncOcrStateForCurrent();
    }

    onActiveTabChanged: {
        selectedIndex = 0;
        syncOcrStateForCurrent();
        triggerViewReveal(1);
    }

    onSelectedIndexChanged: {
        if (viewMode === "split" && splitLoader.item && splitLoader.item.listRef && filteredItems.length > 0) {
            splitLoader.item.listRef.positionViewAtIndex(selectedIndex, ListView.Contain);
        } else if (viewMode === "accordion" && accordionLoader.item && accordionLoader.item.listRef && filteredItems.length > 0) {
            accordionLoader.item.listRef.positionViewAtIndex(selectedIndex, ListView.Contain);
        }
        syncOcrStateForCurrent();
    }

    onCurItemChanged: {
        syncOcrStateForCurrent();
    }

    function syncOcrStateForCurrent() {
        if (!curItem || curItem.type !== "image") {
            ocrForItemId = "";
            ocrDraftText = "";
            ocrEngineLabel = "";
            return;
        }
        if (ocrForItemId !== curItem.id) {
            ocrForItemId = curItem.id;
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
    }

    Component.onCompleted: {
        uiCfgFile.reload();
        stateFile.reload();
        colorsFile.reload();
        historyFile.reload();
        captureNowProc.running = true;
    }

    function setViewMode(mode) {
        if (mode !== "split" && mode !== "accordion" && mode !== "masonry") return;
        if (root.viewMode !== mode) {
            root.viewMode = mode;
            triggerViewReveal(1);
        }
        let payload = JSON.stringify({ viewMode: mode });
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s' \"$1\" > \"$HOME/.config/quickshell/components/Clipboard/clipboard_state.json\"",
            "sh", payload
        ]);
    }

    function cycleViewMode() {
        if (viewMode === "split") setViewMode("accordion");
        else if (viewMode === "accordion") setViewMode("masonry");
        else setViewMode("split");
    }

    function moveSelection(delta) {
        if (filteredItems.length === 0) return;
        selectedIndex = Math.max(0, Math.min(filteredItems.length - 1, selectedIndex + delta));
    }

    function runOcr(mode) {
        if (!curItem || curItem.type !== "image" || !curItem.imagePath) return;
        activeOcrMode = mode;
        ocrForItemId = curItem.id;
        ocrRunning = true;
        ocrEngineLabel = mode === "latex" ? "RECOGNIZING LATEX..." : "RECOGNIZING TEXT...";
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
        let txt = ocrDraftText.trim();
        if (txt === "") return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        Quickshell.execDetached([
            "python3", compDir + "/clip_daemon.py",
            "--save-ocr", activeOcrMode, txt, curItem.id
        ]);
        Qt.quit();
    }

    function activateCurrentItem(forceRawImage) {
        if (!curItem) return;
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
            Qt.quit();
            return;
        }
        Quickshell.execDetached(["wl-copy", "--", curItem.content || ""]);
        Qt.quit();
    }

    function togglePinItem(item) {
        if (!item) return;
        Quickshell.execDetached(["python3", compDir + "/clip_daemon.py", "--pin", item.id]);
        reloadTimer.restart();
    }

    function deleteHistoryItem(item) {
        if (!item) return;
        Quickshell.execDetached(["python3", compDir + "/clip_daemon.py", "--delete", item.id]);
        reloadTimer.restart();
    }

    function clearUnpinnedHistory() {
        Quickshell.execDetached(["python3", compDir + "/clip_daemon.py", "--clear"]);
        reloadTimer.restart();
    }

    Timer {
        id: reloadTimer
        interval: 120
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
                    let res = JSON.parse(text.trim() || "{}");
                    root.ocrDraftText = res.result || "";
                    root.ocrEngineLabel = (res.engine || "OCR").toUpperCase();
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
                let d = JSON.parse(text().trim() || "{}");
                if (d.viewMode === "split" || d.viewMode === "accordion" || d.viewMode === "masonry") {
                    root.viewMode = d.viewMode;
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
                let d = JSON.parse(text().trim() || "[]");
                root.allItems = Array.isArray(d) ? d : [];
                if (root.selectedIndex >= root.filteredItems.length) {
                    root.selectedIndex = Math.max(0, root.filteredItems.length - 1);
                }
            } catch (e) {
                root.allItems = [];
            }
        }
    }

    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
        onLoaded: {
            try {
                let d = JSON.parse(text().trim() || "{}");
                let c = d.colors || d;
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
        color: Qt.rgba(0.02, 0.03, 0.05, 0.62)

        MouseArea {
            anchors.fill: parent
            onClicked: Qt.quit()
        }

        FocusScope {
            id: mainScope
            anchors.fill: parent
            anchors.margins: 16
            focus: true
            Component.onCompleted: searchInput.forceActiveFocus()

            Rectangle {
                id: mainCard
                anchors.fill: parent
                radius: root.r(28)
                color: Qt.alpha(root.cBgBase, root.panelAlpha)
                border.width: 1
                border.color: root.glass(root.cText, root.cardBorderW > 0 ? 0.12 : 0.08)
                clip: true
                Behavior on color { ColorAnimation { duration: root.dur(240) } }

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(18 * root.densK)
                    spacing: Math.round(14 * root.densK)

                    // =========================================================
                    // 1. ВЕРХНЯЯ ПАНЕЛЬ ПОИСКА И ФИЛЬТРОВ (ПРОПОРЦИОНАЛЬНАЯ)
                    // =========================================================
                    RowLayout {
                        id: topBar
                        Layout.fillWidth: true
                        spacing: 10

                        // Слева: MAIN и PIN в общей капсуле
                        Rectangle {
                            Layout.preferredWidth: leftRow.implicitWidth + 8
                            Layout.preferredHeight: 40
                            radius: root.r(20)
                            color: root.glass(root.cBgCard, 0.65)
                            border.width: 1
                            border.color: root.glass(root.cText, 0.06)

                            Row {
                                id: leftRow
                                anchors.centerIn: parent
                                spacing: 4
                                Repeater {
                                    model: root.leftTabs
                                    Rectangle {
                                        required property int modelData
                                        readonly property int tabIdx: modelData
                                        readonly property bool active: root.activeTab === tabIdx
                                        width: leftPillTxt.implicitWidth + 22
                                        height: 32
                                        radius: root.r(16)
                                        color: active ? root.cAccent : (lMa.containsMouse ? root.glass(root.cText, 0.08) : "transparent")
                                        scale: lMa.pressed ? 0.94 : ((lMa.containsMouse && root.hoverFx) ? 1.03 : 1.0)
                                        Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                        Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                        Text {
                                            id: leftPillTxt
                                            anchors.centerIn: parent
                                            text: root.tabNames[parent.tabIdx].toUpperCase()
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(11)
                                            font.bold: true
                                            color: parent.active ? root.onAccent : root.cSubtext
                                        }

                                        MouseArea {
                                            id: lMa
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

                        // Центр: строка поиска
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            radius: root.r(20)
                            color: root.glass(root.cBgCard, 0.75)
                            border.width: searchInput.activeFocus ? 1.5 : 1
                            border.color: searchInput.activeFocus ? root.cAccent : root.glass(root.cText, 0.08)
                            Behavior on border.color { ColorAnimation { duration: root.dur(150) } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 15
                                anchors.rightMargin: 15
                                spacing: 9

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
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(13)
                                    color: root.cText
                                    clip: true
                                    onTextChanged: root.searchQuery = text

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Search clipboard, OCR text & LaTeX..."
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(13)
                                        color: root.cSubtext
                                        opacity: 0.7
                                        visible: searchInput.text === ""
                                    }

                                    Keys.onPressed: {
                                        if (event.key === Qt.Key_Escape) {
                                            if (root.searchQuery !== "") root.searchQuery = "";
                                            else Qt.quit();
                                            event.accepted = true;
                                        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                                            root.cycleViewMode();
                                            event.accepted = true;
                                        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_T) {
                                            root.runOcr("text");
                                            event.accepted = true;
                                        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_M) {
                                            root.runOcr("latex");
                                            event.accepted = true;
                                        } else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_P) {
                                            if (root.curItem) root.togglePinItem(root.curItem);
                                            event.accepted = true;
                                        } else if (event.key === Qt.Key_Delete) {
                                            if (root.curItem) root.deleteHistoryItem(root.curItem);
                                            event.accepted = true;
                                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                            let forceImg = Boolean(event.modifiers & Qt.ControlModifier);
                                            root.activateCurrentItem(forceImg);
                                            event.accepted = true;
                                        } else if (event.key === Qt.Key_Tab) {
                                            root.activeTab = (root.activeTab + 1) % root.tabNames.length;
                                            event.accepted = true;
                                        } else if (event.key === Qt.Key_Backtab) {
                                            root.activeTab = (root.activeTab + root.tabNames.length - 1) % root.tabNames.length;
                                            event.accepted = true;
                                        } else if (event.key === Qt.Key_Up) {
                                            root.moveSelection(root.viewMode === "masonry" ? -2 : -1);
                                            event.accepted = true;
                                        } else if (event.key === Qt.Key_Down) {
                                            root.moveSelection(root.viewMode === "masonry" ? 2 : 1);
                                            event.accepted = true;
                                        } else if (event.key === Qt.Key_Left && root.viewMode === "masonry" && searchInput.text === "") {
                                            root.moveSelection(-1);
                                            event.accepted = true;
                                        } else if (event.key === Qt.Key_Right && root.viewMode === "masonry" && searchInput.text === "") {
                                            root.moveSelection(1);
                                            event.accepted = true;
                                        }
                                    }
                                }
                            }
                        }

                        // Справа: TEXT, IMG, OCR в общей капсуле
                        Rectangle {
                            Layout.preferredWidth: rightRow.implicitWidth + 8
                            Layout.preferredHeight: 40
                            radius: root.r(20)
                            color: root.glass(root.cBgCard, 0.65)
                            border.width: 1
                            border.color: root.glass(root.cText, 0.06)

                            Row {
                                id: rightRow
                                anchors.centerIn: parent
                                spacing: 4
                                Repeater {
                                    model: root.rightTabs
                                    Rectangle {
                                        required property int modelData
                                        readonly property int tabIdx: modelData
                                        readonly property bool active: root.activeTab === tabIdx
                                        width: rightPillTxt.implicitWidth + 22
                                        height: 32
                                        radius: root.r(16)
                                        color: active ? root.cAccent : (rMa.containsMouse ? root.glass(root.cText, 0.08) : "transparent")
                                        scale: rMa.pressed ? 0.94 : ((rMa.containsMouse && root.hoverFx) ? 1.03 : 1.0)
                                        Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                        Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                        Text {
                                            id: rightPillTxt
                                            anchors.centerIn: parent
                                            text: root.tabNames[parent.tabIdx].toUpperCase()
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(11)
                                            font.bold: true
                                            color: parent.active ? root.onAccent : root.cSubtext
                                        }

                                        MouseArea {
                                            id: rMa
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

                        // Кнопка закрытия
                        Rectangle {
                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 40
                            radius: root.r(20)
                            color: closeMa.containsMouse ? root.glass(root.cDanger, 0.22) : root.glass(root.cBgCard, 0.65)
                            border.width: 1
                            border.color: closeMa.containsMouse ? root.cDanger : root.glass(root.cText, 0.06)
                            scale: closeMa.pressed ? 0.92 : ((closeMa.containsMouse && root.hoverFx) ? 1.04 : 1.0)
                            Behavior on color { ColorAnimation { duration: root.dur(150) } }
                            Behavior on border.color { ColorAnimation { duration: root.dur(150) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf00d"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(13)
                                color: closeMa.containsMouse ? root.cDanger : root.cText
                            }

                            MouseArea {
                                id: closeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Qt.quit()
                            }
                        }
                    }

                    // =========================================================
                    // 2. РАБОЧАЯ ОБЛАСТЬ (ЛЕНИВАЯ ЗАГРУЗКА + АНИМАЦИЯ КАК В SETTINGS)
                    // =========================================================
                    Item {
                        id: viewHost
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        readonly property real k: 1.0 - root.viewReveal
                        opacity: root.tabAnim === "none" ? 1.0 : root.viewReveal
                        scale: root.tabAnim === "zoom" ? 1.0 - 0.04 * k : 1.0
                        transform: Translate {
                            x: root.tabAnim === "slideX" ? viewHost.k * 36 * root.tabDir : 0
                            y: root.tabAnim === "slideUp" ? viewHost.k * 22 : 0
                        }

                        Loader {
                            id: splitLoader
                            anchors.fill: parent
                            active: root.viewMode === "split"
                            visible: active
                            sourceComponent: splitComp
                        }

                        Loader {
                            id: accordionLoader
                            anchors.fill: parent
                            active: root.viewMode === "accordion"
                            visible: active
                            sourceComponent: accordionComp
                        }

                        Loader {
                            id: masonryLoader
                            anchors.fill: parent
                            active: root.viewMode === "masonry"
                            visible: active
                            sourceComponent: masonryComp
                        }

                        // Пустое состояние
                        Text {
                            anchors.centerIn: parent
                            visible: root.filteredItems.length === 0
                            text: root.allItems.length === 0 ? "Clipboard history is empty — copy text or take a screenshot" : "No matches"
                            font.family: root.fontUi
                            font.pixelSize: root.fs(14)
                            color: root.cSubtext
                        }
                    }

                    // =========================================================
                    // 3. НИЖНЯЯ ПАНЕЛЬ УПРАВЛЕНИЯ (ПРОПОРЦИОНАЛЬНАЯ)
                    // =========================================================
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Row {
                            spacing: 14
                            Repeater {
                                model: ["↑↓ select", "↵ copy", "alt+t/m ocr", "alt+p pin", "alt+v view", "esc close"]
                                Text {
                                    required property string modelData
                                    text: modelData
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(11)
                                    color: root.cSubtext
                                    opacity: 0.85
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Переключатель 3 режимов
                        Rectangle {
                            Layout.preferredWidth: vmRow.implicitWidth + 8
                            Layout.preferredHeight: 32
                            radius: root.r(16)
                            color: root.glass(root.cBgCard, 0.65)
                            border.width: 1
                            border.color: root.glass(root.cText, 0.06)

                            Row {
                                id: vmRow
                                anchors.centerIn: parent
                                spacing: 4
                                Repeater {
                                    model: ["split", "accordion", "masonry"]
                                    Rectangle {
                                        required property string modelData
                                        readonly property bool active: root.viewMode === modelData
                                        width: vModeLbl.implicitWidth + 16
                                        height: 24
                                        radius: root.r(12)
                                        color: active ? root.cAccent : (vmMa.containsMouse ? root.glass(root.cText, 0.08) : "transparent")
                                        scale: vmMa.pressed ? 0.94 : ((vmMa.containsMouse && root.hoverFx) ? 1.03 : 1.0)
                                        Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                        Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                        Text {
                                            id: vModeLbl
                                            anchors.centerIn: parent
                                            text: parent.modelData.toUpperCase()
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(10)
                                            font.bold: true
                                            color: parent.active ? root.onAccent : root.cSubtext
                                        }

                                        MouseArea {
                                            id: vmMa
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
                        }

                        // CLEAR
                        Rectangle {
                            width: clearLbl.implicitWidth + 20
                            height: 32
                            radius: root.r(16)
                            color: clrMa.containsMouse ? root.glass(root.cDanger, 0.2) : root.glass(root.cBgCard, 0.65)
                            border.width: 1
                            border.color: clrMa.containsMouse ? root.cDanger : root.glass(root.cText, 0.06)
                            scale: clrMa.pressed ? 0.94 : ((clrMa.containsMouse && root.hoverFx) ? 1.03 : 1.0)
                            Behavior on color { ColorAnimation { duration: root.dur(150) } }
                            Behavior on border.color { ColorAnimation { duration: root.dur(150) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                            Text {
                                id: clearLbl
                                anchors.centerIn: parent
                                text: "CLEAR"
                                font.family: root.fontUi
                                font.pixelSize: root.fs(10)
                                font.bold: true
                                color: clrMa.containsMouse ? root.cDanger : root.cSubtext
                            }

                            MouseArea {
                                id: clrMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.clearUnpinnedHistory()
                            }
                        }

                        Text {
                            visible: root.filteredItems.length > 0
                            text: (root.selectedIndex + 1) + " / " + root.filteredItems.length
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(11)
                            color: root.cSubtext
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // РЕЖИМ 1: SPLIT-STREAM
    // -----------------------------------------------------------------
    Component {
        id: splitComp
        RowLayout {
            property alias listRef: splitList
            spacing: Math.round(14 * root.densK)

            // Левая колонка: список
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: root.r(22)
                color: root.glass(root.cBgCard, 0.45)
                border.width: 1
                border.color: root.glass(root.cText, 0.06)
                clip: true

                ListView {
                    id: splitList
                    anchors.fill: parent
                    anchors.margins: 10
                    clip: true
                    spacing: 6
                    cacheBuffer: 240
                    model: root.filteredItems
                    boundsBehavior: Flickable.StopAtBounds

                    ScrollBar.vertical: ScrollBar {
                        width: 4
                        policy: ScrollBar.AsNeeded
                        contentItem: Rectangle { radius: 2; color: root.glass(root.cAccent, 0.45) }
                    }

                    delegate: Rectangle {
                        id: sRow
                        required property var modelData
                        required property int index
                        readonly property bool isSel: index === root.selectedIndex
                        readonly property bool isImg: modelData.type === "image"

                        width: splitList.width
                        height: 66
                        radius: root.r(16)
                        color: isSel ? (root.selKind === "fill" ? root.cAccent : root.glass(root.cAccent, 0.14))
                                     : (sRowMa.containsMouse ? root.glass(root.cText, 0.06) : root.glass(root.cBgBase, 0.35))
                        border.width: isSel ? (root.selKind === "outline" ? 1.5 : 1) : 1
                        border.color: isSel ? root.cAccent : root.glass(root.cText, 0.05)
                        scale: (sRowMa.pressed && root.hoverFx) ? 0.985 : 1.0
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(180); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        readonly property color mainTxtCol: (isSel && root.selKind === "fill") ? root.onAccent : (isSel ? root.cText : root.cSubtext)
                        readonly property color subTxtCol: (isSel && root.selKind === "fill") ? root.onAccent : root.cSubtext

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: sRow.isImg ? 64 : 44
                                Layout.preferredHeight: 44
                                radius: root.r(12)
                                color: (sRow.isSel && root.selKind === "fill") ? Qt.alpha(root.onAccent, 0.15) : root.glass(root.cBgCard, 0.7)
                                border.width: 1
                                border.color: sRow.isSel ? root.glass(root.cAccent, 0.5) : root.glass(root.cText, 0.06)
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    visible: sRow.isImg
                                    source: sRow.isImg && sRow.modelData.imagePath ? ("file://" + sRow.modelData.imagePath) : ""
                                    sourceSize: Qt.size(128, 96)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !sRow.isImg
                                    text: (sRow.modelData.subtype || "TXT").toUpperCase().replace("OCR_", "")
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(9)
                                    font.bold: true
                                    color: (sRow.isSel && root.selKind === "fill") ? root.onAccent : root.cAccent
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                Text {
                                    Layout.fillWidth: true
                                    text: sRow.isImg
                                          ? ("Screenshot · " + (sRow.modelData.width > 0 ? (sRow.modelData.width + "×" + sRow.modelData.height) : "PNG"))
                                          : (sRow.modelData.content || "").replace(/\s+/g, " ")
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(12)
                                    font.weight: sRow.isSel ? Font.DemiBold : Font.Normal
                                    color: sRow.mainTxtCol
                                    maximumLineCount: 2
                                    wrapMode: Text.WrapAnywhere
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: sRow.isImg && (((sRow.modelData.ocrText || "") !== "") || ((sRow.modelData.ocrLatex || "") !== ""))
                                    text: (sRow.modelData.ocrLatex || "") !== "" ? "\uf0e7 LATEX READY" : "\uf0e7 OCR READY"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(9)
                                    font.bold: true
                                    color: (sRow.isSel && root.selKind === "fill") ? root.onAccent : root.cAccent
                                }
                            }

                            ColumnLayout {
                                spacing: 4
                                Text {
                                    Layout.alignment: Qt.AlignRight
                                    visible: Boolean(sRow.modelData.pinned)
                                    text: "\uf08d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(11)
                                    color: (sRow.isSel && root.selKind === "fill") ? root.onAccent : root.cAccent
                                }
                                Text {
                                    Layout.alignment: Qt.AlignRight
                                    text: sRow.modelData.timestamp || ""
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    color: sRow.subTxtCol
                                    opacity: 0.85
                                }
                            }
                        }

                        MouseArea {
                            id: sRowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = index
                            onClicked: {
                                if (sRow.isSel) root.activateCurrentItem(false);
                                else root.selectedIndex = index;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // Правая колонка 45%: Инспектор
            Rectangle {
                Layout.preferredWidth: Math.round(parent.width * 0.45)
                Layout.fillHeight: true
                radius: root.r(22)
                color: root.glass(root.cBgCard, 0.55)
                border.width: 1
                border.color: root.glass(root.cText, 0.06)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12
                    visible: root.curItem !== null

                    // Заголовок инспектора
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: (root.selectedIndex + 1) + " / " + root.filteredItems.length
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: root.fs(11)
                            color: root.cSubtext
                        }

                        Rectangle {
                            width: inspBadge.implicitWidth + 16
                            height: 24
                            radius: root.r(12)
                            color: root.glass(root.cAccent, 0.14)

                            Text {
                                id: inspBadge
                                anchors.centerIn: parent
                                text: {
                                    if (!root.curItem) return "";
                                    if (root.curItem.type === "image") {
                                        return (root.curItem.width > 0 ? (root.curItem.width + "×" + root.curItem.height + " ") : "") + "PNG · " + (root.curItem.timestamp || "");
                                    }
                                    return (root.curItem.subtype || "TXT").toUpperCase() + " · " + (root.curItem.timestamp || "");
                                }
                                font.family: root.fontUi
                                font.pixelSize: root.fs(10)
                                font.bold: true
                                color: root.cAccent
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Pin
                        Rectangle {
                            width: 30; height: 28; radius: root.r(14)
                            color: (root.curItem && root.curItem.pinned) ? root.cAccent : (pinMa.containsMouse ? root.glass(root.cText, 0.08) : root.glass(root.cBgBase, 0.5))
                            border.width: 1
                            border.color: (root.curItem && root.curItem.pinned) ? root.cAccent : root.glass(root.cText, 0.08)
                            scale: pinMa.pressed ? 0.92 : ((pinMa.containsMouse && root.hoverFx) ? 1.06 : 1.0)
                            Behavior on color { ColorAnimation { duration: root.dur(150) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf08d"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(11)
                                color: (root.curItem && root.curItem.pinned) ? root.onAccent : root.cSubtext
                            }

                            MouseArea {
                                id: pinMa
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.togglePinItem(root.curItem)
                            }
                        }

                        // Delete
                        Rectangle {
                            width: 30; height: 28; radius: root.r(14)
                            color: delMa.containsMouse ? root.glass(root.cDanger, 0.2) : root.glass(root.cBgBase, 0.5)
                            border.width: 1
                            border.color: delMa.containsMouse ? root.cDanger : root.glass(root.cText, 0.08)
                            scale: delMa.pressed ? 0.92 : ((delMa.containsMouse && root.hoverFx) ? 1.06 : 1.0)
                            Behavior on color { ColorAnimation { duration: root.dur(150) } }
                            Behavior on border.color { ColorAnimation { duration: root.dur(150) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf1f8"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(11)
                                color: delMa.containsMouse ? root.cDanger : root.cSubtext
                            }

                            MouseArea {
                                id: delMa
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.deleteHistoryItem(root.curItem)
                            }
                        }
                    }

                    // Текстовый просмотр
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: root.curItem && root.curItem.type !== "image"
                        radius: root.r(16)
                        color: root.glass(root.cBgBase, 0.55)
                        border.width: 1
                        border.color: root.glass(root.cText, 0.06)
                        clip: true

                        Flickable {
                            id: textPreviewFlick
                            anchors.fill: parent
                            anchors.margins: 14
                            contentWidth: width
                            contentHeight: fullTextDisplay.paintedHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            TextEdit {
                                id: fullTextDisplay
                                width: textPreviewFlick.width
                                readOnly: true
                                selectByMouse: true
                                text: (root.curItem && root.curItem.type !== "image") ? (root.curItem.content || "") : ""
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fs(12)
                                color: root.cText
                                wrapMode: TextEdit.Wrap
                            }
                        }
                    }

                    // Фото + OCR
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: root.curItem && root.curItem.type === "image"
                        spacing: 10

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 174
                            radius: root.r(16)
                            color: root.glass(root.cBgBase, 0.55)
                            border.width: 1
                            border.color: root.glass(root.cText, 0.06)
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: 8
                                source: (root.curItem && root.curItem.type === "image" && root.curItem.imagePath)
                                        ? ("file://" + root.curItem.imagePath) : ""
                                sourceSize: Qt.size(720, 480)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                Layout.fillWidth: true
                                height: 34
                                radius: root.r(17)
                                color: (root.activeOcrMode === "text" && root.ocrDraftText !== "")
                                       ? root.cAccent : (sOcrTxtMa.containsMouse ? root.glass(root.cText, 0.08) : root.glass(root.cBgBase, 0.55))
                                border.width: 1
                                border.color: root.activeOcrMode === "text" ? root.cAccent : root.glass(root.cText, 0.08)
                                scale: sOcrTxtMa.pressed ? 0.95 : ((sOcrTxtMa.containsMouse && root.hoverFx) ? 1.02 : 1.0)
                                Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "TEXT (Alt+T)"
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(11)
                                    font.bold: true
                                    color: (root.activeOcrMode === "text" && root.ocrDraftText !== "")
                                           ? root.onAccent : root.cText
                                }

                                MouseArea {
                                    id: sOcrTxtMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runOcr("text")
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 34
                                radius: root.r(17)
                                color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "")
                                       ? root.cAccent : (sOcrTexMa.containsMouse ? root.glass(root.cText, 0.08) : root.glass(root.cBgBase, 0.55))
                                border.width: 1
                                border.color: root.activeOcrMode === "latex" ? root.cAccent : root.glass(root.cText, 0.08)
                                scale: sOcrTexMa.pressed ? 0.95 : ((sOcrTexMa.containsMouse && root.hoverFx) ? 1.02 : 1.0)
                                Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "LATEX (Alt+M)"
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(11)
                                    font.bold: true
                                    color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "")
                                           ? root.onAccent : root.cText
                                }

                                MouseArea {
                                    id: sOcrTexMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runOcr("latex")
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: root.r(16)
                            color: root.glass(root.cBgBase, 0.55)
                            border.width: splitOcrEdit.activeFocus ? 1.5 : 1
                            border.color: splitOcrEdit.activeFocus ? root.cAccent : root.glass(root.cText, 0.08)
                            Behavior on border.color { ColorAnimation { duration: root.dur(150) } }
                            clip: true

                            Text {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 8
                                visible: root.ocrEngineLabel !== ""
                                text: root.ocrEngineLabel
                                font.family: root.fontUi
                                font.pixelSize: root.fs(9)
                                font.bold: true
                                color: root.cAccent
                            }

                            Flickable {
                                id: splitOcrFlick
                                anchors.fill: parent
                                anchors.margins: 12
                                anchors.topMargin: root.ocrEngineLabel !== "" ? 24 : 12
                                contentWidth: width
                                contentHeight: Math.max(height, splitOcrEdit.paintedHeight)
                                clip: true

                                TextEdit {
                                    id: splitOcrEdit
                                    width: splitOcrFlick.width
                                    height: Math.max(splitOcrFlick.height, paintedHeight)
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

                            Text {
                                anchors.centerIn: parent
                                visible: root.ocrDraftText === "" && !root.ocrRunning
                                text: "Press Alt+T for Text or Alt+M for LaTeX"
                                font.family: root.fontUi
                                font.pixelSize: root.fs(11)
                                color: root.cSubtext
                            }
                        }
                    }

                    // Кнопка копирования
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: root.r(19)
                        color: copyBtnMa.containsMouse ? root.cAccent : root.glass(root.cAccent, 0.16)
                        border.width: 1
                        border.color: root.glass(root.cAccent, 0.45)
                        scale: copyBtnMa.pressed ? 0.96 : ((copyBtnMa.containsMouse && root.hoverFx) ? 1.02 : 1.0)
                        Behavior on color { ColorAnimation { duration: root.dur(150) } }
                        Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                        Text {
                            anchors.centerIn: parent
                            text: {
                                if (!root.curItem) return "";
                                if (root.curItem.type === "image" && root.ocrDraftText.trim() !== "") {
                                    return "↵ Copy OCR & Save";
                                }
                                if (root.curItem.type === "image") {
                                    return "↵ Copy Image (PNG)";
                                }
                                return "↵ Copy to Clipboard";
                            }
                            font.family: root.fontUi
                            font.pixelSize: root.fs(12)
                            font.bold: true
                            color: copyBtnMa.containsMouse ? root.onAccent : root.cAccent
                        }

                        MouseArea {
                            id: copyBtnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activateCurrentItem(false)
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // РЕЖИМ 2: ACCORDION EXPAND STREAM
    // -----------------------------------------------------------------
    Component {
        id: accordionComp
        Item {
            property alias listRef: accordionList

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.min(parent.width, 940)
                radius: root.r(22)
                color: root.glass(root.cBgCard, 0.45)
                border.width: 1
                border.color: root.glass(root.cText, 0.06)
                clip: true

                ListView {
                    id: accordionList
                    anchors.fill: parent
                    anchors.margins: 12
                    clip: true
                    spacing: 8
                    cacheBuffer: 240
                    model: root.filteredItems
                    boundsBehavior: Flickable.StopAtBounds

                    ScrollBar.vertical: ScrollBar {
                        width: 4
                        policy: ScrollBar.AsNeeded
                        contentItem: Rectangle { radius: 2; color: root.glass(root.cAccent, 0.45) }
                    }

                    delegate: Rectangle {
                        id: accCard
                        required property var modelData
                        required property int index
                        readonly property bool isSel: index === root.selectedIndex
                        readonly property bool isImg: modelData.type === "image"
                        readonly property bool expanded: isSel && isImg

                        width: accordionList.width
                        height: expanded ? 348 : 64
                        radius: root.r(18)
                        color: isSel ? root.glass(root.cAccent, 0.14) : root.glass(root.cBgBase, 0.42)
                        border.width: isSel ? 1.5 : 1
                        border.color: isSel ? root.cAccent : root.glass(root.cText, 0.06)
                        clip: true

                        Behavior on color { ColorAnimation { duration: root.dur(150) } }
                        Behavior on height {
                            NumberAnimation { duration: root.dur(220); easing.type: root.easeStd }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                spacing: 12

                                Rectangle {
                                    Layout.preferredWidth: accCard.isImg ? 54 : 44
                                    Layout.preferredHeight: 38
                                    radius: root.r(10)
                                    color: root.glass(root.cBgCard, 0.7)
                                    border.width: 1
                                    border.color: accCard.isSel ? root.glass(root.cAccent, 0.5) : root.glass(root.cText, 0.06)
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        visible: accCard.isImg
                                        source: accCard.isImg && accCard.modelData.imagePath ? ("file://" + accCard.modelData.imagePath) : ""
                                        sourceSize: Qt.size(128, 96)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !accCard.isImg
                                        text: (accCard.modelData.subtype || "TXT").toUpperCase().replace("OCR_", "")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(9)
                                        font.bold: true
                                        color: accCard.isSel ? root.cAccent : root.cSecondary
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: accCard.isImg
                                          ? ("Screenshot · " + (accCard.modelData.width > 0 ? (accCard.modelData.width + "×" + accCard.modelData.height + " PNG") : "PNG"))
                                          : (accCard.modelData.content || "").replace(/\s+/g, " ")
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(13)
                                    font.weight: accCard.isSel ? Font.DemiBold : Font.Normal
                                    color: accCard.isSel ? root.cText : root.cSubtext
                                    maximumLineCount: 2
                                    wrapMode: Text.WrapAnywhere
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: Boolean(accCard.modelData.pinned)
                                    text: "\uf08d"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(11)
                                    color: root.cAccent
                                }

                                Text {
                                    text: accCard.modelData.timestamp || ""
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    color: root.cSubtext
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                visible: accCard.expanded
                                opacity: accCard.expanded ? 1.0 : 0.0
                                spacing: 14

                                Behavior on opacity {
                                    NumberAnimation { duration: root.dur(180) }
                                }

                                Rectangle {
                                    Layout.preferredWidth: Math.round(parent.width * 0.44)
                                    Layout.fillHeight: true
                                    radius: root.r(14)
                                    color: root.glass(root.cBgBase, 0.55)
                                    border.width: 1
                                    border.color: root.glass(root.cText, 0.06)
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        source: accCard.isImg && accCard.modelData.imagePath ? ("file://" + accCard.modelData.imagePath) : ""
                                        sourceSize: Qt.size(640, 480)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true; height: 30; radius: root.r(15)
                                            color: (root.activeOcrMode === "text" && root.ocrDraftText !== "") ? root.cAccent : (aOcrTxtMa.containsMouse ? root.glass(root.cText, 0.08) : root.glass(root.cBgBase, 0.55))
                                            border.width: 1; border.color: root.activeOcrMode === "text" ? root.cAccent : root.glass(root.cText, 0.08)
                                            scale: aOcrTxtMa.pressed ? 0.95 : ((aOcrTxtMa.containsMouse && root.hoverFx) ? 1.02 : 1.0)
                                            Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                            Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                            Text { anchors.centerIn: parent; text: "TEXT (Alt+T)"; font.family: root.fontUi; font.pixelSize: root.fs(10); font.bold: true; color: (root.activeOcrMode === "text" && root.ocrDraftText !== "") ? root.onAccent : root.cText }
                                            MouseArea { id: aOcrTxtMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.runOcr("text") }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true; height: 30; radius: root.r(15)
                                            color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "") ? root.cAccent : (aOcrTexMa.containsMouse ? root.glass(root.cText, 0.08) : root.glass(root.cBgBase, 0.55))
                                            border.width: 1; border.color: root.activeOcrMode === "latex" ? root.cAccent : root.glass(root.cText, 0.08)
                                            scale: aOcrTexMa.pressed ? 0.95 : ((aOcrTexMa.containsMouse && root.hoverFx) ? 1.02 : 1.0)
                                            Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                            Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                            Text { anchors.centerIn: parent; text: "LATEX (Alt+M)"; font.family: root.fontUi; font.pixelSize: root.fs(10); font.bold: true; color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "") ? root.onAccent : root.cText }
                                            MouseArea { id: aOcrTexMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.runOcr("latex") }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        radius: root.r(14)
                                        color: root.glass(root.cBgBase, 0.55)
                                        border.width: 1; border.color: root.glass(root.cText, 0.08)
                                        clip: true

                                        Flickable {
                                            id: accOcrFlick
                                            anchors.fill: parent; anchors.margins: 10
                                            contentWidth: width
                                            contentHeight: Math.max(height, accOcrEdit.paintedHeight)
                                            clip: true

                                            TextEdit {
                                                id: accOcrEdit
                                                width: accOcrFlick.width
                                                height: Math.max(accOcrFlick.height, paintedHeight)
                                                text: accCard.expanded ? root.ocrDraftText : ""
                                                onTextChanged: {
                                                    if (accCard.expanded && root.ocrDraftText !== text) root.ocrDraftText = text;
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

                                        Text {
                                            anchors.centerIn: parent
                                            visible: root.ocrDraftText === "" && !root.ocrRunning
                                            text: "Click TEXT / LATEX to extract"
                                            font.family: root.fontUi; font.pixelSize: root.fs(11); color: root.cSubtext
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true; height: 32; radius: root.r(16)
                                        color: aCopyMa.containsMouse ? root.cAccent : root.glass(root.cAccent, 0.16)
                                        border.width: 1; border.color: root.glass(root.cAccent, 0.45)
                                        scale: aCopyMa.pressed ? 0.95 : ((aCopyMa.containsMouse && root.hoverFx) ? 1.02 : 1.0)
                                        Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                        Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                        Text { anchors.centerIn: parent; text: root.ocrDraftText.trim() !== "" ? "↵ Copy OCR & Save" : "↵ Copy Image"; font.family: root.fontUi; font.pixelSize: root.fs(11); font.bold: true; color: aCopyMa.containsMouse ? root.onAccent : root.cAccent }
                                        MouseArea { id: aCopyMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.activateCurrentItem(false) }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 64
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (accCard.isSel && !accCard.isImg) root.activateCurrentItem(false);
                                else root.selectedIndex = accCard.index;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // РЕЖИМ 3: MASONRY CARDS
    // -----------------------------------------------------------------
    Component {
        id: masonryComp
        ColumnLayout {
            spacing: 14

            Flickable {
                id: masonryFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: masonryRow.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    width: 4
                    policy: ScrollBar.AsNeeded
                    contentItem: Rectangle { radius: 2; color: root.glass(root.cAccent, 0.45) }
                }

                Row {
                    id: masonryRow
                    width: masonryFlick.width
                    spacing: 14

                    // Левая колонка
                    Column {
                        width: Math.floor((masonryRow.width - 14) / 2)
                        spacing: 14

                        Repeater {
                            model: root.masonryColumns.left
                            Rectangle {
                                id: mLeftCard
                                required property var modelData
                                readonly property var itemObj: modelData.item
                                readonly property int flatIdx: modelData.flatIndex
                                readonly property bool isSel: flatIdx === root.selectedIndex
                                readonly property bool isImg: itemObj.type === "image"

                                width: parent.width
                                height: modelData.cardHeight
                                radius: root.r(20)
                                color: isSel ? root.glass(root.cAccent, 0.14) : root.glass(root.cBgCard, 0.55)
                                border.width: isSel ? 1.5 : 1
                                border.color: isSel ? root.cAccent : root.glass(root.cText, 0.06)
                                scale: (mLeftMa.pressed && root.hoverFx) ? 0.98 : 1.0
                                Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                clip: true

                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 14; spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Rectangle {
                                            width: mlType.implicitWidth + 14; height: 22; radius: root.r(11)
                                            color: root.glass(root.cBgBase, 0.55)
                                            Text {
                                                id: mlType; anchors.centerIn: parent
                                                text: mLeftCard.isImg
                                                      ? ("IMG · " + (mLeftCard.itemObj.width > 0 ? (mLeftCard.itemObj.width + "×" + mLeftCard.itemObj.height) : "PNG"))
                                                      : (mLeftCard.itemObj.subtype || "TXT").toUpperCase().replace("OCR_", "")
                                                font.family: root.fontUi; font.pixelSize: root.fs(9); font.bold: true
                                                color: mLeftCard.isSel ? root.cAccent : root.cSecondary
                                            }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            visible: mLeftCard.isImg
                                            width: mlOcrBtn.implicitWidth + 14; height: 22; radius: root.r(11)
                                            color: mLeftCard.isSel ? root.cAccent : root.glass(root.cAccent, 0.16)
                                            scale: mlOcrMa.pressed ? 0.92 : ((mlOcrMa.containsMouse && root.hoverFx) ? 1.05 : 1.0)
                                            Behavior on scale { NumberAnimation { duration: root.dur(180); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                            Text { id: mlOcrBtn; anchors.centerIn: parent; text: "OCR / TeX"; font.family: root.fontUi; font.pixelSize: root.fs(9); font.bold: true; color: mLeftCard.isSel ? root.onAccent : root.cAccent }
                                            MouseArea { id: mlOcrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.selectedIndex = mLeftCard.flatIdx; root.runOcr("text"); } }
                                        }
                                        Text { visible: Boolean(mLeftCard.itemObj.pinned); text: "\uf08d"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cAccent }
                                        Text { text: mLeftCard.itemObj.timestamp || ""; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); color: root.cSubtext }
                                    }

                                    Image {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        visible: mLeftCard.isImg
                                        source: mLeftCard.isImg && mLeftCard.itemObj.imagePath ? ("file://" + mLeftCard.itemObj.imagePath) : ""
                                        sourceSize: Qt.size(560, 400)
                                        fillMode: Image.PreserveAspectFit; asynchronous: true
                                    }

                                    Text {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        visible: !mLeftCard.isImg
                                        text: mLeftCard.itemObj.content || ""
                                        font.family: root.fontUi; font.pixelSize: root.fs(12)
                                        color: mLeftCard.isSel ? root.cText : root.cSubtext
                                        wrapMode: Text.WrapAnywhere; elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: mLeftMa
                                    anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (mLeftCard.isSel && !mLeftCard.isImg) root.activateCurrentItem(false);
                                        else root.selectedIndex = mLeftCard.flatIdx;
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // Правая колонка
                    Column {
                        width: Math.floor((masonryRow.width - 14) / 2)
                        spacing: 14

                        Repeater {
                            model: root.masonryColumns.right
                            Rectangle {
                                id: mRightCard
                                required property var modelData
                                readonly property var itemObj: modelData.item
                                readonly property int flatIdx: modelData.flatIndex
                                readonly property bool isSel: flatIdx === root.selectedIndex
                                readonly property bool isImg: itemObj.type === "image"

                                width: parent.width
                                height: modelData.cardHeight
                                radius: root.r(20)
                                color: isSel ? root.glass(root.cAccent, 0.14) : root.glass(root.cBgCard, 0.55)
                                border.width: isSel ? 1.5 : 1
                                border.color: isSel ? root.cAccent : root.glass(root.cText, 0.06)
                                scale: (mRightMa.pressed && root.hoverFx) ? 0.98 : 1.0
                                Behavior on color { ColorAnimation { duration: root.dur(150) } }
                                Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                clip: true

                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 14; spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Rectangle {
                                            width: mrType.implicitWidth + 14; height: 22; radius: root.r(11)
                                            color: root.glass(root.cBgBase, 0.55)
                                            Text {
                                                id: mrType; anchors.centerIn: parent
                                                text: mRightCard.isImg
                                                      ? ("IMG · " + (mRightCard.itemObj.width > 0 ? (mRightCard.itemObj.width + "×" + mRightCard.itemObj.height) : "PNG"))
                                                      : (mRightCard.itemObj.subtype || "TXT").toUpperCase().replace("OCR_", "")
                                                font.family: root.fontUi; font.pixelSize: root.fs(9); font.bold: true
                                                color: mRightCard.isSel ? root.cAccent : root.cSecondary
                                            }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            visible: mRightCard.isImg
                                            width: mrOcrBtn.implicitWidth + 14; height: 22; radius: root.r(11)
                                            color: mRightCard.isSel ? root.cAccent : root.glass(root.cAccent, 0.16)
                                            scale: mrOcrMa.pressed ? 0.92 : ((mrOcrMa.containsMouse && root.hoverFx) ? 1.05 : 1.0)
                                            Behavior on scale { NumberAnimation { duration: root.dur(180); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                                            Text { id: mrOcrBtn; anchors.centerIn: parent; text: "OCR / TeX"; font.family: root.fontUi; font.pixelSize: root.fs(9); font.bold: true; color: mRightCard.isSel ? root.onAccent : root.cAccent }
                                            MouseArea { id: mrOcrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.selectedIndex = mRightCard.flatIdx; root.runOcr("text"); } }
                                        }
                                        Text { visible: Boolean(mRightCard.itemObj.pinned); text: "\uf08d"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.cAccent }
                                        Text { text: mRightCard.itemObj.timestamp || ""; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(9); color: root.cSubtext }
                                    }

                                    Image {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        visible: mRightCard.isImg
                                        source: mRightCard.isImg && mRightCard.itemObj.imagePath ? ("file://" + mRightCard.itemObj.imagePath) : ""
                                        sourceSize: Qt.size(560, 400)
                                        fillMode: Image.PreserveAspectFit; asynchronous: true
                                    }

                                    Text {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        visible: !mRightCard.isImg
                                        text: mRightCard.itemObj.content || ""
                                        font.family: root.fontUi; font.pixelSize: root.fs(12)
                                        color: mRightCard.isSel ? root.cText : root.cSubtext
                                        wrapMode: Text.WrapAnywhere; elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: mRightMa
                                    anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (mRightCard.isSel && !mRightCard.isImg) root.activateCurrentItem(false);
                                        else root.selectedIndex = mRightCard.flatIdx;
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Нижняя OCR-панель для Masonry
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 136
                visible: root.curItem && root.curItem.type === "image"
                radius: root.r(20)
                color: root.glass(root.cBgCard, 0.65)
                border.width: 1.5
                border.color: root.cAccent

                RowLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 12

                    ColumnLayout {
                        Layout.preferredWidth: 164; spacing: 6

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: root.r(16)
                            color: (root.activeOcrMode === "text" && root.ocrDraftText !== "") ? root.cAccent : (mOcrTxtMa.containsMouse ? root.glass(root.cText, 0.08) : root.glass(root.cBgBase, 0.55))
                            border.width: 1; border.color: root.cAccent
                            scale: mOcrTxtMa.pressed ? 0.95 : ((mOcrTxtMa.containsMouse && root.hoverFx) ? 1.02 : 1.0)
                            Behavior on color { ColorAnimation { duration: root.dur(150) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                            Text { anchors.centerIn: parent; text: "TEXT (Alt+T)"; font.family: root.fontUi; font.pixelSize: root.fs(10); font.bold: true; color: (root.activeOcrMode === "text" && root.ocrDraftText !== "") ? root.onAccent : root.cText }
                            MouseArea { id: mOcrTxtMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.runOcr("text") }
                        }

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: root.r(16)
                            color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "") ? root.cAccent : (mOcrTexMa.containsMouse ? root.glass(root.cText, 0.08) : root.glass(root.cBgBase, 0.55))
                            border.width: 1; border.color: root.cAccent
                            scale: mOcrTexMa.pressed ? 0.95 : ((mOcrTexMa.containsMouse && root.hoverFx) ? 1.02 : 1.0)
                            Behavior on color { ColorAnimation { duration: root.dur(150) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                            Text { anchors.centerIn: parent; text: "LATEX (Alt+M)"; font.family: root.fontUi; font.pixelSize: root.fs(10); font.bold: true; color: (root.activeOcrMode === "latex" && root.ocrDraftText !== "") ? root.onAccent : root.cText }
                            MouseArea { id: mOcrTexMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.runOcr("latex") }
                        }

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: root.r(16)
                            color: mCopyMa.containsMouse ? root.cAccent : root.glass(root.cAccent, 0.16)
                            border.width: 1; border.color: root.glass(root.cAccent, 0.45)
                            scale: mCopyMa.pressed ? 0.95 : ((mCopyMa.containsMouse && root.hoverFx) ? 1.02 : 1.0)
                            Behavior on color { ColorAnimation { duration: root.dur(150) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(200); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                            Text { anchors.centerIn: parent; text: "↵ Copy & Save"; font.family: root.fontUi; font.pixelSize: root.fs(10); font.bold: true; color: mCopyMa.containsMouse ? root.onAccent : root.cAccent }
                            MouseArea { id: mCopyMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.activateCurrentItem(false) }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        radius: root.r(14)
                        color: root.glass(root.cBgBase, 0.55)
                        border.width: 1; border.color: root.glass(root.cText, 0.08)
                        clip: true

                        Flickable {
                            id: masOcrFlick
                            anchors.fill: parent; anchors.margins: 10
                            contentWidth: width
                            contentHeight: Math.max(height, masOcrEdit.paintedHeight)
                            clip: true

                            TextEdit {
                                id: masOcrEdit
                                width: masOcrFlick.width
                                height: Math.max(masOcrFlick.height, paintedHeight)
                                text: root.ocrDraftText
                                onTextChanged: { if (root.ocrDraftText !== text) root.ocrDraftText = text; }
                                font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(12); color: root.cText; wrapMode: TextEdit.Wrap
                                Keys.onPressed: {
                                    if (event.key === Qt.Key_Escape) { searchInput.forceActiveFocus(); event.accepted = true; }
                                    else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) { root.copyAndSaveOcr(); event.accepted = true; }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.ocrDraftText === "" && !root.ocrRunning
                            text: "Select TEXT (Alt+T) or LATEX (Alt+M) to extract from image"
                            font.family: root.fontUi; font.pixelSize: root.fs(11); color: root.cSubtext
                        }
                    }
                }
            }
        }
    }
}
