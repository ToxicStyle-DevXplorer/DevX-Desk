import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../services"

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: barWindow
        required property var modelData
        screen: modelData

        anchors {
            left: true
            top: true
            bottom: true
        }

        implicitWidth: 48
        exclusiveZone: (SystemState.barVisible && !barWindow.effectiveAutoHide) ? 37 : 0
        color: "transparent"

        property bool appeared: false
        Component.onCompleted: appearTimer.start()

        Timer {
            id: appearTimer
            interval: 60
            onTriggered: barWindow.appeared = true
        }

        // --- Мультимониторность и фокус монитора ---
        readonly property bool isFocusedMonitor: (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === barWindow.screen.name)

        // --- Определение полноэкранного окна на текущем активном воркспейсе (Fullscreen Auto-Hide) ---
        readonly property bool hasFullscreen: {
            if (Hyprland.toplevels && Hyprland.toplevels.values) {
                const wins = Hyprland.toplevels.values;
                for (let i = 0; i < wins.length; i++) {
                    const w = wins[i];
                    if (w && w.workspace && w.workspace.id === barWindow.activeWsId && w.fullscreen && w.fullscreen !== 0) {
                        return true;
                    }
                }
            }
            return false;
        }

        readonly property bool edgeRevealed: hoverEdgeArea.containsMouse || barContentArea.containsMouse
        readonly property bool effectiveAutoHide: hasFullscreen && !edgeRevealed && !SystemState.osdVisible
        readonly property bool shown: barWindow.appeared && SystemState.barVisible && !effectiveAutoHide

        property int _cachedWsId: 1
        readonly property int rawWsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                                       ? Hyprland.focusedWorkspace.id
                                       : -1
        onRawWsIdChanged: {
            if (rawWsId > 0) _cachedWsId = rawWsId;
        }
        readonly property int activeWsId: rawWsId > 0 ? rawWsId : _cachedWsId

        readonly property int maxVisibleWs: {
            let maxId = 4;
            if (Hyprland.workspaces && Hyprland.workspaces.values) {
                const list = Hyprland.workspaces.values;
                for (let i = 0; i < list.length; i++) {
                    const ws = list[i];
                    if (ws && ws.id > maxId && ws.id <= 9) {
                        maxId = ws.id;
                    }
                }
            }
            return Math.min(9, Math.max(maxId, activeWsId));
        }

        function wsHasWindows(wsId) {
            if (Hyprland.toplevels && Hyprland.toplevels.values) {
                const wins = Hyprland.toplevels.values;
                for (let i = 0; i < wins.length; i++) {
                    const w = wins[i];
                    if (w && w.workspace && w.workspace.id === wsId) {
                        return true;
                    }
                }
                return false;
            }
            if (Hyprland.workspaces && Hyprland.workspaces.values) {
                const list = Hyprland.workspaces.values;
                for (let i = 0; i < list.length; i++) {
                    const ws = list[i];
                    if (ws && ws.id === wsId && ws.toplevels && ws.toplevels.values) {
                        return ws.toplevels.values.length > 0;
                    }
                }
            }
            return false;
        }

        function wsWindowCount(wsId) {
            let count = 0;
            if (Hyprland.toplevels && Hyprland.toplevels.values) {
                const wins = Hyprland.toplevels.values;
                for (let i = 0; i < wins.length; i++) {
                    const w = wins[i];
                    if (w && w.workspace && w.workspace.id === wsId) {
                        count++;
                    }
                }
            }
            return count;
        }

        function wsAppGlyph(wsId) {
            if (!Hyprland.toplevels || !Hyprland.toplevels.values) return "";
            const wins = Hyprland.toplevels.values;
            let bestPrio = 0;
            let bestGlyph = "";
            for (let i = 0; i < wins.length; i++) {
                const w = wins[i];
                if (!w || !w.workspace || w.workspace.id !== wsId) continue;
                const cls = ((w.lastIpcObject && (w.lastIpcObject["class"] || w.lastIpcObject.initialClass)) || w.appId || w.title || "").toLowerCase();
                // 3: Редактор кода (VS Code, Zed, Cursor, Neovim, Sublime)
                if (/(code|vscodium|cursor|zed|neovim|nvim|sublime|lapce|kate|idea|pycharm|clion)/.test(cls)) {
                    if (bestPrio < 3) { bestPrio = 3; bestGlyph = "󰨞"; }
                }
                // 2: Браузер (Firefox, Zen, Chromium, Brave, Chrome, Vivaldi)
                else if (/(firefox|zen|chromium|chrome|brave|vivaldi|opera|thorium|librewolf|floorp|qutebrowser)/.test(cls)) {
                    if (bestPrio < 2) { bestPrio = 2; bestGlyph = "󰈹"; }
                }
                // 1: Терминал (Kitty, Alacritty, Foot, WezTerm, Ghostty, Konsole)
                else if (/(kitty|alacritty|foot|wezterm|ghostty|konsole|gnome-terminal|xterm|st-256color)/.test(cls)) {
                    if (bestPrio < 1) { bestPrio = 1; bestGlyph = ""; }
                }
            }
            return bestGlyph;
        }

        // Быстрое переключение на пустой воркспейс и обратно по двойному клику
        function toggleEmptyWorkspace() {
            if (lastWsBeforeEmpty > 0) {
                topIsland.hyprWorkspace(lastWsBeforeEmpty);
                lastWsBeforeEmpty = -1;
                return;
            }
            let emptyWs = -1;
            for (let i = 1; i <= 9; i++) {
                if (!wsHasWindows(i) && i !== activeWsId) {
                    emptyWs = i;
                    break;
                }
            }
            if (emptyWs > 0) {
                lastWsBeforeEmpty = activeWsId;
                topIsland.hyprWorkspace(emptyWs);
            }
        }

        // --- Невидимая зона у левого края (x == 0) для выезда при Fullscreen ---
        MouseArea {
            id: hoverEdgeArea
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 14
            hoverEnabled: true
            z: 99
        }

        // Общая область наведения бара
        MouseArea {
            id: barContentArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            z: 0
        }

        Item {
            id: barContent
            anchors.fill: parent
            opacity: barWindow.isFocusedMonitor ? 1.0 : 0.65
            Behavior on opacity {
                NumberAnimation { duration: 220; easing.type: Easing.OutQuad }
            }

            // =====================================================================
            // 1. ВЕРХНЯЯ КАПСУЛА: ВОРКСПЕЙСЫ + SCRATCHPAD + РЕЖИМ ОКНА + CYCLE
            // =====================================================================
            BarUp {
                barWindow: barWindow
            }

            // =====================================================================
            // 2. ЦЕНТРАЛЬНАЯ МИНИ-КАПСУЛА МЕДИА (MEDIA ISLAND)
            // =====================================================================
            Rectangle {
                id: mediaIsland
                readonly property bool isPlaying: SystemState.activeTrackPlaying

                x: (barWindow.shown && isPlaying) ? 11 : -44
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 38
                radius: 14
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
                        let r = 13.4;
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
                opacity: isPlaying ? 1.0 : 0.0
                visible: opacity > 0.01

                scale: mediaMouse.pressed ? 0.93 : 1.0
                Behavior on scale {
                    NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
                }
                Behavior on x {
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 200 }
                }

                // Колёсико мыши: перемотка трека на ±5 сек
                WheelHandler {
                    target: mediaIsland
                    onWheel: (event) => {
                        let sec = (event.angleDelta.y > 0) ? 5 : -5;
                        SystemState.seekPlayerOffset(sec);
                    }
                }

                // Клики по mediaIsland: ЛКМ Play/Pause, ПКМ Next, СКМ Previous
                MouseArea {
                    id: mediaMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    z: 10

                    onClicked: (mouse) => {
                        if (mouse.button === Qt.LeftButton) {
                            SystemState.togglePlayPause();
                        } else if (mouse.button === Qt.RightButton) {
                            SystemState.nextTrack();
                        } else if (mouse.button === Qt.MiddleButton) {
                            SystemState.prevTrack();
                        }
                    }
                }

                // Контент: Обложка трека либо 4-полосный живой мини-визуализатор
                Item {
                    anchors.centerIn: parent
                    width: 20
                    height: 20

                    // Вариант А: Обложка альбома
                    Image {
                        anchors.fill: parent
                        visible: SystemState.activeTrackArt !== ""
                        source: SystemState.activeTrackArt
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(48, 48)
                    }

                    // Вариант Б: 4-полосный анимированный эквалайзер
                    Row {
                        anchors.centerIn: parent
                        spacing: 2
                        visible: SystemState.activeTrackArt === ""

                        Rectangle {
                            width: 2
                            height: 12
                            radius: 1
                            color: Theme.accentPrimary
                            SequentialAnimation on height {
                                running: mediaIsland.isPlaying && SystemState.activeTrackArt === ""
                                loops: Animation.Infinite
                                NumberAnimation { to: 4; duration: 280; easing.type: Easing.InOutQuad }
                                NumberAnimation { to: 14; duration: 240; easing.type: Easing.InOutQuad }
                                NumberAnimation { to: 8; duration: 260; easing.type: Easing.InOutQuad }
                            }
                        }
                        Rectangle {
                            width: 2
                            height: 8
                            radius: 1
                            color: Theme.accentPrimary
                            SequentialAnimation on height {
                                running: mediaIsland.isPlaying && SystemState.activeTrackArt === ""
                                loops: Animation.Infinite
                                NumberAnimation { to: 14; duration: 220; easing.type: Easing.InOutQuad }
                                NumberAnimation { to: 6; duration: 310; easing.type: Easing.InOutQuad }
                                NumberAnimation { to: 12; duration: 250; easing.type: Easing.InOutQuad }
                            }
                        }
                        Rectangle {
                            width: 2
                            height: 14
                            radius: 1
                            color: Theme.accentPrimary
                            SequentialAnimation on height {
                                running: mediaIsland.isPlaying && SystemState.activeTrackArt === ""
                                loops: Animation.Infinite
                                NumberAnimation { to: 6; duration: 330; easing.type: Easing.InOutQuad }
                                NumberAnimation { to: 15; duration: 230; easing.type: Easing.InOutQuad }
                                NumberAnimation { to: 4; duration: 290; easing.type: Easing.InOutQuad }
                            }
                        }
                        Rectangle {
                            width: 2
                            height: 9
                            radius: 1
                            color: Theme.accentPrimary
                            SequentialAnimation on height {
                                running: mediaIsland.isPlaying && SystemState.activeTrackArt === ""
                                loops: Animation.Infinite
                                NumberAnimation { to: 13; duration: 260; easing.type: Easing.InOutQuad }
                                NumberAnimation { to: 5; duration: 280; easing.type: Easing.InOutQuad }
                                NumberAnimation { to: 10; duration: 230; easing.type: Easing.InOutQuad }
                            }
                        }
                    }
                }

                // Контурный прогресс трека (микро-полоска внизу капсулы)
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 3
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 16
                    height: 2
                    radius: 1
                    color: Theme.bgElevated

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.max(2, parent.width * Math.min(1.0, Math.max(0.0, SystemState.activeTrackRatio)))
                        radius: 1
                        color: Theme.accentPrimary
                    }
                }
            }

            // =====================================================================
            // 3. НИЖНЯЯ КАПСУЛА: МОНОЛИТНАЯ ЗАПИСЬ + OSD + СТАТУСЫ + ПРИВАТНОСТЬ
            // =====================================================================
            BarDown {
                barWindow: barWindow
            }
        }
    }
}