import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

Rectangle {
    id: topIsland
    required property var barWindow

    readonly property int slotStep: 17
    readonly property int activeIndex: Math.max(0, Math.min(barWindow.maxVisibleWs - 1, barWindow.activeWsId - 1))

    // Состояние наведения для всплывающего окна превью
    property int hoveredWsId: -1
    property bool popupHovered: false

    function luaStr(val) {
        return "'" + String(val).replace(/\\/g, "\\\\").replace(/'/g, "\\'") + "'";
    }

    function hyprWorkspace(wsArg) {
        const arg = luaStr(wsArg);
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local w = d.workspace; " +
            "if type(w) == 'function' or (getmetatable(w) and getmetatable(w).__call) then hl.dispatch(w(" + arg + ")) " +
            "elseif type(w) == 'table' then local fn = w.focus or w['goto'] or w.switch or w.open or w.set; if fn then hl.dispatch(fn(" + arg + ")) end " +
            "elseif d.workspace_focus then hl.dispatch(d.workspace_focus(" + arg + ")) end " +
            "end"
        );
    }

    function hyprFocusWindow(addr, fallbackWs) {
        const arg = luaStr(addr);
        const ws = (fallbackWs && fallbackWs > 0) ? luaStr(fallbackWs) : "";
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.focus then hl.dispatch(win.focus(" + arg + ")) " +
            "elseif d.focuswindow then hl.dispatch(d.focuswindow(" + arg + ")) " +
            (ws !== "" ? "elseif type(d.workspace) == 'function' or (getmetatable(d.workspace) and getmetatable(d.workspace).__call) then hl.dispatch(d.workspace(" + ws + ")) " : "") +
            "end end"
        );
    }

    function hyprCloseWindow(addr) {
        const arg = luaStr(addr);
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.close then hl.dispatch(win.close(" + arg + ")) " +
            "elseif d.closewindow then hl.dispatch(d.closewindow(" + arg + ")) end " +
            "end"
        );
    }

    function hyprCycleWindow(dir) {
        const arg = (dir && dir !== "") ? luaStr(dir) : "";
        Hyprland.dispatch(
            "function() " +
            "local d = hl.dsp; local win = d.window; " +
            "if type(win) == 'table' and win.cyclenext then hl.dispatch(win.cyclenext(" + arg + ")) " +
            "elseif d.cyclenext then hl.dispatch(d.cyclenext(" + arg + ")) end " +
            "end"
        );
    }

    Timer {
        id: closePopupTimer
        interval: 260
        onTriggered: {
            if (!topIsland.popupHovered) {
                topIsland.hoveredWsId = -1;
            }
        }
    }

    function clientInfoForWindow(w) {
        if (!w) return { prio: 0, glyph: "󰖯" };
        const ipc = w.lastIpcObject || {};
        const cls = ((ipc["class"] || ipc.initialClass || w.appId || w.title || "") + "").toLowerCase();

        if (/(code|vscodium|cursor|zed|neovim|nvim|sublime|lapce|kate|idea|pycharm|clion|webstorm|goland|rustrover|android-studio|emacs|helix)/.test(cls)) {
            return { prio: 10, glyph: "󰨞" };
        }
        if (/(firefox|zen|chromium|chrome|brave|vivaldi|opera|thorium|librewolf|floorp|qutebrowser|edge|waterfox)/.test(cls)) {
            return { prio: 9, glyph: "󰈹" };
        }
        if (/(telegram|ayugram|kotatogram|discord|vesktop|webcord|slack|element|signal|whatsapp|viber|teams)/.test(cls)) {
            return { prio: 8, glyph: "󰭹" };
        }
        if (/(spotify|vlc|mpv|celluloid|rhythmbox|elisa|amberol|cider|youtube-music|feishin|audacious|totem|stremio|kodi)/.test(cls)) {
            return { prio: 7, glyph: "󰎈" };
        }
        if (/(steam|lutris|heroic|prism|minecraft|bottles|wine|gamescope|retroarch|osu)/.test(cls)) {
            return { prio: 6, glyph: "󰊗" };
        }
        if (/(figma|blender|gimp|inkscape|krita|kdenlive|obs|resolve|darktable|aseprite)/.test(cls)) {
            return { prio: 5, glyph: "󰏘" };
        }
        if (/(obsidian|logseq|notion|joplin|zathura|okular|evince|sioyek|calibre|foliate|libreoffice|soffice|onlyoffice)/.test(cls)) {
            return { prio: 4, glyph: "󰈙" };
        }
        if (/(thunar|nautilus|dolphin|nemo|pcmanfm|yazi|ranger|lf|mc|doublecmd|krusader)/.test(cls)) {
            return { prio: 3, glyph: "󰉋" };
        }
        if (/(qbittorrent|transmission|deluge|aria2|virt-manager|virtualbox|vmware|docker|podman|btop|htop|pavucontrol|easyeffects|blueman|nm-connection|wireshark|gparted)/.test(cls)) {
            return { prio: 2, glyph: "󰒓" };
        }
        if (/(kitty|alacritty|foot|wezterm|ghostty|konsole|gnome-terminal|xterm|st-256color|urxvt|tilix|terminator)/.test(cls)) {
            return { prio: 1, glyph: "" };
        }

        return { prio: 0, glyph: "󰖯" };
    }

    function wsBestGlyph(wsId) {
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return "";
        const wins = Hyprland.toplevels.values;
        let bestPrio = 0;
        let bestGlyph = "";
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.workspace || w.workspace.id !== wsId) continue;
            const info = clientInfoForWindow(w);
            if (info.prio > bestPrio) {
                bestPrio = info.prio;
                bestGlyph = info.glyph;
            }
        }
        return bestGlyph;
    }

    function focusClient(item) {
        if (!item) return;
        const rawAddr = item.address || "";
        const waylandWin = item.wayland || null;
        const targetWs = topIsland.hoveredWsId;

        topIsland.popupHovered = false;
        topIsland.hoveredWsId = -1;

        Qt.callLater(() => {
            if (rawAddr !== "") {
                const addr = rawAddr.startsWith("0x") ? rawAddr : ("0x" + rawAddr);
                topIsland.hyprFocusWindow("address:" + addr, targetWs);
            } else if (targetWs > 0) {
                topIsland.hyprWorkspace(targetWs);
            }
            if (waylandWin && typeof waylandWin.activate === "function") {
                waylandWin.activate();
            }
        });
    }

    function closeClient(item) {
        if (!item || !item.address) return;
        const addr = item.address.startsWith("0x") ? item.address : ("0x" + item.address);
        topIsland.hyprCloseWindow("address:" + addr);
    }

    readonly property var hoveredWindows: {
        const targetWs = topIsland.hoveredWsId;
        let result = [];
        if (targetWs <= 0 || !Hyprland.toplevels || !Hyprland.toplevels.values) return result;

        const wins = Hyprland.toplevels.values;
        const focusedAddr = (Hyprland.focusedToplevel && Hyprland.focusedToplevel.address)
                            ? Hyprland.focusedToplevel.address
                            : "";

        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.workspace || w.workspace.id !== targetWs) continue;
            const ipc = w.lastIpcObject || {};
            const appClass = ipc["class"] || ipc.initialClass || w.appId || "window";
            const title = w.title || ipc.title || appClass;
            const addr = w.address || ipc.address || "";
            const info = topIsland.clientInfoForWindow(w);

            result.push({
                "wayland": w.wayland || null,
                "address": addr,
                "appClass": appClass,
                "title": title,
                "glyph": info.glyph,
                "isFocused": (focusedAddr !== "" && addr === focusedAddr),
                "isFloating": Boolean(ipc.floating),
                "isFullscreen": Boolean(w.fullscreen && w.fullscreen !== 0)
            });
        }
        return result;
    }

    x: barWindow.shown ? 11 : -44
    y: 10
    width: 26
    height: (barWindow.maxVisibleWs * slotStep) + 62
    radius: 13
    color: Theme.bgBase
    border.width: 0
    antialiasing: true

    Canvas {
        anchors.fill: parent
        z: 20
        property color c1: Theme.accentPrimary
        property color c2: Theme.borderActive
        onC1Changed: requestPaint()
        onC2Changed: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            let grad = ctx.createLinearGradient(0, 0, width, height);
            grad.addColorStop(0.0, c1);
            grad.addColorStop(1.0, c2);
            ctx.strokeStyle = grad;
            ctx.lineWidth = 1.25;
            let r = 12.4;
            let x = 0.6, y = 0.6, w = width - 1.2, h = height - 1.2;
            ctx.beginPath();
            ctx.moveTo(x + r, y);
            ctx.arcTo(x + w, y, x + w, y + h, r);
            ctx.arcTo(x + w, y + h, x, y + h, r);
            ctx.arcTo(x, y + h, x, y, r);
            ctx.arcTo(x, y, x + w, y, r);
            ctx.closePath();
            ctx.stroke();
        }
    }

    scale: topIslandMouse.pressed ? 0.94 : 1.0
    Behavior on scale {
        NumberAnimation { duration: 110; easing.type: Easing.OutQuad }
    }

    Behavior on x {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    WheelHandler {
        target: topIsland
        onWheel: (event) => {
            if (event.angleDelta.y > 0) {
                topIsland.hyprWorkspace("e-1");
            } else if (event.angleDelta.y < 0) {
                topIsland.hyprWorkspace("e+1");
            }
        }
    }

    MouseArea {
        id: topIslandMouse
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        z: 1

        onDoubleClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton) {
                barWindow.toggleEmptyWorkspace();
            }
        }

        onClicked: (mouse) => {
            if (mouse.button === Qt.MiddleButton) {
                SystemState.runDevxWall();
            } else if (mouse.button === Qt.RightButton) {
                SystemState.togglePowerMenu();
            }
        }
    }

    // --- ТРЕК ВОРКСПЕЙСОВ ---
    Item {
        id: wsTrack
        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: 18
        height: barWindow.maxVisibleWs * topIsland.slotStep
        z: 5

        Rectangle {
            id: liquidPill
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property int targetY: topIsland.activeIndex * topIsland.slotStep + 1
            y: targetY
            property int prevTargetY: targetY
            property int moveDist: 0

            onTargetYChanged: {
                moveDist = Math.abs(targetY - prevTargetY);
                prevTargetY = targetY;
                stretchTimer.restart();
            }

            Timer {
                id: stretchTimer
                interval: 190
            }

            Behavior on y {
                NumberAnimation {
                    id: pillYAnim
                    duration: 210
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.2
                }
            }

            width: 14
            height: (stretchTimer.running && moveDist > 0)
                    ? Math.min(26, 15 + moveDist * 0.45)
                    : 15
            radius: width / 2
            color: Theme.accentPrimary
            antialiasing: true

            Behavior on height {
                NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
            }

            Text {
                anchors.centerIn: parent
                text: (stretchTimer.running && pillYAnim.running) ? "󰊠" : "󰮯"
                font.family: Theme.fontMono
                font.pixelSize: 8
                color: Theme.bgBase
            }
        }

        Repeater {
            model: barWindow.maxVisibleWs

            delegate: Item {
                required property int index
                readonly property int wsId: index + 1
                readonly property bool isCurrent: barWindow.activeWsId === wsId
                readonly property int winCount: barWindow.wsWindowCount(wsId)
                readonly property bool occupied: winCount > 0
                readonly property bool isUrgent: SystemState.urgentWsId === wsId
                readonly property string appGlyph: topIsland.wsBestGlyph(wsId)

                y: index * topIsland.slotStep
                width: 18
                height: topIsland.slotStep

                Rectangle {
                    anchors.centerIn: parent
                    width: 16
                    height: 15
                    radius: 7.5
                    color: Theme.accentPrimary
                    opacity: (!isCurrent && topIsland.hoveredWsId === wsId) ? 0.18 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }

                Text {
                    id: appGlyphIndicator
                    anchors.centerIn: parent
                    visible: !isCurrent && appGlyph !== ""
                    text: appGlyph
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: isUrgent ? Theme.accentPrimary : Theme.textPrimary
                    opacity: isUrgent ? 1.0 : 0.9

                    SequentialAnimation on opacity {
                        running: isUrgent && !isCurrent && appGlyph !== ""
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.2; duration: 300 }
                        NumberAnimation { to: 1.0; duration: 300 }
                    }
                }

                Rectangle {
                    id: dotIndicator
                    anchors.centerIn: parent
                    visible: appGlyph === ""
                    width: (winCount > 1) ? 3 : (occupied ? 4 : 3)
                    height: (winCount > 1) ? Math.min(8, 4 + (winCount - 1) * 1.5) : (occupied ? 4 : 3)
                    radius: 1.5
                    color: isUrgent ? Theme.accentPrimary : (occupied ? Theme.textPrimary : Theme.textSecondary)
                    opacity: isCurrent ? 0.0 : (isUrgent ? 1.0 : (occupied ? 0.85 : 0.45))
                    antialiasing: true

                    Behavior on opacity {
                        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                    }
                    Behavior on height {
                        NumberAnimation { duration: 140; easing.type: Easing.OutQuad }
                    }

                    SequentialAnimation on opacity {
                        running: isUrgent && !isCurrent && appGlyph === ""
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.2; duration: 300 }
                        NumberAnimation { to: 1.0; duration: 300 }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    z: 10

                    onEntered: {
                        closePopupTimer.stop();
                        topIsland.hoveredWsId = wsId;
                    }
                    onExited: {
                        closePopupTimer.restart();
                    }
                    onClicked: {
                        topIsland.hoveredWsId = -1;
                        topIsland.hyprWorkspace(wsId);
                    }
                }
            }
        }
    }

    // --- ИНДИКАТОР SPECIAL WORKSPACE ---
    Rectangle {
        id: specialDot
        anchors.top: wsTrack.bottom
        anchors.topMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: 6
        height: 6
        rotation: 45
        radius: 1.5
        color: SystemState.hasSpecialWorkspace ? Theme.accentPrimary : Theme.bgElevated
        opacity: SystemState.hasSpecialWorkspace ? 1.0 : 0.35
        antialiasing: true
        z: 10

        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on opacity { NumberAnimation { duration: 160 } }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            z: 12
            onClicked: SystemState.toggleSpecialWorkspace()
        }
    }

    Rectangle {
        id: midDiv
        anchors.top: specialDot.bottom
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        width: 10
        height: 1
        color: Theme.bgElevated
    }

    // --- ИНДИКАТОР РЕЖИМА ОКНА И SUBMAP ---
    Item {
        id: winModeBtn
        anchors.top: midDiv.bottom
        anchors.topMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: 18
        height: 14
        z: 10

        scale: winModeMouse.pressed ? 0.90 : 1.0
        Behavior on scale { NumberAnimation { duration: 90 } }

        Text {
            anchors.centerIn: parent
            text: {
                if (SystemState.submap !== "") return "󰌌";
                switch (SystemState.activeWindowMode) {
                    case "pin": return "󰐃";
                    case "full": return "󰊓";
                    case "float": return "󰉈";
                    default: return "󰕰";
                }
            }
            font.family: Theme.fontMono
            font.pixelSize: 10
            color: (SystemState.submap !== "" || SystemState.activeWindowMode !== "tile")
                   ? Theme.accentPrimary
                   : Theme.textSecondary
            opacity: (SystemState.submap !== "" || SystemState.activeWindowMode !== "tile") ? 1.0 : 0.65
        }

        MouseArea {
            id: winModeMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            z: 12
            onClicked: SystemState.toggleFloating()
        }
    }

    // --- КНОПКА ПЕРЕКЛЮЧЕНИЯ ОКОН (WIN CYCLE) ---
    Item {
        id: winCycleBtn
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: 18
        height: 16
        z: 10

        scale: winCycleMouse.pressed ? 0.92 : 1.0
        Behavior on scale {
            NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
        }

        Text {
            anchors.centerIn: parent
            text: "󰖯"
            font.family: Theme.fontMono
            font.pixelSize: 10
            color: Theme.textPrimary
            opacity: 0.75
        }

        WheelHandler {
            target: winCycleBtn
            onWheel: (event) => {
                if (event.angleDelta.y > 0) {
                    topIsland.hyprCycleWindow("prev");
                } else if (event.angleDelta.y < 0) {
                    topIsland.hyprCycleWindow("");
                }
            }
        }

        MouseArea {
            id: winCycleMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            z: 12
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    topIsland.hyprCycleWindow("prev");
                } else {
                    topIsland.hyprCycleWindow("");
                }
            }
        }
    }

    // =========================================================================
    // ВСПЛЫВАЮЩЕЕ ЖИВОЕ МИНИ-ПРЕВЬЮ ОКОН (SCREENCOPY В VRAM БЕЗ ФАЙЛОВ)
    // =========================================================================
    PopupWindow {
        id: wsPreviewPopup
        anchor.window: topIsland.barWindow
        anchor.rect.x: 36
        anchor.rect.y: Math.max(8, 18 + (Math.max(1, topIsland.hoveredWsId) - 1) * topIsland.slotStep - 6)

        implicitWidth: popupCard.implicitWidth
        implicitHeight: popupCard.implicitHeight
        visible: topIsland.hoveredWsId > 0 && topIsland.barWindow.shown
        color: "transparent"

        Rectangle {
            id: popupCard
            readonly property int cols: Math.max(1, Math.min(2, topIsland.hoveredWindows.length))
            implicitWidth: topIsland.hoveredWindows.length > 0
                           ? (cols * 172 + (cols - 1) * 6 + 18)
                           : 196
            implicitHeight: popupCol.implicitHeight + 18
            radius: 14
            color: Theme.bgBase
            border.width: 1
            border.color: (topIsland.hoveredWsId === topIsland.barWindow.activeWsId)
                          ? Theme.accentPrimary
                          : Theme.borderActive
            antialiasing: true

            HoverHandler {
                id: popupHoverHandler
                onHoveredChanged: {
                    topIsland.popupHovered = hovered;
                    if (hovered) {
                        closePopupTimer.stop();
                    } else {
                        closePopupTimer.restart();
                    }
                }
            }

            ColumnLayout {
                id: popupCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 9
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.preferredHeight: 18
                        Layout.preferredWidth: wsBadgeTxt.implicitWidth + 10
                        radius: 6
                        color: (topIsland.hoveredWsId === topIsland.barWindow.activeWsId)
                               ? Theme.accentPrimary
                               : Theme.bgElevated

                        Text {
                            id: wsBadgeTxt
                            anchors.centerIn: parent
                            text: "WS 0" + Math.max(1, topIsland.hoveredWsId)
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: (topIsland.hoveredWsId === topIsland.barWindow.activeWsId)
                                   ? Theme.bgBase
                                   : Theme.textPrimary
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: topIsland.hoveredWindows.length > 0
                              ? (topIsland.hoveredWindows.length + (topIsland.hoveredWindows.length === 1 ? " WINDOW" : " WINDOWS"))
                              : "EMPTY"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.textSecondary
                    }

                    Rectangle {
                        Layout.preferredHeight: 18
                        Layout.preferredWidth: goWsTxt.implicitWidth + 10
                        radius: 6
                        color: goWsMouse.containsMouse ? Theme.bgElevated : Theme.bgCard
                        border.width: 1
                        border.color: goWsMouse.containsMouse ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: goWsTxt
                            anchors.centerIn: parent
                            text: "OPEN ↗"
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: goWsMouse.containsMouse ? Theme.accentPrimary : Theme.textSecondary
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
                                if (target > 0) {
                                    Qt.callLater(() => topIsland.hyprWorkspace(target));
                                }
                            }
                        }
                    }
                }

                Grid {
                    Layout.fillWidth: true
                    columns: 2
                    spacing: 6
                    visible: topIsland.hoveredWindows.length > 0

                    Repeater {
                        model: topIsland.hoveredWindows

                        delegate: Rectangle {
                            id: winThumbCard
                            required property var modelData

                            width: 172
                            height: 118
                            radius: 10
                            color: Theme.bgCard
                            border.width: 1
                            border.color: thumbMouse.containsMouse
                                          ? Theme.accentPrimary
                                          : (modelData.isFocused ? Theme.borderActive : Theme.borderDefault)
                            clip: true

                            scale: thumbMouse.pressed ? 0.97 : 1.0
                            Behavior on scale { NumberAnimation { duration: 90 } }

                            Item {
                                id: previewBox
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 92
                                clip: true

                                Text {
                                    anchors.centerIn: parent
                                    visible: !liveView.hasContent
                                    text: modelData.glyph
                                    font.family: Theme.fontMono
                                    font.pixelSize: 24
                                    color: Theme.textSecondary
                                    opacity: 0.65
                                }

                                ScreencopyView {
                                    id: liveView
                                    anchors.fill: parent
                                    captureSource: modelData.wayland
                                    live: wsPreviewPopup.visible
                                    constraintSize: Qt.size(172, 92)
                                    visible: hasContent
                                }

                                Rectangle {
                                    visible: modelData.isFocused || modelData.isFloating || modelData.isFullscreen
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.margins: 5
                                    height: 14
                                    width: badgeTxt.implicitWidth + 8
                                    radius: 4
                                    color: Theme.bgBase
                                    border.width: 1
                                    border.color: modelData.isFocused ? Theme.accentPrimary : Theme.borderDefault
                                    z: 4

                                    Text {
                                        id: badgeTxt
                                        anchors.centerIn: parent
                                        text: modelData.isFullscreen
                                              ? "FULL"
                                              : (modelData.isFloating ? "FLOAT" : "FOCUS")
                                        font.family: Theme.fontMono
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: modelData.isFocused ? Theme.accentPrimary : Theme.textPrimary
                                    }
                                }
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 26
                                color: thumbMouse.containsMouse ? Theme.bgElevated : Theme.bgBase

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 7
                                    anchors.rightMargin: 6
                                    spacing: 5

                                    Text {
                                        text: modelData.glyph
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        color: (modelData.isFocused || thumbMouse.containsMouse)
                                               ? Theme.accentPrimary
                                               : Theme.textSecondary
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.title
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 9
                                        font.bold: modelData.isFocused || thumbMouse.containsMouse
                                        color: Theme.textPrimary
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

                                onClicked: (mouse) => {
                                    if (mouse.button === Qt.MiddleButton) {
                                        topIsland.closeClient(modelData);
                                    } else {
                                        topIsland.focusClient(modelData);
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
