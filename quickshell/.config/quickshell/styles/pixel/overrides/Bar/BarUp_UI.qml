pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../../../theme"
import "../../../../services"

Item {
    id: topIsland
    required property var barWindow
    readonly property var ui: barWindow.ui

    readonly property int slotStep: 26
    readonly property bool containsPointer: islandHoverHandler.hovered || wsTrackHover.hovered || popupHovered
    readonly property var winModeIcons: ({ "pin": "\uf08d", "full": "\uf065", "float": "\uf2d2" })

    property int hoveredWsId: -1
    property bool popupHovered: false
    property double _lastWheelMs: 0
    property double _lastCycleWheelMs: 0
    property string clipMiniStatus: ""
    property var hoveredWindows: []

    function triggerClipNotice(label: string): void {
        clipMiniStatus = label || "COPY";
        clipStatusTimer.restart();
    }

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

    Timer {
        id: clipStatusTimer
        interval: 950
        onTriggered: topIsland.clipMiniStatus = ""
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

    function normalizeAddr(raw: string): string {
        return raw.startsWith("0x") ? raw : ("0x" + raw);
    }

    function hyprWorkspace(wsArg: var): void {
        const arg = String(wsArg || "").trim();
        if (arg !== "") Quickshell.execDetached(["hyprctl", "dispatch", "workspace", arg]);
    }

    function hyprFocusWindow(addr: string, fallbackWs: int): void {
        const a = String(addr || "").trim();
        if (a !== "") Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "address:" + normalizeAddr(a)]);
        else if (fallbackWs > 0) Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(fallbackWs)]);
    }

    function hyprCloseWindow(addr: string): void {
        const a = String(addr || "").trim();
        if (a !== "") Quickshell.execDetached(["hyprctl", "dispatch", "closewindow", "address:" + normalizeAddr(a)]);
    }

    function hyprCycleWindow(dir: string): void {
        const d = String(dir || "").trim();
        Quickshell.execDetached(d !== "" ? ["hyprctl", "dispatch", "cyclenext", d] : ["hyprctl", "dispatch", "cyclenext"]);
    }

    function handleClipboardModifiers(mouse: var): bool {
        if (mouse.modifiers & Qt.ControlModifier) {
            if (mouse.button === Qt.LeftButton) { barWindow.copyActiveWindowMeta(); return true; }
            if (mouse.button === Qt.RightButton) { barWindow.smartPaste("up"); return true; }
            if (mouse.button === Qt.MiddleButton) { barWindow.captureRegion(); return true; }
        }
        return false;
    }

    function focusClient(item: var): void {
        if (!item) return;
        const rawAddr = item.address || "";
        const waylandWin = item.wayland || null;
        const targetWs = topIsland.hoveredWsId;
        topIsland.popupHovered = false;
        topIsland.hoveredWsId = -1;
        Qt.callLater(() => {
            if (rawAddr !== "") topIsland.hyprFocusWindow(rawAddr, targetWs);
            else if (targetWs > 0) topIsland.hyprWorkspace(targetWs);
            if (waylandWin && typeof waylandWin.activate === "function") waylandWin.activate();
        });
    }

    function closeClient(item: var): void {
        if (!item || !item.address) return;
        topIsland.hyprCloseWindow(item.address);
    }

    function rebuildHoveredWindows(): void {
        const targetWs = hoveredWsId;
        if (targetWs <= 0 || !Hyprland.toplevels || !Hyprland.toplevels.values) {
            if (hoveredWindows.length > 0) hoveredWindows = [];
            return;
        }
        const wins = Hyprland.toplevels.values;
        const focusedAddr = (Hyprland.focusedToplevel && Hyprland.focusedToplevel.address) ? Hyprland.focusedToplevel.address : "";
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

    // Позиционирование слева сверху
    x: barWindow.barMargin
    y: barWindow.shown ? barWindow.visibleY : barWindow.hiddenY
    width: leftRow.implicitWidth + 28
    height: barWindow.plaqueHeight

    Behavior on y {
        enabled: !topIsland.ui.perfMode
        NumberAnimation { duration: topIsland.ui.uiDur(210); easing.type: topIsland.ui.uiEaseStd }
    }
    Behavior on width {
        enabled: !topIsland.ui.perfMode
        NumberAnimation { duration: topIsland.ui.uiDur(180); easing.type: topIsland.ui.uiEaseStd }
    }

    // Пиксель-арт пергаментная табличка
    Canvas {
        id: plaqueBg
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        readonly property bool darkFlag: topIsland.ui.isDark
        onDarkFlagChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: topIsland.ui.paintParchmentPlaque(getContext("2d"), width, height)
    }

    HoverHandler { id: islandHoverHandler }

    WheelHandler {
        target: topIsland
        onWheel: function(event) {
            const now = Date.now();
            if (now - topIsland._lastWheelMs < 60) return;
            topIsland._lastWheelMs = now;
            if (event.angleDelta.y > 0) topIsland.hyprWorkspace("e-1");
            else if (event.angleDelta.y < 0) topIsland.hyprWorkspace("e+1");
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: false
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        z: 2
        onDoubleClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton && mouse.modifiers === Qt.NoModifier) {
                topIsland.barWindow.toggleEmptyWorkspace();
            }
        }
        onClicked: function(mouse) {
            if (topIsland.handleClipboardModifiers(mouse)) return;
            if (mouse.button === Qt.MiddleButton) SystemState.runDevxWall();
            else if (mouse.button === Qt.RightButton) {
                if (mouse.modifiers & Qt.ShiftModifier) SystemState.togglePowerMenu();
                else Theme.openComponentStyle("bar", "Top Bar");
            }
        }
    }

    // Горизонтальное содержимое левой таблички
    Row {
        id: leftRow
        anchors.centerIn: parent
        spacing: 6
        z: 10

        // --- ВОРКСПЕЙСЫ ---
        Item {
            id: wsTrack
            anchors.verticalCenter: parent.verticalCenter
            width: topIsland.barWindow.maxVisibleWs * topIsland.slotStep
            height: 24

            HoverHandler {
                id: wsTrackHover
                onHoveredChanged: {
                    if (hovered) closePopupTimer.stop();
                    else closePopupTimer.restart();
                }
            }

            Row {
                anchors.fill: parent
                spacing: 0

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
                        readonly property bool isHovered: topIsland.hoveredWsId === wsId

                        width: topIsland.slotStep
                        height: 24

                        // Активный воркспейс — золотая пиксельная плитка с фаской
                        Item {
                            visible: wsSlot.isCurrent
                            anchors.centerIn: parent
                            width: 22
                            height: 22

                            Rectangle {
                                anchors.fill: parent
                                color: topIsland.ui.pxOutline
                            }
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                color: topIsland.ui.pxGoldBg
                                Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right } height: 2; color: topIsland.ui.pxGoldLight }
                                Rectangle { anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 2; color: topIsland.ui.pxGoldDark }
                            }
                            Text {
                                anchors.centerIn: parent
                                text: String(wsSlot.wsId)
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: topIsland.ui.uiFontMono
                                font.pixelSize: topIsland.ui.fs12
                                font.bold: true
                                color: topIsland.ui.pxOutline
                            }
                        }

                        // Срочный воркспейс — оранжевый медальон (как на фото)
                        Rectangle {
                            visible: !wsSlot.isCurrent && wsSlot.isUrgent
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            radius: 10
                            color: topIsland.ui.pxOrangeBadge
                            border.width: 2
                            border.color: topIsland.ui.pxOutline
                        }

                        // Лёгкая подсветка при наведении
                        Rectangle {
                            visible: !wsSlot.isCurrent && !wsSlot.isUrgent && wsSlot.isHovered
                            anchors.centerIn: parent
                            width: 22
                            height: 20
                            color: Qt.alpha(topIsland.ui.pxGoldBg, 0.28)
                            border.width: 1
                            border.color: topIsland.ui.pxBorderGold
                        }

                        // Иконка приложения на занятом воркспейсе
                        Text {
                            anchors.centerIn: parent
                            visible: !wsSlot.isCurrent && wsSlot.appGlyph !== ""
                            text: wsSlot.appGlyph
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: topIsland.ui.uiFontMono
                            font.pixelSize: topIsland.ui.fs12
                            font.bold: true
                            color: wsSlot.isUrgent ? "#fff9ec" : topIsland.ui.pxInk
                        }

                        // Точка/кружок, если глиф не найден или воркспейс пуст
                        Rectangle {
                            anchors.centerIn: parent
                            visible: !wsSlot.isCurrent && wsSlot.appGlyph === ""
                            width: wsSlot.occupied ? 10 : 6
                            height: wsSlot.occupied ? 10 : 6
                            radius: width / 2
                            color: wsSlot.isUrgent ? "#fff9ec" : (wsSlot.occupied ? topIsland.ui.pxStone : topIsland.ui.pxParchmentShade)
                            border.width: wsSlot.occupied ? 2 : 1
                            border.color: wsSlot.occupied ? topIsland.ui.pxInkDim : topIsland.ui.pxBorderGold
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            onEntered: {
                                closePopupTimer.stop();
                                topIsland.hoveredWsId = wsSlot.wsId;
                            }
                            onExited: closePopupTimer.restart()
                            onClicked: function(mouse) {
                                if (topIsland.handleClipboardModifiers(mouse)) return;
                                if (mouse.button === Qt.LeftButton) {
                                    topIsland.hoveredWsId = -1;
                                    topIsland.hyprWorkspace(wsSlot.wsId);
                                } else if (mouse.button === Qt.MiddleButton) {
                                    SystemState.runDevxWall();
                                } else if (mouse.button === Qt.RightButton) {
                                    SystemState.togglePowerMenu();
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- ЗОЛОТОЙ РОМБ SPECIAL WORKSPACE ---
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 14
            height: 22

            Rectangle {
                anchors.centerIn: parent
                width: 7
                height: 7
                rotation: 45
                color: SystemState.hasSpecialWorkspace ? topIsland.ui.pxOrangeBadge : topIsland.ui.pxGoldBg
                border.width: 1
                border.color: topIsland.ui.pxOutline
                opacity: SystemState.hasSpecialWorkspace ? 1.0 : 0.85
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: function(mouse) {
                    if (topIsland.handleClipboardModifiers(mouse)) return;
                    SystemState.toggleSpecialWorkspace();
                }
            }
        }

        // --- ПИКСЕЛЬНЫЙ ЛИСТИК-РАЗДЕЛИТЕЛЬ ---
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "\uf06c"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: topIsland.ui.uiFontMono
            font.pixelSize: topIsland.ui.fs12
            color: topIsland.ui.pxLeafGreen
        }

        // --- РЕЖИМ ОКНА (TILE / FLOAT / FULL / PIN) ---
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 22

            Text {
                anchors.centerIn: parent
                text: SystemState.submap !== ""
                      ? "\uf11c"
                      : (topIsland.winModeIcons[SystemState.activeWindowMode] || "\uf009")
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: topIsland.ui.uiFontMono
                font.pixelSize: topIsland.ui.fs13
                color: (SystemState.submap !== "" || SystemState.activeWindowMode !== "tile")
                       ? topIsland.ui.pxOrangeBadge
                       : topIsland.ui.pxInk
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: function(mouse) {
                    if (topIsland.handleClipboardModifiers(mouse)) return;
                    SystemState.toggleFloating();
                }
            }
        }

        // --- ПЕРЕКЛЮЧЕНИЕ ОКОН / МИНИ-СТАТУС БУФЕРА ---
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: topIsland.clipMiniStatus !== "" ? (clipMiniTxt.implicitWidth + 8) : 20
            height: 22

            Text {
                id: clipMiniTxt
                anchors.centerIn: parent
                text: topIsland.clipMiniStatus !== "" ? topIsland.clipMiniStatus : "\uf0ec"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: topIsland.ui.uiFontMono
                font.pixelSize: topIsland.clipMiniStatus !== "" ? topIsland.ui.fs9 : topIsland.ui.fs13
                font.bold: topIsland.clipMiniStatus !== ""
                color: topIsland.clipMiniStatus !== "" ? topIsland.ui.pxOrangeBadge : topIsland.ui.pxInk
            }

            WheelHandler {
                onWheel: function(event) {
                    const now = Date.now();
                    if (now - topIsland._lastCycleWheelMs < 60) return;
                    topIsland._lastCycleWheelMs = now;
                    if (event.angleDelta.y > 0) topIsland.hyprCycleWindow("prev");
                    else topIsland.hyprCycleWindow("");
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: function(mouse) {
                    if (topIsland.handleClipboardModifiers(mouse)) return;
                    if (mouse.button === Qt.RightButton) topIsland.hyprCycleWindow("prev");
                    else topIsland.hyprCycleWindow("");
                }
            }
        }
    }

    // =========================================================================
    // ЖИВОЕ ПРЕВЬЮ ОКОН (ОТКРЫВАЕТСЯ ВНИЗ В ПИКСЕЛЬ-ПЕРГАМЕНТНОМ СТИЛЕ)
    // =========================================================================
    PopupWindow {
        id: wsPreviewPopup
        anchor.window: topIsland.barWindow
        anchor.rect.x: Math.max(8, topIsland.x + 12 + (Math.max(1, topIsland.hoveredWsId) - 1) * topIsland.slotStep)
        anchor.rect.y: topIsland.y + topIsland.height + 4

        implicitWidth: popupLoader.active ? popupLoader.implicitWidth : 226
        implicitHeight: popupLoader.active ? popupLoader.implicitHeight : 60
        visible: topIsland.hoveredWsId > 0 && topIsland.barWindow.shown
        color: "transparent"

        Loader {
            id: popupLoader
            active: wsPreviewPopup.visible
            sourceComponent: Component {
                Rectangle {
                    id: popupWrap
                    readonly property int winCount: topIsland.hoveredWindows.length
                    readonly property int cols: Math.max(1, Math.min(2, winCount))
                    readonly property bool isActiveWs: topIsland.hoveredWsId === topIsland.barWindow.activeWsId

                    implicitWidth: winCount > 0 ? (cols * 172 + (cols - 1) * 6 + 20) : 224
                    implicitHeight: popupCol.implicitHeight + 20
                    width: implicitWidth
                    height: implicitHeight
                    color: topIsland.ui.pxParchment
                    border.width: 2
                    border.color: topIsland.ui.pxOutline

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        color: "transparent"
                        border.width: 1
                        border.color: topIsland.ui.pxBorderGold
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
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: wsBadgeTxt.implicitWidth + 10
                                color: popupWrap.isActiveWs ? topIsland.ui.pxGoldBg : topIsland.ui.pxParchmentShade
                                border.width: 1
                                border.color: topIsland.ui.pxOutline

                                Text {
                                    id: wsBadgeTxt
                                    anchors.centerIn: parent
                                    text: "WS 0" + Math.max(1, topIsland.hoveredWsId)
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: topIsland.ui.uiFontMono
                                    font.pixelSize: topIsland.ui.fs9
                                    font.bold: true
                                    color: topIsland.ui.pxInk
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: popupWrap.winCount > 0 ? (popupWrap.winCount + " WIN") : "EMPTY"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: topIsland.ui.uiFontMono
                                font.pixelSize: topIsland.ui.fs8
                                font.bold: true
                                color: topIsland.ui.pxInkDim
                            }

                            Rectangle {
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: copyListTxt.implicitWidth + 10
                                color: copyListMouse.containsMouse ? topIsland.ui.pxGoldBg : topIsland.ui.pxParchmentShade
                                border.width: 1
                                border.color: topIsland.ui.pxBorderOuter

                                Text {
                                    id: copyListTxt
                                    anchors.centerIn: parent
                                    text: "COPY"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: topIsland.ui.uiFontMono
                                    font.pixelSize: topIsland.ui.fs8
                                    font.bold: true
                                    color: topIsland.ui.pxInk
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
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: goWsTxt.implicitWidth + 10
                                color: goWsMouse.containsMouse ? topIsland.ui.pxGoldBg : topIsland.ui.pxParchmentShade
                                border.width: 1
                                border.color: topIsland.ui.pxBorderOuter

                                Text {
                                    id: goWsTxt
                                    anchors.centerIn: parent
                                    text: "OPEN ↗"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: topIsland.ui.uiFontMono
                                    font.pixelSize: topIsland.ui.fs8
                                    font.bold: true
                                    color: topIsland.ui.pxInk
                                }

                                MouseArea {
                                    id: goWsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const target = topIsland.hoveredWsId;
                                        if (target > 0) topIsland.hyprWorkspace(target);
                                        topIsland.popupHovered = false;
                                        topIsland.hoveredWsId = -1;
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 2
                            color: topIsland.ui.pxBorderGold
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
                                    color: topIsland.ui.pxParchmentShade
                                    border.width: 2
                                    border.color: isHot ? topIsland.ui.pxOrangeBadge : topIsland.ui.pxBorderOuter

                                    Item {
                                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
                                        height: 88
                                        clip: true

                                        Text {
                                            anchors.centerIn: parent
                                            visible: !liveView.hasContent
                                            text: winThumbCard.modelData.glyph
                                            textFormat: Text.PlainText
                                            renderType: Text.QtRendering
                                            font.family: topIsland.ui.uiFontMono
                                            font.pixelSize: 22
                                            color: topIsland.ui.pxInkDim
                                        }

                                        ScreencopyView {
                                            id: liveView
                                            anchors.fill: parent
                                            captureSource: winThumbCard.modelData.wayland
                                            live: wsPreviewPopup.visible && !topIsland.ui.perfMode
                                            constraintSize: Qt.size(168, 88)
                                            visible: hasContent
                                        }
                                    }

                                    Rectangle {
                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 2 }
                                        height: 24
                                        color: thumbMouse.containsMouse ? topIsland.ui.pxGoldBg : topIsland.ui.pxParchment

                                        RowLayout {
                                            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                                            spacing: 5

                                            Text {
                                                text: winThumbCard.modelData.glyph
                                                textFormat: Text.PlainText
                                                renderType: Text.QtRendering
                                                font.family: topIsland.ui.uiFontMono
                                                font.pixelSize: 10
                                                color: topIsland.ui.pxInk
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: winThumbCard.modelData.title
                                                textFormat: Text.PlainText
                                                renderType: Text.QtRendering
                                                font.family: topIsland.ui.uiFontDisplay
                                                font.pixelSize: topIsland.ui.fs9
                                                font.bold: winThumbCard.isHot
                                                color: topIsland.ui.pxInk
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
                                            if (mouse.button === Qt.MiddleButton) topIsland.closeClient(winThumbCard.modelData);
                                            else topIsland.focusClient(winThumbCard.modelData);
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