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
    property bool animHover: true
    property bool perfMode: false

    property real nowMs: Date.now()
    property bool animShown: false

    // Системная палитра (подхватывается из matugen colors.json для пресета "system")
    property color sysBgBase: "#11131A"
    property color sysBgCard: "#181B24"
    property color sysAccent: "#CBA6F7"
    property color sysText: "#CDD6F4"
    property color sysSubtext: "#9399B2"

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

    readonly property color cBg: pal.bg
    readonly property color cSurface: pal.surface
    readonly property color cText: pal.text
    readonly property color cTextDim: pal.dim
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

    // =====================================================================
    // ===  ДАННЫЕ И ЛОГИКА ПИКЕРА ЛОГОТИПОВ  ==============================
    // =====================================================================
    property var allLogos: []
    property string filterMode: "all" // "all" | "static" | "anim"
    property string searchQuery: ""
    property int selectedIdx: 0
    property string currentMode: "static"
    property bool applying: false

    readonly property string logosDir: Quickshell.env("HOME") + "/Projects/DevX-Desk/fastfetch/.config/fastfetch/logos"
    readonly property string ffDir: Quickshell.env("HOME") + "/Projects/DevX-Desk/fastfetch/.config/fastfetch"

    readonly property var filteredLogos: {
        let q = searchQuery.trim().toLowerCase();
        return allLogos.filter(item => {
            if (filterMode === "anim" && !item.isAnim) return false;
            if (filterMode === "static" && item.isAnim) return false;
            if (q !== "" && item.name.toLowerCase().indexOf(q) === -1) return false;
            return true;
        });
    }

    onFilteredLogosChanged: {
        if (selectedIdx >= filteredLogos.length) {
            selectedIdx = Math.max(0, filteredLogos.length - 1);
        }
    }

    Component.onCompleted: {
        uiCfgFile.reload();
        colorsFile.reload();
        modeFile.reload();
        scanProc.running = true;
        Qt.callLater(() => { root.animShown = true; });
    }

    function applyLogo(item) {
        if (!item || applying) return;
        applying = true;
        applyProc.command = [Quickshell.env("HOME") + "/.local/bin/fflogo-apply", item.path, "--no-fetch"];
        applyProc.running = true;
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
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/config/colors.json"
        onLoaded: {
            try {
                let d = JSON.parse(text().trim() || "{}");
                let c = d.colors || d;
                if (c.surface || c.bgBase || c.background) root.sysBgBase = c.surface || c.bgBase || c.background;
                if (c.surface_container || c.bgCard) root.sysBgCard = c.surface_container || c.bgCard;
                if (c.primary || c.accentPrimary) root.sysAccent = c.primary || c.accentPrimary;
                if (c.on_surface || c.textPrimary) root.sysText = c.on_surface || c.textPrimary;
                if (c.on_surface_variant || c.textSecondary) root.sysSubtext = c.on_surface_variant || c.textSecondary;
            } catch (e) {}
        }
    }

    FileView {
        id: modeFile
        path: root.ffDir + "/.mode"
        onLoaded: root.currentMode = text().trim() || "static"
    }

    Process {
        id: scanProc
        command: [
            "sh", "-c",
            "mkdir -p \"$1\" && find \"$1\" -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' \\) | sort",
            "sh", root.logosDir
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n").filter(l => l.trim() !== "");
                let arr = [];
                for (let p of lines) {
                    let name = p.split("/").pop();
                    let isAnim = /\.gif$/i.test(name);
                    arr.push({ path: p, name: name, isAnim: isAnim });
                }
                root.allLogos = arr;
            }
        }
    }

    Process {
        id: applyProc
        onExited: Qt.quit()
    }

    PanelWindow {
        id: pickerWin
        visible: true
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: Qt.rgba(0.02, 0.03, 0.05, root.animShown ? 0.65 : 0.0)
        Behavior on color { ColorAnimation { duration: root.dur(200); easing.type: root.easeStd } }

        MouseArea {
            anchors.fill: parent
            onClicked: Qt.quit()
        }

        FocusScope {
            id: mainScope
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, Math.round(1020 * root.winScale))
            height: Math.min(parent.height - 100, Math.round(680 * root.winScale))
            focus: true

            Component.onCompleted: searchBox.forceActiveFocus()

            Rectangle {
                anchors.fill: parent
                radius: root.r(28)
                color: Qt.alpha(root.cBg, root.panelAlpha)
                border.width: 1
                border.color: root.glass(root.cText, root.cardBorderW > 0 ? 0.12 : 0.08)
                clip: true

                opacity: root.animShown ? 1.0 : 0.0
                scale: (!root.animWindow || root.animShown) ? 1.0 : root.mot.openScale
                transform: Translate {
                    y: (!root.animWindow || root.animShown) ? 0 : root.mot.openY
                    Behavior on y { NumberAnimation { duration: root.dur(280); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }
                }
                Behavior on opacity { NumberAnimation { duration: root.dur(200); easing.type: root.easeStd } }
                Behavior on scale { NumberAnimation { duration: root.dur(300); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(20 * root.densK)
                    spacing: Math.round(14 * root.densK)

                    // --- ВЕРХНЯЯ ПАНЕЛЬ ---
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        // Заголовок-бейдж с количеством
                        Rectangle {
                            Layout.preferredWidth: titleRow.implicitWidth + 24
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: root.glass(root.accent, 0.16)
                            border.width: 1
                            border.color: root.glass(root.accent, 0.35)

                            Row {
                                id: titleRow
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "\uf03e"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(13)
                                    color: root.accent
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Fastfetch Logos"
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(12)
                                    font.bold: true
                                    color: root.cText
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: countTxt.implicitWidth + 12
                                    height: 20
                                    radius: root.r(10)
                                    color: root.accent
                                    Text {
                                        id: countTxt
                                        anchors.centerIn: parent
                                        text: root.filteredLogos.length
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(10)
                                        font.bold: true
                                        color: root.onAccent
                                    }
                                }
                            }
                        }

                        // Кнопки фильтрации: ALL / STATIC / ANIMATED
                        Repeater {
                            model: [
                                { id: "all",    label: "All",      icon: "" },
                                { id: "static", label: "Static",   icon: "\uf03e" },
                                { id: "anim",   label: "Animated", icon: "\uf03d" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: root.filterMode === modelData.id

                                Layout.preferredWidth: tabRow.implicitWidth + 24
                                Layout.preferredHeight: 38
                                radius: root.r(19)
                                color: active ? root.accent : (tabMa.containsMouse ? root.glass(root.cText, 0.08) : root.glass(root.cSurface, 0.65))
                                border.width: 1
                                border.color: active ? root.accent : root.glass(root.cText, 0.06)
                                scale: tabMa.pressed ? 0.95 : 1.0
                                Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                Behavior on scale { NumberAnimation { duration: root.dur(110) } }

                                Row {
                                    id: tabRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        visible: modelData.icon !== ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(11)
                                        color: active ? root.onAccent : root.cTextDim
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(12)
                                        font.bold: active
                                        color: active ? root.onAccent : root.cText
                                    }
                                }

                                MouseArea {
                                    id: tabMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.filterMode = modelData.id;
                                        root.selectedIdx = 0;
                                    }
                                }
                            }
                        }

                        // Строка поиска
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: root.glass(root.cSurface, 0.72)
                            border.width: searchBox.activeFocus ? 1.5 : 1
                            border.color: searchBox.activeFocus ? root.accent : root.glass(root.cText, 0.08)
                            Behavior on border.color { ColorAnimation { duration: root.dur(140) } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 8

                                Text {
                                    text: "\uf002"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(12)
                                    color: searchBox.activeFocus ? root.accent : root.cTextDim
                                }

                                TextInput {
                                    id: searchBox
                                    Layout.fillWidth: true
                                    focus: true
                                    text: root.searchQuery
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(12)
                                    color: root.cText
                                    clip: true
                                    onTextChanged: root.searchQuery = text

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Filter logos..."
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(12)
                                        color: root.cTextDim
                                        opacity: 0.7
                                        visible: searchBox.text === ""
                                    }

                                    Keys.onEscapePressed: {
                                        if (root.searchQuery !== "") root.searchQuery = "";
                                        else Qt.quit();
                                    }
                                    Keys.onReturnPressed: {
                                        if (root.filteredLogos.length > 0) root.applyLogo(root.filteredLogos[root.selectedIdx]);
                                    }
                                    Keys.onEnterPressed: {
                                        if (root.filteredLogos.length > 0) root.applyLogo(root.filteredLogos[root.selectedIdx]);
                                    }
                                    Keys.onRightPressed: {
                                        if (root.filteredLogos.length > 0) root.selectedIdx = Math.min(root.filteredLogos.length - 1, root.selectedIdx + 1);
                                    }
                                    Keys.onLeftPressed: {
                                        if (root.filteredLogos.length > 0) root.selectedIdx = Math.max(0, root.selectedIdx - 1);
                                    }
                                    Keys.onDownPressed: {
                                        if (root.filteredLogos.length > 0) {
                                            let cols = Math.max(1, Math.floor(logoGrid.width / logoGrid.cellWidth));
                                            root.selectedIdx = Math.min(root.filteredLogos.length - 1, root.selectedIdx + cols);
                                        }
                                    }
                                    Keys.onUpPressed: {
                                        if (root.filteredLogos.length > 0) {
                                            let cols = Math.max(1, Math.floor(logoGrid.width / logoGrid.cellWidth));
                                            root.selectedIdx = Math.max(0, root.selectedIdx - cols);
                                        }
                                    }
                                }
                            }
                        }

                        // Открыть папку logos в файловом менеджере
                        Rectangle {
                            Layout.preferredWidth: folderRow.implicitWidth + 24
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: folderMa.containsMouse ? root.glass(root.accent, 0.18) : root.glass(root.cSurface, 0.65)
                            border.width: 1
                            border.color: folderMa.containsMouse ? root.accent : root.glass(root.cText, 0.06)
                            scale: folderMa.pressed ? 0.95 : 1.0
                            Behavior on color { ColorAnimation { duration: root.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(110) } }

                            Row {
                                id: folderRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text { anchors.verticalCenter: parent.verticalCenter; text: "\uf067"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: root.fs(11); color: root.accent }
                                Text { anchors.verticalCenter: parent.verticalCenter; text: "Add"; font.family: root.fontUi; font.pixelSize: root.fs(12); font.bold: true; color: root.cText }
                            }

                            MouseArea {
                                id: folderMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["xdg-open", root.logosDir]);
                                    Qt.quit();
                                }
                            }
                        }

                        // Закрыть
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: root.r(19)
                            color: closeMa.containsMouse ? root.glass(root.cDanger, 0.22) : root.glass(root.cSurface, 0.65)
                            border.width: 1
                            border.color: closeMa.containsMouse ? root.cDanger : root.glass(root.cText, 0.06)
                            scale: closeMa.pressed ? 0.92 : 1.0
                            Behavior on color { ColorAnimation { duration: root.dur(140) } }
                            Behavior on scale { NumberAnimation { duration: root.dur(110) } }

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

                    // --- СЕТКА ПРЕВЬЮ ЛОГОТИПОВ ---
                    GridView {
                        id: logoGrid
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        cellWidth: Math.floor(width / Math.max(2, Math.floor(width / 192)))
                        cellHeight: 212
                        model: root.filteredLogos
                        currentIndex: root.selectedIdx

                        ScrollBar.vertical: ScrollBar {
                            width: 4
                            policy: ScrollBar.AsNeeded
                            contentItem: Rectangle {
                                radius: 2
                                color: root.glass(root.accent, 0.45)
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            visible: root.filteredLogos.length === 0
                            spacing: 8
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "\uf115"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 32
                                color: root.cTextDim
                                opacity: 0.5
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "No logos found in fastfetch/logos"
                                font.family: root.fontUi
                                font.pixelSize: root.fs(13)
                                color: root.cTextDim
                            }
                        }

                        delegate: Item {
                            id: cardSlot
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === root.selectedIdx
                            readonly property string fileUrl: "file://" + modelData.path.replace(/#/g, "%23")

                            width: logoGrid.cellWidth
                            height: logoGrid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 6
                                radius: root.r(20)
                                color: isSel ? root.glass(root.accent, 0.14) : root.glass(root.cSurface, 0.58)
                                border.width: isSel ? 1.5 : 1
                                border.color: isSel ? root.accent : root.glass(root.cText, 0.06)
                                scale: (root.hoverFx && isSel) ? 1.02 : 1.0
                                Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                Behavior on border.color { ColorAnimation { duration: root.dur(140) } }
                                Behavior on scale { NumberAnimation { duration: root.dur(160); easing.type: root.easeStd } }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 8

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: root.r(14)
                                        color: root.glass(root.cBg, 0.62)
                                        clip: true

                                        // Статичное превью
                                        Image {
                                            anchors.fill: parent
                                            visible: !cardSlot.modelData.isAnim
                                            source: cardSlot.modelData.isAnim ? "" : cardSlot.fileUrl
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            sourceSize: Qt.size(256, 256)
                                        }

                                        // Живое анимированное превью для GIF
                                        AnimatedImage {
                                            anchors.fill: parent
                                            visible: cardSlot.modelData.isAnim
                                            source: cardSlot.modelData.isAnim ? cardSlot.fileUrl : ""
                                            fillMode: Image.PreserveAspectCrop
                                            playing: cardSlot.modelData.isAnim && cardSlot.visible
                                            asynchronous: true
                                        }

                                        // Бейдж типа файла (GIF / IMG)
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 8
                                            width: typeLbl.implicitWidth + 12
                                            height: 20
                                            radius: root.r(10)
                                            color: cardSlot.modelData.isAnim ? root.accent : root.glass(root.cBg, 0.78)

                                            Text {
                                                id: typeLbl
                                                anchors.centerIn: parent
                                                text: cardSlot.modelData.isAnim ? "GIF" : "IMG"
                                                font.family: root.fontUi
                                                font.pixelSize: root.fs(9)
                                                font.bold: true
                                                color: cardSlot.modelData.isAnim ? root.onAccent : root.cText
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: cardSlot.modelData.name
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(11)
                                        font.bold: isSel
                                        color: isSel ? root.accent : root.cText
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.selectedIdx = index
                                    onClicked: root.applyLogo(cardSlot.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
