pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../services"

Rectangle {
    id: topIsland
    required property var barWindow
    readonly property var ui: barWindow.ui

    readonly property int slotStep: 18
    readonly property int activeIndex: Math.max(0, Math.min(barWindow.maxVisibleWs - 1, barWindow.activeWsId - 1))
    readonly property bool containsPointer: islandHoverHandler.hovered || wsTrackHover.hovered || popupHovered
    readonly property color inkColor: "#08080a"
    readonly property color activeInk: impactActive ? inkColor : ui.uiAccent
    readonly property color activeText: impactActive ? inkColor : ui.uiText
    readonly property real pillRadius: Math.min(8, Math.max(3, barWindow.islandRadius - 5))
    readonly property var winModeIcons: ({ "pin": "\uf08d", "full": "\uf065", "float": "\uf2d2" })

    property int hoveredWsId: -1
    property bool popupHovered: false
    property double _lastWheelMs: 0
    property double _lastCycleWheelMs: 0

    // --- Состояния Katana Slash FX ---
    property real shakeX: 0
    property real slashProgress: -1.0
    property real slashY: 0
    property bool impactActive: false
    property real chromaOffset: 0.0
    property real sheathProgress: -1.0
    property real scanProgress: -1.0
    property string clipMiniStatus: ""

    Component.onDestruction: {
        closePopupTimer.stop();
        clipStatusTimer.stop();
    }

    Connections {
        target: topIsland.barWindow
        function onShownChanged() {
            if (!topIsland.barWindow.shown) {
                topIsland.popupHovered = false;
                topIsland.hoveredWsId = -1;
                closePopupTimer.stop();
            }
        }
    }

    function triggerKatanaSlash(atY: real, withImpact: bool): void {
        if (!ui.uiKatanaFx || !barWindow.shown) return;
        slashY = atY;
        katanaSlashAnim.restart();
        chromaPulseAnim.restart();
        if (withImpact) impactAnim.restart();
    }

    function triggerChromaBurst(): void {
        if (!ui.uiKatanaFx || !barWindow.shown) return;
        chromaPulseAnim.restart();
    }

    function triggerMicroShake(): void {
        if (!ui.uiKatanaFx || !barWindow.shown) return;
        microShakeAnim.restart();
    }

    function triggerSheathGlint(): void {
        if (!ui.uiKatanaFx || !barWindow.shown) return;
        sheathGlintAnim.restart();
    }

    function triggerClipScan(label: string, heavyImpact: bool): void {
        clipMiniStatus = label || "COPY";
        clipStatusTimer.restart();
        if (!ui.uiKatanaFx || !barWindow.shown) return;
        clipScanAnim.restart();
        chromaPulseAnim.restart();
        if (heavyImpact) {
            impactAnim.restart();
            microShakeAnim.restart();
        }
    }

    // Реакция на urgent workspace (Impact Micro-Shake)
    Connections {
        target: SystemState
        function onUrgentWsIdChanged() {
            if (SystemState.urgentWsId > 0) {
                topIsland.triggerMicroShake();
                topIsland.triggerChromaBurst();
            }
        }
    }

    // --- Анимации Katana Slash ---
    SequentialAnimation {
        id: impactAnim
        ScriptAction { script: topIsland.impactActive = true }
        PauseAnimation { duration: 75 }
        ScriptAction { script: topIsland.impactActive = false }
    }

    SequentialAnimation {
        id: chromaPulseAnim
        NumberAnimation { target: topIsland; property: "chromaOffset"; to: 2.6; duration: 32; easing.type: Easing.OutQuad }
        PauseAnimation { duration: 35 }
        NumberAnimation { target: topIsland; property: "chromaOffset"; to: 0.0; duration: 85; easing.type: Easing.OutExpo }
    }

    SequentialAnimation {
        id: microShakeAnim
        NumberAnimation { target: topIsland; property: "shakeX"; to: -2.0; duration: 24 }
        NumberAnimation { target: topIsland; property: "shakeX"; to: 2.0; duration: 24 }
        NumberAnimation { target: topIsland; property: "shakeX"; to: -1.5; duration: 24 }
        NumberAnimation { target: topIsland; property: "shakeX"; to: 1.5; duration: 24 }
        NumberAnimation { target: topIsland; property: "shakeX"; to: 0.0; duration: 24 }
    }

    NumberAnimation {
        id: katanaSlashAnim
        target: topIsland
        property: "slashProgress"
        from: 0.0
        to: 1.0
        duration: Math.max(80, Math.round(140 * Math.max(0.5, topIsland.ui.uiDurMul)))
        easing.type: Easing.OutExpo
        onStopped: topIsland.slashProgress = -1.0
    }

    NumberAnimation {
        id: sheathGlintAnim
        target: topIsland
        property: "sheathProgress"
        from: 0.0
        to: 1.0
        duration: topIsland.ui.uiDur(240)
        easing.type: Easing.OutCubic
        onStopped: topIsland.sheathProgress = -1.0
    }

    NumberAnimation {
        id: clipScanAnim
        target: topIsland
        property: "scanProgress"
        from: 0.0
        to: 1.0
        duration: topIsland.ui.uiDur(260)
        easing.type: Easing.OutQuad
        onStopped: topIsland.scanProgress = -1.0
    }

    Timer {
        id: clipStatusTimer
        interval: 950
        onTriggered: topIsland.clipMiniStatus = ""
    }

    // --- Compact Hyprland Lua dispatchers ---
    function luaStr(val: var): string {
        return "'" + String(val).replace(/\\/g, "\\\\").replace(/'/g, "\\'") + "'";
    }

    function normalizeAddr(raw: string): string {
        return raw.startsWith("0x") ? raw : ("0x" + raw);
    }

    function hyprWorkspace(wsArg: var): void {
        const a = luaStr(wsArg);
        Hyprland.dispatch("function() local d=hl.dsp; local w=d.workspace; if type(w)=='function' or (getmetatable(w) and getmetatable(w).__call) then hl.dispatch(w(" + a + ")) elseif type(w)=='table' then local f=w.focus or w['goto'] or w.switch or w.open or w.set; if f then hl.dispatch(f(" + a + ")) end elseif d.workspace_focus then hl.dispatch(d.workspace_focus(" + a + ")) end end");
    }

    function hyprFocusWindow(addr: string, fallbackWs: int): void {
        const a = luaStr(addr);
        const fb = fallbackWs > 0 ? (" elseif d.workspace then hl.dispatch(d.workspace(" + luaStr(fallbackWs) + "))") : "";
        Hyprland.dispatch("function() local d=hl.dsp; local win=d.window; if type(win)=='table' and win.focus then hl.dispatch(win.focus(" + a + ")) elseif d.focuswindow then hl.dispatch(d.focuswindow(" + a + "))" + fb + " end end");
    }

    function hyprCloseWindow(addr: string): void {
        const a = luaStr(addr);
        Hyprland.dispatch("function() local d=hl.dsp; local win=d.window; if type(win)=='table' and win.close then hl.dispatch(win.close(" + a + ")) elseif d.closewindow then hl.dispatch(d.closewindow(" + a + ")) end end");
    }

    function hyprCycleWindow(dir: string): void {
        const a = dir !== "" ? luaStr(dir) : "";
        Hyprland.dispatch("function() local d=hl.dsp; local win=d.window; if type(win)=='table' and win.cyclenext then hl.dispatch(win.cyclenext(" + a + ")) elseif d.cyclenext then hl.dispatch(d.cyclenext(" + a + ")) end end");
    }

    function handleClipboardModifiers(mouse: var): bool {
        if (mouse.modifiers & Qt.ControlModifier) {
            if (mouse.button === Qt.LeftButton) {
                barWindow.copyActiveWindowMeta();
                return true;
            }
            if (mouse.button === Qt.RightButton) {
                barWindow.smartPaste("up");
                return true;
            }
            if (mouse.button === Qt.MiddleButton) {
                barWindow.captureRegion();
                return true;
            }
        }
        return false;
    }

    Timer {
        id: closePopupTimer
        interval: 220
        onTriggered: {
            if (!topIsland.popupHovered && !wsTrackHover.hovered) {
                topIsland.hoveredWsId = -1;
            }
        }
    }

    function focusClient(item: var): void {
        if (!item) return;
        const rawAddr = item.address || "";
        const waylandWin = item.wayland || null;
        const targetWs = topIsland.hoveredWsId;

        topIsland.popupHovered = false;
        topIsland.hoveredWsId = -1;

        Qt.callLater(() => {
            if (rawAddr !== "") {
                topIsland.hyprFocusWindow("address:" + topIsland.normalizeAddr(rawAddr), targetWs);
            } else if (targetWs > 0) {
                topIsland.hyprWorkspace(targetWs);
            }
            if (waylandWin && typeof waylandWin.activate === "function") {
                waylandWin.activate();
            }
        });
    }

    function closeClient(item: var): void {
        if (!item || !item.address) return;
        topIsland.hyprCloseWindow("address:" + normalizeAddr(item.address));
    }

    // Computed ONLY when popup is actually open (hoveredWsId > 0)
    property var hoveredWindows: []

    function rebuildHoveredWindows(): void {
        const targetWs = hoveredWsId;
        if (targetWs <= 0 || !Hyprland.toplevels || !Hyprland.toplevels.values) {
            if (hoveredWindows.length > 0) hoveredWindows = [];
            return;
        }
        const wins = Hyprland.toplevels.values;
        const focusedAddr = (Hyprland.focusedToplevel && Hyprland.focusedToplevel.address)
                            ? Hyprland.focusedToplevel.address
                            : "";
        const result = [];
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.workspace || w.workspace.id !== targetWs) continue;
            const ipc = w.lastIpcObject;
            const appClass = ipc ? (ipc["class"] || ipc.initialClass || w.appId || "window") : (w.appId || "window");
            const title = w.title || (ipc ? ipc.title : "") || appClass;
            const addr = w.address || (ipc ? ipc.address : "") || "";
            const info = ui.clientInfoForWindow(w);

            result.push({
                "wayland": w.wayland || null,
                "address": addr,
                "appClass": appClass,
                "title": title,
                "glyph": info.glyph !== "" ? info.glyph : "\uf2d0",
                "isFocused": (focusedAddr !== "" && addr === focusedAddr),
                "isFloating": Boolean(ipc && ipc.floating),
                "isFullscreen": Boolean(w.fullscreen && w.fullscreen !== 0)
            });
        }
        hoveredWindows = result;
    }

    onHoveredWsIdChanged: rebuildHoveredWindows()

    Connections {
        target: topIsland.barWindow
        enabled: topIsland.hoveredWsId > 0
        function onWsSnapshotChanged() { topIsland.rebuildHoveredWindows(); }
    }

    // === ИДЕНТИЧНАЯ ГЕОМЕТРИЯ С BarDown_UI (x сохранен для Wayland Region mask) ===
    x: barWindow.shown ? barWindow.islandMargin : barWindow.islandHiddenX
    y: 10
    width: barWindow.islandWidth
    height: (barWindow.maxVisibleWs * slotStep) + 66
    radius: barWindow.islandRadius
    antialiasing: true

    transform: Translate { x: topIsland.shakeX }

    // 1. Матовый чернильный ободок + инверсия Impact Frame
    gradient: Gradient {
        GradientStop { position: 0.0; color: topIsland.activeInk }
        GradientStop { position: 1.0; color: topIsland.impactActive ? topIsland.inkColor : topIsland.ui.uiBorderActive }
    }

    // 5. Хроматическая аберрация клинка (GPU Translate)
    Rectangle {
        visible: topIsland.chromaOffset > 0.05
        width: parent.width
        height: parent.height
        radius: parent.radius
        color: "transparent"
        border.width: 1.5
        border.color: topIsland.ui.cChromaCyan
        antialiasing: true
        z: 1
        transform: Translate { x: -topIsland.chromaOffset }
    }

    Rectangle {
        visible: topIsland.chromaOffset > 0.05
        width: parent.width
        height: parent.height
        radius: parent.radius
        color: "transparent"
        border.width: 1.5
        border.color: topIsland.ui.cChromaPink
        antialiasing: true
        z: 1
        transform: Translate { x: topIsland.chromaOffset }
    }

    // Внутренний чернильный корпус капсулы
    Rectangle {
        id: innerShell
        anchors.fill: parent
        anchors.margins: 1.25
        radius: Math.max(2, parent.radius - 1.25)
        color: topIsland.impactActive ? "#f5f5f7" : topIsland.ui.cInnerBg
        border.width: 0.75
        border.color: topIsland.impactActive ? topIsland.inkColor : topIsland.ui.cInnerBorder
        clip: true
        antialiasing: true
        z: 1

        // Единый TikTok-Edit RGB луч сверху и снизу капсулы
        Rectangle {
            visible: !topIsland.ui.perfMode && topIsland.barWindow.shown
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 2
            z: 15
            opacity: 0.78
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#ff2a6d" }
                GradientStop { position: 0.5; color: topIsland.ui.uiAccent }
                GradientStop { position: 1.0; color: "#05d9e8" }
            }
        }
        Rectangle {
            visible: !topIsland.ui.perfMode && topIsland.barWindow.shown
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1.5
            z: 15
            opacity: 0.55
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#05d9e8" }
                GradientStop { position: 0.5; color: "#ffffff" }
                GradientStop { position: 1.0; color: "#ff2a6d" }
            }
        }

        // 3. Halftone Screentone (фиксированная высота 178 — рисуется 1 раз, без ресайз-перерисовок)
        Canvas {
            id: halftoneCanvas
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 178
            opacity: (topIsland.containsPointer || liquidPill.isMoving) ? (topIsland.ui.isManga ? 0.24 : 0.14) : 0.0
            visible: opacity > 0.01 && !topIsland.ui.perfMode

            property color dotColor: topIsland.ui.uiAccent
            onDotColorChanged: if (visible) requestPaint()
            onVisibleChanged: if (visible) requestPaint()

            Behavior on opacity {
                enabled: !topIsland.ui.perfMode
                NumberAnimation { duration: topIsland.ui.uiDur(160); easing.type: Easing.OutQuad }
            }

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || height <= 0) return;
                ctx.fillStyle = dotColor;
                const step = 5;
                for (let py = 3; py < height; py += step) {
                    const row = Math.round(py / step);
                    const xOff = (row % 2 === 1) ? 2.5 : 0;
                    for (let px = 2; px < width - 2; px += step) {
                        const r = 0.75 + 0.35 * (py / Math.max(1, height));
                        ctx.beginPath();
                        ctx.arc(px + xOff, py, r, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }
        }

        // 4. Световой след рассечения (Katana Slash Line 45°, GPU Translate)
        Item {
            visible: topIsland.slashProgress >= 0.0
            x: 0
            y: topIsland.slashY - 12
            width: 34
            height: 24
            rotation: -45
            z: 18
            transform: Translate { x: -24 + topIsland.slashProgress * (innerShell.width + 48) }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: 6
                radius: 3
                color: topIsland.ui.cSlashGlow
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width + 6
                height: 2
                radius: 1
                color: "#ffffff"
            }
        }

        // 9. Диагональный блик при выезде из ножен (GPU Translate)
        Rectangle {
            visible: topIsland.sheathProgress >= 0.0
            x: -10
            y: 0
            width: parent.width + 20
            height: 10
            rotation: -45
            color: topIsland.ui.cSheathWhite
            z: 17
            transform: Translate { y: -26 + topIsland.sheathProgress * (innerShell.height + 52) }
        }

        // 10. Световой скан при работе с буфером обмена (GPU Translate)
        Rectangle {
            visible: topIsland.scanProgress >= 0.0
            anchors.left: parent.left
            anchors.right: parent.right
            y: 0
            height: 14
            z: 19
            transform: Translate { y: -12 + topIsland.scanProgress * (innerShell.height + 24) }
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: topIsland.ui.cScanAccent }
                GradientStop { position: 0.55; color: "#ffffff" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    HoverHandler {
        id: islandHoverHandler
    }

    scale: topIslandMouse.pressed ? 0.94 : 1.0
    Behavior on scale {
        enabled: !topIsland.ui.perfMode
        NumberAnimation { duration: topIsland.ui.uiDur(110); easing.type: Easing.OutQuad }
    }
    Behavior on x {
        enabled: !topIsland.ui.perfMode
        NumberAnimation { duration: topIsland.ui.uiDur(200); easing.type: topIsland.ui.uiEaseStd }
    }

    WheelHandler {
        target: topIsland
        onWheel: function(event) {
            const now = Date.now();
            if (now - topIsland._lastWheelMs < 60) return;
            topIsland._lastWheelMs = now;
            if (event.angleDelta.y > 0) {
                topIsland.hyprWorkspace("e-1");
            } else if (event.angleDelta.y < 0) {
                topIsland.hyprWorkspace("e+1");
            }
        }
    }

    // Фоновый MouseArea (z: 2 — строго ниже интерактивных элементов z: 10)
    MouseArea {
        id: topIslandMouse
        anchors.fill: parent
        hoverEnabled: false
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        z: 2

        onDoubleClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton && mouse.modifiers === Qt.NoModifier) {
                topIsland.triggerChromaBurst();
                topIsland.barWindow.toggleEmptyWorkspace();
            }
        }

        onClicked: function(mouse) {
            if (topIsland.handleClipboardModifiers(mouse)) return;
            topIsland.triggerChromaBurst();
            if (mouse.button === Qt.MiddleButton) {
                SystemState.runDevxWall();
            } else if (mouse.button === Qt.RightButton) {
                SystemState.togglePowerMenu();
            }
        }
    }

    // --- ТРЕК ВОРКСПЕЙСОВ (z: 10) ---
    Item {
        id: wsTrack
        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: 20
        height: topIsland.barWindow.maxVisibleWs * topIsland.slotStep
        z: 10

        HoverHandler {
            id: wsTrackHover
            onHoveredChanged: {
                if (hovered) closePopupTimer.stop();
                else closePopupTimer.restart();
            }
        }

        // 4. Magnetic Hover Ghost (hidden when transparent)
        Rectangle {
            id: hoverGhostPill
            anchors.horizontalCenter: parent.horizontalCenter
            width: 16
            height: 16
            radius: topIsland.pillRadius
            color: topIsland.ui.uiAccent
            opacity: (topIsland.hoveredWsId > 0 && topIsland.hoveredWsId !== topIsland.barWindow.activeWsId) ? 0.24 : 0.0
            visible: opacity > 0.01
            y: Math.max(0, topIsland.hoveredWsId - 1) * topIsland.slotStep + 1

            Behavior on y {
                enabled: !topIsland.ui.perfMode
                NumberAnimation { duration: topIsland.ui.uiDur(120); easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                enabled: !topIsland.ui.perfMode
                NumberAnimation { duration: topIsland.ui.uiDur(110) }
            }
        }

        // Активная пилюля: zero permanent clip:true at rest; split halves active ONLY during 160ms slash
        Item {
            id: liquidPill
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property int targetY: topIsland.activeIndex * topIsland.slotStep + 1
            readonly property bool isMoving: stretchTimer.running || splitShiftAnim.running
            readonly property bool isSplit: splitOffset > 0.01
            y: 0
            property int prevTargetY: targetY
            property int moveDist: 0
            property real splitOffset: 0.0

            transform: Translate {
                y: liquidPill.targetY
                Behavior on y {
                    enabled: !topIsland.ui.perfMode
                    NumberAnimation {
                        duration: topIsland.ui.uiDur(195)
                        easing.type: topIsland.ui.uiEaseEmph
                        easing.overshoot: Math.max(1.15, topIsland.ui.uiOvershoot)
                    }
                }
            }

            onTargetYChanged: {
                const dist = Math.abs(targetY - prevTargetY);
                moveDist = dist;
                const midY = 8 + (targetY + prevTargetY) * 0.5 + 8;
                prevTargetY = targetY;
                if (dist > 0) {
                    stretchTimer.restart();
                    topIsland.triggerKatanaSlash(midY, dist >= topIsland.slotStep);
                    if (topIsland.ui.uiKatanaFx && topIsland.barWindow.shown) splitShiftAnim.restart();
                }
            }

            Timer {
                id: stretchTimer
                interval: 185
            }

            SequentialAnimation {
                id: splitShiftAnim
                NumberAnimation { target: liquidPill; property: "splitOffset"; to: 3.0; duration: 35; easing.type: Easing.OutQuad }
                NumberAnimation { target: liquidPill; property: "splitOffset"; to: 0.0; duration: topIsland.ui.uiDur(160); easing.type: Easing.OutBack; easing.overshoot: Math.max(1.2, topIsland.ui.uiOvershoot) }
            }

            width: 16
            height: (stretchTimer.running && moveDist > 0)
                    ? Math.min(28, 16 + moveDist * 0.48)
                    : 16

            Behavior on height {
                enabled: !topIsland.ui.perfMode
                NumberAnimation { duration: topIsland.ui.uiDur(150); easing.type: Easing.OutBack; easing.overshoot: 1.1 }
            }

            // Resting solid pill (NO clip: true -> optimal GPU batching)
            Rectangle {
                anchors.fill: parent
                visible: !liquidPill.isSplit
                radius: topIsland.pillRadius
                color: topIsland.activeInk
                antialiasing: true
            }

            // Split halves (active ONLY during 160ms split animation)
            Item {
                visible: liquidPill.isSplit
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.ceil(parent.height / 2)
                clip: true
                x: -liquidPill.splitOffset

                Rectangle {
                    width: liquidPill.width
                    height: liquidPill.height
                    radius: topIsland.pillRadius
                    color: topIsland.activeInk
                    antialiasing: true
                }
            }

            Item {
                visible: liquidPill.isSplit
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.floor(parent.height / 2)
                clip: true
                x: liquidPill.splitOffset

                Rectangle {
                    y: -(liquidPill.height - parent.height)
                    width: liquidPill.width
                    height: liquidPill.height
                    radius: topIsland.pillRadius
                    color: topIsland.activeInk
                    antialiasing: true
                }
            }

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: String(topIsland.barWindow.activeWsId)
                textFormat: Text.PlainText
                font.family: topIsland.ui.uiFontMono
                font.pixelSize: topIsland.ui.fs8
                font.bold: true
                color: topIsland.impactActive ? "#f5f5f7" : topIsland.ui.uiOnAccent
            }
        }

        Repeater {
            model: topIsland.barWindow.maxVisibleWs

            delegate: Item {
                id: wsSlot
                required property int index
                readonly property int wsId: index + 1
                readonly property bool isCurrent: topIsland.barWindow.activeWsId === wsId
                readonly property int winCount: topIsland.barWindow.wsSnapshot.counts[wsId]
                readonly property bool occupied: winCount > 0
                readonly property bool isUrgent: SystemState.urgentWsId === wsId
                readonly property string appGlyph: topIsland.barWindow.wsSnapshot.bestGlyphs[wsId]

                y: index * topIsland.slotStep
                width: 20
                height: topIsland.slotStep

                // Single shared urgent blink animation
                property real urgentAlpha: 1.0
                SequentialAnimation on urgentAlpha {
                    running: wsSlot.isUrgent && !wsSlot.isCurrent && topIsland.barWindow.shown && !topIsland.ui.perfMode
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.2; duration: 280 }
                    NumberAnimation { to: 1.0; duration: 280 }
                    onStopped: wsSlot.urgentAlpha = 1.0
                }

                Text {
                    anchors.centerIn: parent
                    visible: !wsSlot.isCurrent && wsSlot.appGlyph !== ""
                    text: wsSlot.appGlyph
                    textFormat: Text.PlainText
                    font.family: topIsland.ui.uiFontMono
                    font.pixelSize: topIsland.ui.fs10
                    color: topIsland.impactActive ? topIsland.inkColor : (wsSlot.isUrgent ? topIsland.ui.uiAccent : topIsland.ui.uiText)
                    opacity: wsSlot.isUrgent ? wsSlot.urgentAlpha : 0.92
                }

                Rectangle {
                    anchors.centerIn: parent
                    visible: wsSlot.appGlyph === ""
                    width: (wsSlot.winCount > 1) ? 3.5 : (wsSlot.occupied ? 4.5 : 3)
                    height: (wsSlot.winCount > 1) ? Math.min(9, 4 + (wsSlot.winCount - 1) * 1.5) : (wsSlot.occupied ? 4.5 : 3)
                    radius: 1.75
                    color: topIsland.impactActive ? topIsland.inkColor : (wsSlot.isUrgent ? topIsland.ui.uiAccent : (wsSlot.occupied ? topIsland.ui.uiText : topIsland.ui.uiTextDim))
                    opacity: wsSlot.isCurrent ? 0.0 : (wsSlot.isUrgent ? wsSlot.urgentAlpha : (wsSlot.occupied ? 0.85 : 0.45))

                    Behavior on opacity {
                        enabled: !topIsland.ui.perfMode
                        NumberAnimation { duration: topIsland.ui.uiDur(140); easing.type: Easing.OutCubic }
                    }
                    Behavior on height {
                        enabled: !topIsland.ui.perfMode
                        NumberAnimation { duration: topIsland.ui.uiDur(140); easing.type: Easing.OutQuad }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    z: 10

                    onEntered: {
                        closePopupTimer.stop();
                        topIsland.hoveredWsId = wsSlot.wsId;
                    }
                    onExited: {
                        closePopupTimer.restart();
                    }
                    onClicked: function(mouse) {
                        if (topIsland.handleClipboardModifiers(mouse)) return;
                        if (mouse.button === Qt.LeftButton) {
                            topIsland.hoveredWsId = -1;
                            topIsland.hyprWorkspace(wsSlot.wsId);
                        } else if (mouse.button === Qt.MiddleButton) {
                            topIsland.triggerChromaBurst();
                            SystemState.runDevxWall();
                        } else if (mouse.button === Qt.RightButton) {
                            topIsland.triggerChromaBurst();
                            SystemState.togglePowerMenu();
                        }
                    }
                }
            }
        }
    }

    // --- ИНДИКАТОР SPECIAL WORKSPACE (z: 10) ---
    Rectangle {
        id: specialDot
        anchors.top: wsTrack.bottom
        anchors.topMargin: 5
        anchors.horizontalCenter: parent.horizontalCenter
        width: 6
        height: 6
        rotation: 45
        radius: 1.2
        color: topIsland.impactActive ? topIsland.inkColor : (SystemState.hasSpecialWorkspace ? topIsland.ui.uiAccent : topIsland.ui.uiSurface)
        opacity: SystemState.hasSpecialWorkspace ? 1.0 : 0.48
        antialiasing: true
        z: 10

        Behavior on color { enabled: !topIsland.ui.perfMode; ColorAnimation { duration: topIsland.ui.uiDur(160) } }
        Behavior on opacity { enabled: !topIsland.ui.perfMode; NumberAnimation { duration: topIsland.ui.uiDur(160) } }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
                if (topIsland.handleClipboardModifiers(mouse)) return;
                topIsland.triggerChromaBurst();
                SystemState.toggleSpecialWorkspace();
            }
        }
    }

    // 2. Диагональная фаска-насечка клинка (45° Blade Notch)
    Item {
        id: midBladeNotch
        anchors.top: specialDot.bottom
        anchors.topMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: 14
        height: 7
        z: 10

        Rectangle {
            anchors.centerIn: parent
            width: 12
            height: 1.5
            rotation: -45
            radius: 0.75
            antialiasing: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: topIsland.activeInk }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // --- ИНДИКАТОР РЕЖИМА ОКНА И SUBMAP (z: 10) ---
    Item {
        id: winModeBtn
        anchors.top: midBladeNotch.bottom
        anchors.topMargin: 2
        anchors.horizontalCenter: parent.horizontalCenter
        width: 20
        height: 15
        z: 10

        scale: winModeMouse.pressed ? 0.90 : 1.0
        Behavior on scale { enabled: !topIsland.ui.perfMode; NumberAnimation { duration: topIsland.ui.uiDur(90) } }

        Text {
            anchors.centerIn: parent
            text: SystemState.submap !== ""
                  ? "\uf11c"
                  : (topIsland.winModeIcons[SystemState.activeWindowMode] || "\uf009")
            textFormat: Text.PlainText
            font.family: topIsland.ui.uiFontMono
            font.pixelSize: topIsland.ui.fs9
            color: topIsland.impactActive
                   ? topIsland.inkColor
                   : ((SystemState.submap !== "" || SystemState.activeWindowMode !== "tile") ? topIsland.ui.uiAccent : topIsland.ui.uiTextDim)
            opacity: (SystemState.submap !== "" || SystemState.activeWindowMode !== "tile") ? 1.0 : 0.72
        }

        MouseArea {
            id: winModeMouse
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
                if (topIsland.handleClipboardModifiers(mouse)) return;
                topIsland.triggerChromaBurst();
                SystemState.toggleFloating();
            }
        }
    }

    // --- КНОПКА ПЕРЕКЛЮЧЕНИЯ ОКОН (WIN CYCLE) / МИНИ-СТАТУС БУФЕРА (z: 10) ---
    Item {
        id: winCycleBtn
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 5
        anchors.horizontalCenter: parent.horizontalCenter
        width: 22
        height: 16
        z: 10

        scale: winCycleMouse.pressed ? 0.92 : 1.0
        Behavior on scale { enabled: !topIsland.ui.perfMode; NumberAnimation { duration: topIsland.ui.uiDur(90); easing.type: Easing.OutQuad } }

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: topIsland.clipMiniStatus !== "" ? topIsland.clipMiniStatus : "\uf0ec"
            textFormat: Text.PlainText
            font.family: topIsland.ui.uiFontMono
            font.pixelSize: topIsland.clipMiniStatus !== "" ? topIsland.ui.fs6 : topIsland.ui.fs9
            font.bold: topIsland.clipMiniStatus !== ""
            color: topIsland.impactActive
                   ? topIsland.inkColor
                   : (topIsland.clipMiniStatus !== "" ? topIsland.ui.uiAccent : topIsland.ui.uiText)
            opacity: topIsland.clipMiniStatus !== "" ? 1.0 : 0.80
        }

        WheelHandler {
            target: winCycleBtn
            onWheel: function(event) {
                const now = Date.now();
                if (now - topIsland._lastCycleWheelMs < 60) return;
                topIsland._lastCycleWheelMs = now;
                if (event.angleDelta.y > 0) topIsland.hyprCycleWindow("prev");
                else topIsland.hyprCycleWindow("");
            }
        }

        MouseArea {
            id: winCycleMouse
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: function(mouse) {
                if (topIsland.handleClipboardModifiers(mouse)) return;
                topIsland.triggerChromaBurst();
                if (mouse.button === Qt.RightButton) topIsland.hyprCycleWindow("prev");
                else topIsland.hyprCycleWindow("");
            }
        }
    }

    // =========================================================================
    // 10. МАНГА-ПАНЕЛЬ ЖИВОГО ПРЕВЬЮ ОКОН (LAZY-LOADED ONLY WHEN VISIBLE)
    // =========================================================================
    PopupWindow {
        id: wsPreviewPopup
        anchor.window: topIsland.barWindow
        anchor.rect.x: topIsland.barWindow.islandMargin + topIsland.barWindow.islandWidth - 1
        anchor.rect.y: Math.max(8, 18 + (Math.max(1, topIsland.hoveredWsId) - 1) * topIsland.slotStep - 6)

        implicitWidth: popupLoader.active ? (popupLoader.implicitWidth + 4) : 222
        implicitHeight: popupLoader.active ? (popupLoader.implicitHeight + 4) : 56
        visible: topIsland.hoveredWsId > 0 && topIsland.barWindow.shown
        color: "transparent"

        Loader {
            id: popupLoader
            active: wsPreviewPopup.visible
            sourceComponent: Component {
                Item {
                    id: popupWrap
                    readonly property int winCount: topIsland.hoveredWindows.length
                    readonly property int cols: Math.max(1, Math.min(2, winCount))
                    readonly property bool isActiveWs: topIsland.hoveredWsId === topIsland.barWindow.activeWsId
                    implicitWidth: winCount > 0 ? (cols * 172 + (cols - 1) * 6 + 18) : 218
                    implicitHeight: popupCol.implicitHeight + 18
                    width: implicitWidth
                    height: implicitHeight

                    // Жёсткая манга-подложка (+2, +2)
                    Rectangle {
                        visible: topIsland.ui.isManga
                        x: 2
                        y: 2
                        width: popupCard.width
                        height: popupCard.height
                        radius: popupCard.radius
                        color: topIsland.ui.cPopupMangaShadow
                    }

                    Rectangle {
                        id: popupCard
                        anchors.fill: parent
                        radius: topIsland.ui.isManga ? topIsland.ui.uiRad(12) : topIsland.ui.uiRad(16)
                        color: topIsland.ui.cPopupBg
                        border.width: topIsland.ui.isManga ? 1.5 : 1
                        border.color: popupWrap.isActiveWs ? topIsland.ui.uiAccent : topIsland.ui.uiBorderActive
                        clip: true
                        antialiasing: true

                        // Угловой манга-скринтон (рисуется 1 раз при загрузке, без Math.sqrt в цикле)
                        Canvas {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            width: 84
                            height: 44
                            visible: topIsland.ui.isManga && !topIsland.ui.perfMode
                            Component.onCompleted: if (visible) requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                if (!visible || width <= 0 || height <= 0) return;
                                ctx.fillStyle = topIsland.ui.uiAccent;
                                const step = 6;
                                const maxDSq = width * width + height * height;
                                for (let py = 4; py < height; py += step) {
                                    const xOff = (Math.round(py / step) % 2 === 1) ? 3 : 0;
                                    const pySq = py * py;
                                    for (let px = 0; px < width - 3; px += step) {
                                        const dx = width - (px + xOff);
                                        const k = Math.max(0, 1.0 - (dx * dx + pySq) / maxDSq);
                                        if (k > 0.18) {
                                            ctx.globalAlpha = 0.14 * k;
                                            ctx.beginPath();
                                            ctx.arc(px + xOff, py, 1.0, 0, Math.PI * 2);
                                            ctx.fill();
                                        }
                                    }
                                }
                            }
                        }

                        HoverHandler {
                            onHoveredChanged: {
                                topIsland.popupHovered = hovered;
                                if (hovered) closePopupTimer.stop();
                                else closePopupTimer.restart();
                            }
                        }

                        ColumnLayout {
                            id: popupCol
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
                            spacing: 7

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Rectangle {
                                    Layout.preferredHeight: 19
                                    Layout.preferredWidth: wsBadgeTxt.implicitWidth + 10
                                    radius: topIsland.ui.isManga ? 4 : 6
                                    color: popupWrap.isActiveWs ? topIsland.ui.uiAccent : topIsland.ui.uiSurface
                                    border.width: topIsland.ui.isManga ? 1 : 0
                                    border.color: topIsland.ui.uiAccent

                                    Text {
                                        id: wsBadgeTxt
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: "WS 0" + Math.max(1, topIsland.hoveredWsId)
                                        textFormat: Text.PlainText
                                        font.family: topIsland.ui.uiFontMono
                                        font.pixelSize: topIsland.ui.fs9
                                        font.bold: true
                                        color: popupWrap.isActiveWs ? topIsland.ui.uiOnAccent : topIsland.ui.uiText
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: popupWrap.winCount > 0
                                          ? (popupWrap.winCount + (popupWrap.winCount === 1 ? " WIN" : " WINS"))
                                          : "EMPTY"
                                    textFormat: Text.PlainText
                                    font.family: topIsland.ui.uiFontMono
                                    font.pixelSize: topIsland.ui.fs8
                                    font.bold: true
                                    color: topIsland.ui.uiTextDim
                                }

                                Rectangle {
                                    Layout.preferredHeight: 19
                                    Layout.preferredWidth: copyListTxt.implicitWidth + 10
                                    radius: topIsland.ui.isManga ? 4 : 6
                                    color: copyListMouse.containsMouse ? topIsland.ui.cAccentHoverTint : topIsland.ui.uiCard
                                    border.width: 1
                                    border.color: copyListMouse.containsMouse ? topIsland.ui.uiAccent : topIsland.ui.uiBorderDefault

                                    Text {
                                        id: copyListTxt
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: "COPY LIST"
                                        textFormat: Text.PlainText
                                        font.family: topIsland.ui.uiFontMono
                                        font.pixelSize: topIsland.ui.fs7
                                        font.bold: true
                                        color: copyListMouse.containsMouse ? topIsland.ui.uiAccent : topIsland.ui.uiTextDim
                                    }

                                    MouseArea {
                                        id: copyListMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: topIsland.barWindow.copyWorkspaceList(topIsland.hoveredWsId, topIsland.hoveredWindows)
                                    }
                                }

                                Rectangle {
                                    Layout.preferredHeight: 19
                                    Layout.preferredWidth: goWsTxt.implicitWidth + 10
                                    radius: topIsland.ui.isManga ? 4 : 6
                                    color: goWsMouse.containsMouse ? topIsland.ui.uiSurface : topIsland.ui.uiCard
                                    border.width: 1
                                    border.color: goWsMouse.containsMouse ? topIsland.ui.uiAccent : topIsland.ui.uiBorderDefault

                                    Text {
                                        id: goWsTxt
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: "OPEN ↗"
                                        textFormat: Text.PlainText
                                        font.family: topIsland.ui.uiFontMono
                                        font.pixelSize: topIsland.ui.fs7
                                        font.bold: true
                                        color: goWsMouse.containsMouse ? topIsland.ui.uiAccent : topIsland.ui.uiTextDim
                                    }

                                    MouseArea {
                                        id: goWsMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const target = topIsland.hoveredWsId;
                                            topIsland.popupHovered = false;
                                            topIsland.hoveredWsId = -1;
                                            if (target > 0) Qt.callLater(() => topIsland.hyprWorkspace(target));
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: topIsland.ui.uiAccent }
                                    GradientStop { position: 0.7; color: topIsland.ui.uiBorderDefault }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }

                            Grid {
                                Layout.fillWidth: true
                                columns: 2
                                spacing: 6
                                visible: popupWrap.winCount > 0

                                Repeater {
                                    model: topIsland.hoveredWindows

                                    delegate: Rectangle {
                                        id: winThumbCard
                                        required property var modelData
                                        readonly property bool isHot: modelData.isFocused || thumbMouse.containsMouse

                                        width: 172
                                        height: 118
                                        radius: topIsland.ui.isManga ? 6 : 10
                                        color: topIsland.ui.uiCard
                                        border.width: isHot ? 1.5 : 1
                                        border.color: isHot ? topIsland.ui.uiAccent : topIsland.ui.uiBorderDefault

                                        scale: thumbMouse.pressed ? 0.97 : 1.0
                                        Behavior on scale { enabled: !topIsland.ui.perfMode; NumberAnimation { duration: topIsland.ui.uiDur(90) } }

                                        Item {
                                            id: previewBox
                                            anchors { left: parent.left; right: parent.right; top: parent.top }
                                            height: 92
                                            clip: true

                                            Text {
                                                anchors.centerIn: parent
                                                visible: !liveView.hasContent
                                                text: winThumbCard.modelData.glyph
                                                textFormat: Text.PlainText
                                                font.family: topIsland.ui.uiFontMono
                                                font.pixelSize: 24
                                                color: topIsland.ui.uiTextDim
                                                opacity: 0.65
                                            }

                                            ScreencopyView {
                                                id: liveView
                                                anchors.fill: parent
                                                captureSource: winThumbCard.modelData.wayland
                                                live: wsPreviewPopup.visible && !topIsland.ui.perfMode
                                                constraintSize: Qt.size(172, 92)
                                                visible: hasContent
                                            }

                                            Rectangle {
                                                visible: winThumbCard.modelData.isFocused || winThumbCard.modelData.isFloating || winThumbCard.modelData.isFullscreen
                                                anchors { left: parent.left; top: parent.top; margins: 5 }
                                                height: 14
                                                width: badgeTxt.implicitWidth + 8
                                                radius: 3
                                                color: winThumbCard.modelData.isFocused ? topIsland.ui.uiAccent : topIsland.ui.uiBg
                                                border.width: 1
                                                border.color: winThumbCard.modelData.isFocused ? topIsland.ui.uiAccent : topIsland.ui.uiBorderDefault
                                                z: 4

                                                Text {
                                                    id: badgeTxt
                                                    anchors.fill: parent
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    text: winThumbCard.modelData.isFullscreen
                                                          ? "FULL"
                                                          : (winThumbCard.modelData.isFloating ? "FLOAT" : "FOCUS")
                                                    textFormat: Text.PlainText
                                                    font.family: topIsland.ui.uiFontMono
                                                    font.pixelSize: 7
                                                    font.bold: true
                                                    color: winThumbCard.modelData.isFocused ? topIsland.ui.uiOnAccent : topIsland.ui.uiText
                                                }
                                            }
                                        }

                                        Rectangle {
                                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                            height: 26
                                            color: thumbMouse.containsMouse ? topIsland.ui.uiSurface : topIsland.ui.uiBg

                                            RowLayout {
                                                anchors { fill: parent; leftMargin: 7; rightMargin: 6 }
                                                spacing: 5

                                                Text {
                                                    text: winThumbCard.modelData.glyph
                                                    textFormat: Text.PlainText
                                                    font.family: topIsland.ui.uiFontMono
                                                    font.pixelSize: 10
                                                    color: winThumbCard.isHot ? topIsland.ui.uiAccent : topIsland.ui.uiTextDim
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: winThumbCard.modelData.title
                                                    textFormat: Text.PlainText
                                                    font.family: topIsland.ui.uiFontDisplay
                                                    font.pixelSize: topIsland.ui.fs9
                                                    font.bold: winThumbCard.isHot
                                                    color: topIsland.ui.uiText
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: thumbMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            z: 6

                                            onClicked: function(mouse) {
                                                if (mouse.button === Qt.MiddleButton) {
                                                    topIsland.closeClient(winThumbCard.modelData);
                                                } else {
                                                    topIsland.focusClient(winThumbCard.modelData);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
