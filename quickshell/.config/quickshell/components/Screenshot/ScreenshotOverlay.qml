import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"

Item {
    id: root
    focus: true

    signal requestQuit()

    // Режимы: "region", "window", "screen", "color"
    property string mode: "region"

    // Параметры из Settings -> Screenshot (screenshot.json)
    property string defaultMode: "region"
    property bool followSystemStyle: true
    property bool followSystemMotion: true
    property real backdropDim: 0.48
    property bool showCrosshair: true
    property bool showLoupe: true
    property bool showDimensionBadge: true
    property bool showShortcutHints: true
    property string dockPosition: "bottom"
    property bool captureFlash: true
    property bool copyToClipboard: true
    property bool saveToFile: true
    property bool includeCursor: false
    property bool playShutterSound: true
    property bool showNotification: true
    property bool quickPrefsOpen: false

    // Параметры из Settings -> Appearance & Motion (devx-ui.json)
    property string uiStylePreset: "oneui"
    property string uiColorMode: "light"
    property int uiAutoDarkFrom: 19
    property int uiAutoDarkTo: 7
    property string uiAccentMode: "custom"
    property color uiCustomAccent: "#b6e740"
    property bool uiDynamicColor: false
    property real uiRadiusOverride: -1
    property real uiOpacityOverride: -1
    property real uiFontScale: 0.85
    property bool uiSolidSurfaces: false
    property real uiAnimSpeed: 1.0
    property bool uiReduceMotion: false

    // Вычисленные токены оформления (1:1 с Settings)
    readonly property bool isLight: {
        if (!followSystemStyle) return false;
        if (uiColorMode === "light") return true;
        if (uiColorMode === "dark") return false;
        let h = (new Date()).getHours();
        return (uiAutoDarkFrom > uiAutoDarkTo)
            ? !(h >= uiAutoDarkFrom || h < uiAutoDarkTo)
            : !(h >= uiAutoDarkFrom && h < uiAutoDarkTo);
    }

    readonly property color presetAccentColor: {
        switch (uiStylePreset) {
        case "oneui":    return "#3e91ff";
        case "material": return "#6750a4";
        case "coloros":  return "#1cb36b";
        case "hyperos":  return "#3482ff";
        case "ios":      return "#0a84ff";
        case "nothing":  return "#d71921";
        case "fluent":   return "#4cc2ff";
        case "macos":    return "#0a84ff";
        case "gnome":    return "#3584e4";
        case "kde":      return "#3daee9";
        case "lite":     return "#22c55e";
        default:         return Theme.accentPrimary;
        }
    }

    readonly property color accent: {
        if (!followSystemStyle) return Theme.accentPrimary;
        if (uiAccentMode === "custom") return uiCustomAccent;
        if (uiAccentMode === "preset" || uiAccentMode === "style") {
            return uiStylePreset === "system" ? Theme.accentPrimary : presetAccentColor;
        }
        return Theme.accentPrimary;
    }

    readonly property real surfaceAlpha: {
        if (!followSystemStyle) return 0.94;
        if (uiSolidSurfaces) return 1.0;
        if (uiOpacityOverride >= 0) {
            return uiOpacityOverride > 1.0
                ? Math.max(0.12, Math.min(1.0, 1.0 - uiOpacityOverride / 100.0))
                : Math.max(0.12, Math.min(1.0, uiOpacityOverride));
        }
        if (uiStylePreset === "ios") return 0.78;
        if (uiStylePreset === "macos") return 0.85;
        if (uiStylePreset === "fluent") return 0.93;
        return 0.96;
    }

    readonly property color baseCardTint: {
        let base = isLight ? Qt.rgba(0.985, 0.982, 0.976, 1.0) : Qt.rgba(0.08, 0.09, 0.12, 1.0);
        if (followSystemStyle && uiDynamicColor) {
            const h = Math.max(0, accent.hslHue);
            return isLight ? Qt.hsla(h, 0.34, 0.92, 1.0) : Qt.hsla(h, 0.22, 0.145, 1.0);
        }
        return base;
    }

    readonly property color bgCard: Qt.rgba(baseCardTint.r, baseCardTint.g, baseCardTint.b, surfaceAlpha)
    readonly property color bgSubtle: {
        if (followSystemStyle && uiDynamicColor) {
            const h = Math.max(0, accent.hslHue);
            return isLight ? Qt.hsla(h, 0.38, 0.965, 0.94) : Qt.hsla(h, 0.20, 0.085, 0.88);
        }
        return isLight ? Qt.rgba(0.945, 0.953, 0.968, 0.94) : Qt.rgba(0.12, 0.14, 0.19, 0.85);
    }
    readonly property color borderCard: isLight ? Qt.rgba(0.06, 0.08, 0.12, 0.12) : Qt.rgba(1.0, 1.0, 1.0, 0.12)
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, isLight ? 0.22 : 0.18)
    readonly property color accentSoftHover: Qt.rgba(accent.r, accent.g, accent.b, isLight ? 0.32 : 0.26)
    readonly property color fg: isLight ? "#111318" : "#F3F4F6"
    readonly property color fgMuted: isLight ? "#5F6674" : "#9CA3AF"
    readonly property bool accentIsLight: (0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b) > 0.58
    readonly property color onAccentColor: accentIsLight ? "#111318" : "#FFFFFF"

    readonly property real presetRadiusMul: {
        switch (uiStylePreset) {
        case "system":   return 0.48;
        case "oneui":    return 1.0;
        case "material": return 1.2;
        case "coloros":  return 1.1;
        case "hyperos":  return 1.05;
        case "ios":      return 1.1;
        case "nothing":  return 0.7;
        case "fluent":   return 0.32;
        case "macos":    return 0.55;
        case "gnome":    return 0.55;
        case "kde":      return 0.25;
        case "lite":     return 0.35;
        default:         return 1.0;
        }
    }

    readonly property int cardRadius: {
        if (!followSystemStyle) return 18;
        let rm = uiRadiusOverride >= 0 ? uiRadiusOverride : presetRadiusMul;
        return Math.max(0, Math.round(24 * rm));
    }
    readonly property int pillRadius: Math.max(4, Math.round(cardRadius * 0.65))
    readonly property string fontSansName: "Sans"

    function dur(ms) {
        if (followSystemMotion && uiReduceMotion) return 0;
        let spd = (followSystemMotion && uiAnimSpeed > 0) ? uiAnimSpeed : 1.0;
        return Math.max(0, Math.round(ms / spd));
    }

    function applyUiJson(raw) {
        if (!raw || raw.trim() === "") return;
        try {
            let u = JSON.parse(raw);
            if (u.stylePreset !== undefined) root.uiStylePreset = String(u.stylePreset);
            if (u.colorMode !== undefined) root.uiColorMode = String(u.colorMode);
            if (u.autoDarkFrom !== undefined) root.uiAutoDarkFrom = Number(u.autoDarkFrom);
            if (u.autoDarkTo !== undefined) root.uiAutoDarkTo = Number(u.autoDarkTo);
            if (u.accentMode !== undefined) root.uiAccentMode = String(u.accentMode);
            if (u.customAccent !== undefined) root.uiCustomAccent = u.customAccent;
            if (u.dynamicColor !== undefined) root.uiDynamicColor = Boolean(u.dynamicColor);
            if (u.radiusOverride !== undefined) root.uiRadiusOverride = Number(u.radiusOverride);
            if (u.opacityOverride !== undefined) root.uiOpacityOverride = Number(u.opacityOverride);
            if (u.fontScale !== undefined) root.uiFontScale = Number(u.fontScale);
            if (u.solidSurfaces !== undefined) root.uiSolidSurfaces = Boolean(u.solidSurfaces);
            if (u.animSpeed !== undefined) root.uiAnimSpeed = Number(u.animSpeed);
            if (u.reduceMotion !== undefined) root.uiReduceMotion = Boolean(u.reduceMotion);
        } catch (e) {}
    }

    function applyShotJson(raw) {
        if (!raw || raw.trim() === "") return;
        try {
            let c = JSON.parse(raw);
            if (c.defaultMode !== undefined) root.defaultMode = String(c.defaultMode);
            if (c.followSystemStyle !== undefined) root.followSystemStyle = Boolean(c.followSystemStyle);
            if (c.followSystemMotion !== undefined) root.followSystemMotion = Boolean(c.followSystemMotion);
            if (c.backdropDim !== undefined) root.backdropDim = Number(c.backdropDim);
            if (c.showCrosshair !== undefined) root.showCrosshair = Boolean(c.showCrosshair);
            if (c.showLoupe !== undefined) root.showLoupe = Boolean(c.showLoupe);
            if (c.showDimensionBadge !== undefined) root.showDimensionBadge = Boolean(c.showDimensionBadge);
            if (c.showShortcutHints !== undefined) root.showShortcutHints = Boolean(c.showShortcutHints);
            if (c.dockPosition !== undefined) root.dockPosition = String(c.dockPosition);
            if (c.captureFlash !== undefined) root.captureFlash = Boolean(c.captureFlash);
            if (c.copyToClipboard !== undefined) root.copyToClipboard = Boolean(c.copyToClipboard);
            if (c.saveToFile !== undefined) root.saveToFile = Boolean(c.saveToFile);
            if (c.includeCursor !== undefined) root.includeCursor = Boolean(c.includeCursor);
            if (c.playShutterSound !== undefined) root.playShutterSound = Boolean(c.playShutterSound);
            if (c.showNotification !== undefined) root.showNotification = Boolean(c.showNotification);
            root.switchMode(root.defaultMode);
        } catch (e) {}
    }

    readonly property string cfgFilePath: Quickshell.env("HOME") + "/.config/quickshell/screenshot.json"
    readonly property string uiCfgFilePath: Quickshell.env("HOME") + "/.config/quickshell/devx-ui.json"

    FileView {
        id: uiCfgView
        path: root.uiCfgFilePath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.applyUiJson(text())
    }

    FileView {
        id: shotCfgView
        path: root.cfgFilePath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.applyShotJson(text())
    }

    Process { id: cfgSaver }

    function saveQuickSettings() {
        let payload = JSON.stringify({
            defaultMode: root.defaultMode,
            followSystemStyle: root.followSystemStyle,
            followSystemMotion: root.followSystemMotion,
            backdropDim: Math.round(root.backdropDim * 100) / 100,
            showCrosshair: root.showCrosshair,
            showLoupe: root.showLoupe,
            showDimensionBadge: root.showDimensionBadge,
            showShortcutHints: root.showShortcutHints,
            dockPosition: root.dockPosition,
            captureFlash: root.captureFlash,
            copyToClipboard: root.copyToClipboard,
            saveToFile: root.saveToFile,
            includeCursor: root.includeCursor,
            playShutterSound: root.playShutterSound,
            showNotification: root.showNotification
        }, null, 2);

        cfgSaver.command = [
            "python3", "-c",
            "import os, sys, pathlib; p = pathlib.Path(os.path.realpath(sys.argv[1])); p.parent.mkdir(parents=True, exist_ok=True); p.write_text(sys.argv[2], encoding='utf-8')",
            root.cfgFilePath,
            payload
        ];
        cfgSaver.running = true;
    }

    // Метаданные монитора и окон Hyprland
    property var windowsList: []
    property int imgWidth: 1920
    property int imgHeight: 1200

    property bool hasSelection: false
    property real selX: 0
    property real selY: 0
    property real selW: 0
    property real selH: 0

    property int hoveredWinIdx: -1
    property bool windowLocked: false
    property string activeWinName: ""

    property string pickedHex: "#FFFFFF"
    property color pickedColor: "#FFFFFF"
    property bool colorCanvasReady: false
    property var loupePixels: []

    property real curX: width / 2
    property real curY: height / 2
    property bool pointerInside: false

    property string dragAction: "none"
    property real dragStartX: 0
    property real dragStartY: 0
    property real origX: 0
    property real origY: 0
    property real origW: 0
    property real origH: 0

    onWidthChanged: {
        if (root.mode === "screen") {
            root.selX = 0;
            root.selW = root.width;
        }
    }
    onHeightChanged: {
        if (root.mode === "screen") {
            root.selY = 0;
            root.selH = root.height;
        }
    }

    Process {
        id: metaLoader
        command: ["cat", "/tmp/devx-shot-meta.json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let obj = JSON.parse(text);
                    root.imgWidth = obj.width || 1920;
                    root.imgHeight = obj.height || 1200;
                    root.windowsList = obj.windows || [];
                    if (root.mode === "window") root.updateHoveredWindow(root.curX, root.curY);
                } catch (e) {}
            }
        }
    }

    property bool actionRunning: false
    property string pendingAction: ""
    property real flashOpacity: 0.0

    Process {
        id: actionProc
        onExited: root.requestQuit()
    }

    SequentialAnimation {
        id: shutterAnim
        NumberAnimation { target: root; property: "flashOpacity"; from: 0.0; to: 0.55; duration: root.dur(55); easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "flashOpacity"; from: 0.55; to: 0.0; duration: root.dur(120); easing.type: Easing.OutCubic }
        ScriptAction { script: root.runActionProcess(root.pendingAction) }
    }

    function scaleRectToImage(rx, ry, rw, rh) {
        let sx = root.width > 0 ? (root.imgWidth / root.width) : 1.0;
        let sy = root.height > 0 ? (root.imgHeight / root.height) : 1.0;
        return {
            x: Math.round(rx * sx),
            y: Math.round(ry * sy),
            w: Math.max(1, Math.round(rw * sx)),
            h: Math.max(1, Math.round(rh * sy))
        };
    }

    function executeAction(act) {
        if (root.actionRunning) return;
        if (act === "cleanup") {
            root.actionRunning = true;
            runActionProcess("cleanup");
            return;
        }
        if (root.mode !== "color" && (!root.hasSelection || root.selW < 2 || root.selH < 2)) {
            noSelFlash.restart();
            return;
        }
        root.actionRunning = true;
        root.pendingAction = act;
        if (root.captureFlash && act === "capture" && root.dur(100) > 0) {
            shutterAnim.restart();
        } else {
            runActionProcess(act);
        }
    }

    function runActionProcess(act) {
        let scriptPath = Quickshell.env("HOME") + "/.config/scripts/screenshot_action.py";
        let envPrefix = [
            "env",
            "DEVX_SHOT_COPY=" + (root.copyToClipboard ? "1" : "0"),
            "DEVX_SHOT_SAVE=" + (root.saveToFile ? "1" : "0"),
            "DEVX_SHOT_CURSOR=" + (root.includeCursor ? "1" : "0"),
            "DEVX_SHOT_SOUND=" + (root.playShutterSound ? "1" : "0"),
            "DEVX_SHOT_NOTIFY=" + (root.showNotification ? "1" : "0")
        ];

        if (act === "cleanup") {
            actionProc.command = envPrefix.concat(["python3", scriptPath, "--action", "cleanup"]);
            actionProc.running = true;
            return;
        }
        if (root.mode === "color") {
            actionProc.command = envPrefix.concat(["python3", scriptPath, "--action", "color", "--hex", root.pickedHex]);
            actionProc.running = true;
            return;
        }

        let r = scaleRectToImage(root.selX, root.selY, root.selW, root.selH);
        actionProc.command = envPrefix.concat([
            "python3", scriptPath,
            "--action", act,
            "--x", String(r.x),
            "--y", String(r.y),
            "--w", String(r.w),
            "--h", String(r.h)
        ]);
        actionProc.running = true;
    }

    function switchMode(newMode) {
        mode = newMode;
        dragAction = "none";
        windowLocked = false;
        hoveredWinIdx = -1;
        activeWinName = "";

        if (newMode === "screen") {
            hasSelection = true;
            selX = 0;
            selY = 0;
            selW = root.width;
            selH = root.height;
        } else if (newMode === "window") {
            hasSelection = false;
            updateHoveredWindow(curX, curY);
        } else if (newMode === "color") {
            hasSelection = false;
            samplePixelAt(curX, curY);
        } else {
            hasSelection = false;
        }
        root.forceActiveFocus();
    }

    function updateHoveredWindow(mx, my) {
        if (root.mode !== "window" || root.windowLocked) return;
        let sx = root.width > 0 ? (root.imgWidth / root.width) : 1.0;
        let sy = root.height > 0 ? (root.imgHeight / root.height) : 1.0;
        let ix = mx * sx;
        let iy = my * sy;

        let found = -1;
        for (let i = 0; i < root.windowsList.length; i++) {
            let w = root.windowsList[i];
            if (ix >= w.x && ix <= w.x + w.w && iy >= w.y && iy <= w.y + w.h) {
                found = i;
                break;
            }
        }
        hoveredWinIdx = found;
        if (found >= 0) {
            let win = root.windowsList[found];
            hasSelection = true;
            selX = win.x / sx;
            selY = win.y / sy;
            selW = win.w / sx;
            selH = win.h / sy;
            activeWinName = win.class || "Window";
        } else {
            hasSelection = false;
            activeWinName = "";
        }
    }

    Canvas {
        id: pixelProbe
        width: root.imgWidth
        height: root.imgHeight
        visible: false
        readonly property string freezeUrl: "file:///tmp/devx-shot-freeze.png"
        Component.onCompleted: loadImage(freezeUrl)
        onImageLoaded: requestPaint()
        onPaint: {
            if (!isImageLoaded(freezeUrl)) return;
            var ctx = getContext("2d");
            ctx.drawImage(freezeUrl, 0, 0, width, height);
            root.colorCanvasReady = true;
            root.samplePixelAt(root.curX, root.curY);
        }
    }

    function samplePixelAt(mx, my) {
        if (!root.colorCanvasReady) return;
        let sx = root.width > 0 ? (root.imgWidth / root.width) : 1.0;
        let sy = root.height > 0 ? (root.imgHeight / root.height) : 1.0;
        let px = Math.max(0, Math.min(root.imgWidth - 1, Math.round(mx * sx)));
        let py = Math.max(0, Math.min(root.imgHeight - 1, Math.round(my * sy)));
        try {
            let ctx = pixelProbe.getContext("2d");
            if (root.showLoupe) {
                let x0 = Math.max(0, Math.min(root.imgWidth - 9, px - 4));
                let y0 = Math.max(0, Math.min(root.imgHeight - 9, py - 4));
                let block = ctx.getImageData(x0, y0, 9, 9).data;
                let grid = [];
                for (let dy = -4; dy <= 4; dy++) {
                    for (let dx = -4; dx <= 4; dx++) {
                        let gx = Math.max(0, Math.min(root.imgWidth - 1, px + dx)) - x0;
                        let gy = Math.max(0, Math.min(root.imgHeight - 1, py + dy)) - y0;
                        let idx = (gy * 9 + gx) * 4;
                        let r = block[idx], g = block[idx + 1], b = block[idx + 2];
                        let col = Qt.rgba(r / 255.0, g / 255.0, b / 255.0, 1.0);
                        grid.push(col);
                        if (dx === 0 && dy === 0) {
                            let hex = "#" + ((1 << 24) + (r << 16) + (g << 8) + b).toString(16).slice(1).toUpperCase();
                            root.pickedHex = hex;
                            root.pickedColor = col;
                        }
                    }
                }
                root.loupePixels = grid;
            } else {
                let d = ctx.getImageData(px, py, 1, 1).data;
                let hex = "#" + ((1 << 24) + (d[0] << 16) + (d[1] << 8) + d[2]).toString(16).slice(1).toUpperCase();
                root.pickedHex = hex;
                root.pickedColor = Qt.rgba(d[0] / 255.0, d[1] / 255.0, d[2] / 255.0, 1.0);
            }
        } catch (e) {}
    }

    function hitTestHandle(mx, my) {
        if (root.mode !== "region" || !root.hasSelection) return "none";
        let pad = 10;
        let x1 = root.selX, y1 = root.selY;
        let x2 = root.selX + root.selW, y2 = root.selY + root.selH;
        let xm = (x1 + x2) / 2, ym = (y1 + y2) / 2;

        if (Math.abs(mx - x1) <= pad && Math.abs(my - y1) <= pad) return "nw";
        if (Math.abs(mx - x2) <= pad && Math.abs(my - y1) <= pad) return "ne";
        if (Math.abs(mx - x2) <= pad && Math.abs(my - y2) <= pad) return "se";
        if (Math.abs(mx - x1) <= pad && Math.abs(my - y2) <= pad) return "sw";
        if (Math.abs(mx - xm) <= pad && Math.abs(my - y1) <= pad) return "n";
        if (Math.abs(mx - x2) <= pad && Math.abs(my - ym) <= pad) return "e";
        if (Math.abs(mx - xm) <= pad && Math.abs(my - y2) <= pad) return "s";
        if (Math.abs(mx - x1) <= pad && Math.abs(my - ym) <= pad) return "w";

        if (mx > x1 && mx < x2 && my > y1 && my < y2) return "move";
        return "none";
    }

    Component.onCompleted: {
        uiCfgView.reload();
        shotCfgView.reload();
        root.forceActiveFocus();
    }

    Keys.onPressed: (e) => {
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            root.executeAction("capture");
            e.accepted = true;
        } else if (e.key === Qt.Key_Escape) {
            if (root.quickPrefsOpen) {
                root.quickPrefsOpen = false;
            } else {
                root.executeAction("cleanup");
            }
            e.accepted = true;
        } else if (e.key === Qt.Key_1) {
            root.switchMode("region");
            e.accepted = true;
        } else if (e.key === Qt.Key_2) {
            root.switchMode("window");
            e.accepted = true;
        } else if (e.key === Qt.Key_3) {
            root.switchMode("screen");
            e.accepted = true;
        } else if (e.key === Qt.Key_4) {
            root.switchMode("color");
            e.accepted = true;
        } else if (e.key === Qt.Key_E) {
            root.executeAction("edit");
            e.accepted = true;
        } else if (e.key === Qt.Key_T) {
            root.executeAction("ocr");
            e.accepted = true;
        } else if (e.key === Qt.Key_Tab) {
            let order = ["region", "window", "screen", "color"];
            let nextIdx = (order.indexOf(root.mode) + 1) % order.length;
            root.switchMode(order[nextIdx]);
            e.accepted = true;
        }
    }

    // 1. Замороженный снимок экрана
    Image {
        id: freezeBg
        anchors.fill: parent
        source: "file:///tmp/devx-shot-freeze.png"
        fillMode: Image.Stretch
        cache: false
        asynchronous: false
    }

    // 2. Затемнение вокруг выделенной области
    Item {
        anchors.fill: parent
        visible: !root.actionRunning

        Rectangle {
            anchors.fill: parent
            visible: !root.hasSelection
            color: Qt.rgba(0.02, 0.03, 0.06, root.backdropDim)
        }
        Rectangle {
            visible: root.hasSelection
            x: 0; y: 0
            width: parent.width
            height: Math.max(0, root.selY)
            color: Qt.rgba(0.02, 0.03, 0.06, root.backdropDim)
        }
        Rectangle {
            visible: root.hasSelection
            x: 0; y: root.selY + root.selH
            width: parent.width
            height: Math.max(0, parent.height - (root.selY + root.selH))
            color: Qt.rgba(0.02, 0.03, 0.06, root.backdropDim)
        }
        Rectangle {
            visible: root.hasSelection
            x: 0; y: root.selY
            width: Math.max(0, root.selX)
            height: Math.max(0, root.selH)
            color: Qt.rgba(0.02, 0.03, 0.06, root.backdropDim)
        }
        Rectangle {
            visible: root.hasSelection
            x: root.selX + root.selW; y: root.selY
            width: Math.max(0, parent.width - (root.selX + root.selW))
            height: Math.max(0, root.selH)
            color: Qt.rgba(0.02, 0.03, 0.06, root.backdropDim)
        }
    }

    // 3. Полноэкранные направляющие прицела
    Canvas {
        id: crosshairGuides
        anchors.fill: parent
        visible: !root.actionRunning && root.showCrosshair && root.pointerInside && root.dragAction === "none" && (root.mode === "region" || root.mode === "color")
        property real mx: root.curX
        property real my: root.curY
        onMxChanged: requestPaint()
        onMyChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.strokeStyle = "rgba(255, 255, 255, 0.42)";
            ctx.lineWidth = 1;
            ctx.setLineDash([4, 4]);

            ctx.beginPath();
            ctx.moveTo(Math.round(mx) + 0.5, 0);
            ctx.lineTo(Math.round(mx) + 0.5, height);
            ctx.stroke();

            ctx.beginPath();
            ctx.moveTo(0, Math.round(my) + 0.5);
            ctx.lineTo(width, Math.round(my) + 0.5);
            ctx.stroke();
        }
    }

    // 4. Рамка выделения + маркеры + плашка размеров в стиле Settings
    Item {
        id: selectionBox
        visible: !root.actionRunning && root.hasSelection && root.selW > 1 && root.selH > 1
        x: root.selX
        y: root.selY
        width: root.selW
        height: root.selH

        Behavior on x { enabled: root.mode === "window" && !root.windowLocked && root.dur(70) > 0; NumberAnimation { duration: root.dur(75); easing.type: Easing.OutCubic } }
        Behavior on y { enabled: root.mode === "window" && !root.windowLocked && root.dur(70) > 0; NumberAnimation { duration: root.dur(75); easing.type: Easing.OutCubic } }
        Behavior on width { enabled: root.mode === "window" && !root.windowLocked && root.dur(70) > 0; NumberAnimation { duration: root.dur(75); easing.type: Easing.OutCubic } }
        Behavior on height { enabled: root.mode === "window" && !root.windowLocked && root.dur(70) > 0; NumberAnimation { duration: root.dur(75); easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            color: "transparent"
            radius: root.mode === "window" ? root.pillRadius + 2 : 3
            border.width: 3
            border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.30)
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            radius: root.mode === "window" ? root.pillRadius : 0
            border.width: 2
            border.color: root.accent
        }

        Repeater {
            model: (root.mode === "region" && root.selW > 16 && root.selH > 16) ? [
                { rx: 0,   ry: 0   },
                { rx: 0.5, ry: 0   },
                { rx: 1,   ry: 0   },
                { rx: 1,   ry: 0.5 },
                { rx: 1,   ry: 1   },
                { rx: 0.5, ry: 1   },
                { rx: 0,   ry: 1   },
                { rx: 0,   ry: 0.5 }
            ] : []
            delegate: Rectangle {
                required property var modelData
                width: 10
                height: 10
                radius: 5
                x: selectionBox.width * modelData.rx - width / 2
                y: selectionBox.height * modelData.ry - height / 2
                color: "#FFFFFF"
                border.width: 2
                border.color: root.accent
            }
        }

        Rectangle {
            id: dimBadge
            readonly property var imgRect: root.scaleRectToImage(root.selX, root.selY, root.selW, root.selH)
            height: 28
            width: dimRow.implicitWidth + 18
            radius: Math.min(10, root.pillRadius)
            color: root.bgCard
            border.width: 1
            border.color: root.borderCard
            x: Math.max(4, Math.min(root.width - width - 4 - selectionBox.x, 0))
            y: selectionBox.y > 38 ? -34 : 10
            visible: root.showDimensionBadge && root.mode !== "screen"

            Row {
                id: dimRow
                anchors.centerIn: parent
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7
                    height: 7
                    radius: 3.5
                    color: root.accent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    font { family: Theme.fontMono; pixelSize: 11; bold: true }
                    color: root.fg
                    text: (root.mode === "window" && root.activeWinName !== "" ? (root.activeWinName + " · ") : "")
                          + dimBadge.imgRect.w + " × " + dimBadge.imgRect.h
                }
            }
        }
    }

    // 5. Интерактивная область мыши
    MouseArea {
        id: canvasMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        cursorShape: {
            if (root.mode === "color") return Qt.CrossCursor;
            if (root.mode === "window") return Qt.PointingHandCursor;
            if (root.mode === "screen") return Qt.ArrowCursor;
            let h = root.dragAction !== "none" ? root.dragAction : root.hitTestHandle(root.curX, root.curY);
            if (h === "nw" || h === "se") return Qt.SizeFDiagCursor;
            if (h === "ne" || h === "sw") return Qt.SizeBDiagCursor;
            if (h === "n" || h === "s") return Qt.SizeVerCursor;
            if (h === "e" || h === "w") return Qt.SizeHorCursor;
            if (h === "move") return Qt.SizeAllCursor;
            return Qt.CrossCursor;
        }

        onEntered: root.pointerInside = true
        onExited: root.pointerInside = false

        onPositionChanged: (mouse) => {
            root.pointerInside = true;
            root.curX = mouse.x;
            root.curY = mouse.y;

            if (root.mode === "color") {
                root.samplePixelAt(mouse.x, mouse.y);
                return;
            }

            if (root.mode === "window") {
                root.updateHoveredWindow(mouse.x, mouse.y);
                return;
            }

            if (root.mode === "region") {
                if (root.showLoupe && root.dragAction === "none") {
                    root.samplePixelAt(mouse.x, mouse.y);
                }
                if (root.dragAction !== "none") {
                    let dx = mouse.x - root.dragStartX;
                    let dy = mouse.y - root.dragStartY;

                    if (root.dragAction === "create") {
                        let nx = Math.min(root.dragStartX, mouse.x);
                        let ny = Math.min(root.dragStartY, mouse.y);
                        let nw = Math.abs(mouse.x - root.dragStartX);
                        let nh = Math.abs(mouse.y - root.dragStartY);
                        root.selX = Math.max(0, nx);
                        root.selY = Math.max(0, ny);
                        root.selW = Math.min(root.width - root.selX, nw);
                        root.selH = Math.min(root.height - root.selY, nh);
                        root.hasSelection = (root.selW > 2 && root.selH > 2);
                    } else if (root.dragAction === "move") {
                        root.selX = Math.max(0, Math.min(root.width - root.origW, root.origX + dx));
                        root.selY = Math.max(0, Math.min(root.height - root.origH, root.origY + dy));
                    } else {
                        let x1 = root.origX;
                        let y1 = root.origY;
                        let x2 = root.origX + root.origW;
                        let y2 = root.origY + root.origH;

                        if (root.dragAction.indexOf("w") !== -1) x1 = Math.min(x2 - 8, Math.max(0, root.origX + dx));
                        if (root.dragAction.indexOf("e") !== -1) x2 = Math.max(x1 + 8, Math.min(root.width, x2 + dx));
                        if (root.dragAction.indexOf("n") !== -1) y1 = Math.min(y2 - 8, Math.max(0, root.origY + dy));
                        if (root.dragAction.indexOf("s") !== -1) y2 = Math.max(y1 + 8, Math.min(root.height, y2 + dy));

                        root.selX = x1;
                        root.selY = y1;
                        root.selW = x2 - x1;
                        root.selH = y2 - y1;
                    }
                }
            }
        }

        onPressed: (mouse) => {
            root.forceActiveFocus();
            if (root.quickPrefsOpen) root.quickPrefsOpen = false;

            if (mouse.button === Qt.RightButton) {
                if (root.mode === "region" && root.hasSelection) {
                    root.hasSelection = false;
                } else if (root.mode === "window" && root.windowLocked) {
                    root.windowLocked = false;
                    root.updateHoveredWindow(mouse.x, mouse.y);
                } else {
                    root.executeAction("cleanup");
                }
                return;
            }

            if (root.mode === "color") {
                root.samplePixelAt(mouse.x, mouse.y);
                root.executeAction("color");
                return;
            }

            if (root.mode === "window") {
                if (root.windowLocked) {
                    root.windowLocked = false;
                    root.updateHoveredWindow(mouse.x, mouse.y);
                } else if (root.hoveredWinIdx >= 0) {
                    root.windowLocked = true;
                }
                return;
            }

            if (root.mode === "region") {
                let hit = root.hitTestHandle(mouse.x, mouse.y);
                root.dragStartX = mouse.x;
                root.dragStartY = mouse.y;
                if (hit !== "none") {
                    root.dragAction = hit;
                    root.origX = root.selX;
                    root.origY = root.selY;
                    root.origW = root.selW;
                    root.origH = root.selH;
                } else {
                    root.dragAction = "create";
                    root.selX = mouse.x;
                    root.selY = mouse.y;
                    root.selW = 0;
                    root.selH = 0;
                    root.hasSelection = false;
                }
            }
        }

        onReleased: (mouse) => {
            if (root.mode === "region" && root.dragAction !== "none") {
                root.dragAction = "none";
                if (root.selW < 4 || root.selH < 4) {
                    root.hasSelection = false;
                }
            }
        }

        onDoubleClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton && root.hasSelection && root.mode !== "color") {
                root.executeAction("capture");
            }
        }
    }

    // 6. Пиксельная лупа 9x9
    Rectangle {
        id: loupeCard
        visible: !root.actionRunning && root.showLoupe && root.pointerInside && root.dragAction === "none"
                 && (root.mode === "color" || (root.mode === "region" && !root.hasSelection))
                 && root.loupePixels.length === 81
        x: (root.curX + 150 > root.width) ? (root.curX - 134) : (root.curX + 20)
        y: (root.curY + 170 > root.height) ? (root.curY - 154) : (root.curY + 20)
        width: 114
        height: 140
        radius: root.pillRadius
        color: root.bgCard
        border.width: 1
        border.color: root.borderCard

        Column {
            anchors.centerIn: parent
            spacing: 7

            Rectangle {
                width: 99
                height: 99
                radius: Math.max(6, root.pillRadius - 4)
                clip: true
                border.width: 1
                border.color: root.borderCard

                Grid {
                    anchors.fill: parent
                    columns: 9
                    rows: 9
                    Repeater {
                        model: root.loupePixels
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            width: 11
                            height: 11
                            color: modelData
                            border.width: index === 40 ? 1.5 : 0
                            border.color: index === 40 ? root.accent : "transparent"
                        }
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 13
                    height: 13
                    radius: 4
                    color: root.pickedColor
                    border.width: 1
                    border.color: root.borderCard
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.pickedHex
                    font { family: Theme.fontMono; pixelSize: 11; bold: true }
                    color: root.fg
                }
            }
        }
    }

    // 7. Верхняя карточка в стиле Settings + быстрые опции
    Rectangle {
        id: topHeaderCard
        visible: !root.actionRunning
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: root.dockPosition === "top" ? undefined : parent.top
        anchors.bottom: root.dockPosition === "top" ? parent.bottom : undefined
        anchors.topMargin: root.dockPosition === "top" ? 0 : 20
        anchors.bottomMargin: root.dockPosition === "top" ? 20 : 0
        height: 44
        width: topHeaderRow.implicitWidth + 20
        radius: root.cardRadius
        color: root.bgCard
        border.width: 1
        border.color: root.borderCard

        Row {
            id: topHeaderRow
            anchors.centerIn: parent
            spacing: 10

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28
                radius: 8
                color: root.accentSoft

                Canvas {
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    property color c: root.accent
                    onCChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, 15, 15);
                        ctx.strokeStyle = c;
                        ctx.lineWidth = 1.6;
                        ctx.beginPath();
                        ctx.moveTo(2, 5); ctx.lineTo(2, 2); ctx.lineTo(5, 2);
                        ctx.moveTo(10, 2); ctx.lineTo(13, 2); ctx.lineTo(13, 5);
                        ctx.moveTo(13, 10); ctx.lineTo(13, 13); ctx.lineTo(10, 13);
                        ctx.moveTo(5, 13); ctx.lineTo(2, 13); ctx.lineTo(2, 10);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.arc(7.5, 7.5, 2.2, 0, Math.PI * 2);
                        ctx.stroke();
                    }
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                Text {
                    text: "Screenshot"
                    font { family: root.fontSansName; pixelSize: 12; bold: true }
                    color: root.fg
                }
                Text {
                    text: root.imgWidth + "×" + root.imgHeight + " · " + (root.saveToFile ? "Save" : "Clipboard only")
                    font { family: root.fontSansName; pixelSize: 10 }
                    color: root.fgMuted
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 20
                color: root.borderCard
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 28
                width: prefsBtnRow.implicitWidth + 16
                radius: 9
                color: root.quickPrefsOpen ? root.accentSoftHover : (prefsMa.containsMouse ? root.accentSoft : "transparent")
                border.width: root.quickPrefsOpen ? 1 : 0
                border.color: root.accent

                Row {
                    id: prefsBtnRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "⚙"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Options"
                        font { family: root.fontSansName; pixelSize: 11; bold: true }
                        color: root.fg
                    }
                }

                MouseArea {
                    id: prefsMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.quickPrefsOpen = !root.quickPrefsOpen
                }
            }
        }
    }

    // Всплывающая панель быстрых опций
    Rectangle {
        visible: !root.actionRunning && root.quickPrefsOpen
        anchors.horizontalCenter: topHeaderCard.horizontalCenter
        anchors.top: root.dockPosition === "top" ? undefined : topHeaderCard.bottom
        anchors.bottom: root.dockPosition === "top" ? topHeaderCard.top : undefined
        anchors.topMargin: 8
        anchors.bottomMargin: 8
        width: 268
        height: quickCol.implicitHeight + 24
        radius: root.cardRadius
        color: root.bgCard
        border.width: 1
        border.color: root.borderCard
        z: 30

        Column {
            id: quickCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            Repeater {
                model: [
                    { key: "showCrosshair", label: "Crosshair guides", val: root.showCrosshair },
                    { key: "showLoupe", label: "Pixel loupe 9×9", val: root.showLoupe },
                    { key: "saveToFile", label: "Save to Pictures", val: root.saveToFile },
                    { key: "copyToClipboard", label: "Copy to clipboard", val: root.copyToClipboard },
                    { key: "includeCursor", label: "Include cursor", val: root.includeCursor }
                ]
                delegate: Item {
                    required property var modelData
                    width: parent.width
                    height: 26

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        font { family: root.fontSansName; pixelSize: 12 }
                        color: root.fg
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 42
                        height: 24
                        radius: 12
                        color: modelData.val ? root.accent : root.bgSubtle
                        border.width: 1
                        border.color: modelData.val ? root.accent : root.borderCard
                        Behavior on color { ColorAnimation { duration: root.dur(140) } }

                        Rectangle {
                            width: 16
                            height: 16
                            radius: 8
                            anchors.verticalCenter: parent.verticalCenter
                            x: modelData.val ? parent.width - width - 4 : 4
                            color: modelData.val ? root.onAccentColor : root.fgMuted
                            Behavior on x { NumberAnimation { duration: root.dur(150); easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root[modelData.key] = !root[modelData.key];
                                root.saveQuickSettings();
                            }
                        }
                    }
                }
            }
        }
    }

    // 8. Основной плавающий док управления
    Rectangle {
        id: bottomDock
        visible: !root.actionRunning
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: root.dockPosition === "bottom" ? parent.bottom : undefined
        anchors.top: root.dockPosition === "top" ? parent.top : undefined
        anchors.bottomMargin: root.dockPosition === "bottom" ? 26 : 0
        anchors.topMargin: root.dockPosition === "top" ? 22 : 0
        height: 54
        width: dockRow.implicitWidth + 22
        radius: root.cardRadius
        color: root.bgCard
        border.width: 1
        border.color: root.borderCard

        property real shakeOffset: 0
        transform: Translate { x: bottomDock.shakeOffset }

        SequentialAnimation {
            id: noSelFlash
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: -8; duration: 45 }
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: 8; duration: 55 }
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: -5; duration: 45 }
            NumberAnimation { target: bottomDock; property: "shakeOffset"; to: 0; duration: 40 }
        }

        Row {
            id: dockRow
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: modesSegRow.implicitWidth + 8
                radius: root.pillRadius
                color: root.bgSubtle
                border.width: 1
                border.color: root.borderCard

                Row {
                    id: modesSegRow
                    anchors.centerIn: parent
                    spacing: 4

                    Repeater {
                        model: [
                            { id: "region", label: "Region", key: "1" },
                            { id: "window", label: "Window", key: "2" },
                            { id: "screen", label: "Screen", key: "3" },
                            { id: "color",  label: "Color",  key: "4" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: root.mode === modelData.id
                            height: 30
                            width: modeItemRow.implicitWidth + 18
                            radius: Math.max(8, root.pillRadius - 3)
                            color: active ? root.accent : (modeMa.containsMouse ? root.accentSoft : "transparent")
                            Behavior on color { ColorAnimation { duration: root.dur(130) } }

                            Row {
                                id: modeItemRow
                                anchors.centerIn: parent
                                spacing: 6

                                Canvas {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14
                                    height: 14
                                    property color iconCol: active ? root.onAccentColor : root.fgMuted
                                    onIconColChanged: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d");
                                        ctx.clearRect(0, 0, 14, 14);
                                        ctx.strokeStyle = iconCol;
                                        ctx.fillStyle = iconCol;
                                        ctx.lineWidth = 1.5;

                                        if (modelData.id === "region") {
                                            ctx.setLineDash([2.5, 2]);
                                            ctx.strokeRect(2, 2, 10, 10);
                                        } else if (modelData.id === "window") {
                                            ctx.strokeRect(1.5, 2.5, 11, 9);
                                            ctx.fillRect(1.5, 2.5, 11, 2.5);
                                        } else if (modelData.id === "screen") {
                                            ctx.strokeRect(1.5, 2, 11, 8);
                                            ctx.beginPath();
                                            ctx.moveTo(4.5, 12);
                                            ctx.lineTo(9.5, 12);
                                            ctx.moveTo(7, 10);
                                            ctx.lineTo(7, 12);
                                            ctx.stroke();
                                        } else if (modelData.id === "color") {
                                            ctx.beginPath();
                                            ctx.arc(7, 7, 4.5, 0, Math.PI * 2);
                                            ctx.stroke();
                                            ctx.beginPath();
                                            ctx.arc(7, 7, 1.6, 0, Math.PI * 2);
                                            ctx.fill();
                                        }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    font { family: root.fontSansName; pixelSize: 12; bold: active }
                                    color: active ? root.onAccentColor : root.fg
                                }

                                Text {
                                    visible: root.showShortcutHints && !active
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.key
                                    font { family: Theme.fontMono; pixelSize: 9 }
                                    color: root.fgMuted
                                    opacity: 0.75
                                }
                            }

                            MouseArea {
                                id: modeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchMode(modelData.id)
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: Math.max(116, statusRow.implicitWidth + 22)
                radius: root.pillRadius
                color: root.bgSubtle
                border.width: 1
                border.color: root.borderCard

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 7

                    Rectangle {
                        visible: root.mode === "color"
                        anchors.verticalCenter: parent.verticalCenter
                        width: 13
                        height: 13
                        radius: 4
                        color: root.pickedColor
                        border.width: 1
                        border.color: root.borderCard
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font { family: Theme.fontMono; pixelSize: 12; bold: root.hasSelection || root.mode === "color" }
                        color: (root.hasSelection || root.mode === "color") ? root.fg : root.fgMuted
                        text: {
                            if (root.mode === "color") return root.pickedHex;
                            if (!root.hasSelection) return "Select area";
                            let r = root.scaleRectToImage(root.selX, root.selY, root.selW, root.selH);
                            if (root.mode === "window" && root.activeWinName !== "") {
                                return root.activeWinName + " · " + r.w + "×" + r.h;
                            }
                            return r.w + " × " + r.h;
                        }
                    }
                }
            }

            Rectangle {
                id: captureBtn
                readonly property bool ready: root.hasSelection || root.mode === "color"
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: capRow.implicitWidth + 26
                radius: 19
                color: ready
                       ? (capMa.containsMouse ? Qt.lighter(root.accent, 1.12) : root.accent)
                       : root.bgSubtle
                border.width: ready ? 0 : 1
                border.color: root.borderCard
                Behavior on color { ColorAnimation { duration: root.dur(130) } }

                Row {
                    id: capRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "✓"
                        font { family: Theme.fontMono; pixelSize: 13; bold: true }
                        color: captureBtn.ready ? root.onAccentColor : root.fgMuted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.mode === "color" ? "Copy HEX" : "Capture"
                        font { family: root.fontSansName; pixelSize: 12; bold: true }
                        color: captureBtn.ready ? root.onAccentColor : root.fgMuted
                    }
                }

                MouseArea {
                    id: capMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: captureBtn.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.executeAction("capture")
                }
            }

            Rectangle {
                visible: root.mode !== "color"
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: editRow.implicitWidth + 22
                radius: 19
                color: editMa.containsMouse ? root.accentSoftHover : root.accentSoft
                opacity: root.hasSelection ? 1.0 : 0.45

                Row {
                    id: editRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "✎"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.isLight ? root.fg : root.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Edit"
                        font { family: root.fontSansName; pixelSize: 12; bold: true }
                        color: root.fg
                    }
                }

                MouseArea {
                    id: editMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.executeAction("edit")
                }
            }

            Rectangle {
                visible: root.mode !== "color"
                anchors.verticalCenter: parent.verticalCenter
                height: 38
                width: ocrRow.implicitWidth + 22
                radius: 19
                color: ocrMa.containsMouse ? root.accentSoftHover : root.accentSoft
                opacity: root.hasSelection ? 1.0 : 0.45

                Row {
                    id: ocrRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "⎘"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.isLight ? root.fg : root.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Text"
                        font { family: root.fontSansName; pixelSize: 12; bold: true }
                        color: root.fg
                    }
                }

                MouseArea {
                    id: ocrMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.executeAction("ocr")
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 36
                width: 36
                radius: 18
                color: closeMa.containsMouse ? Qt.rgba(0.95, 0.25, 0.35, 0.22) : root.bgSubtle
                border.width: 1
                border.color: closeMa.containsMouse ? "#F43F5E" : root.borderCard

                Text {
                    anchors.centerIn: parent
                    text: "×"
                    font { family: root.fontSansName; pixelSize: 16; bold: true }
                    color: closeMa.containsMouse ? "#F43F5E" : root.fg
                }

                MouseArea {
                    id: closeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.executeAction("cleanup")
                }
            }
        }
    }

    // 9. Вспышка затвора
    Rectangle {
        anchors.fill: parent
        color: "#FFFFFF"
        opacity: root.flashOpacity
        visible: opacity > 0.005
        z: 100
    }
}
