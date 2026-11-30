import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../services"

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
        property int lastWsBeforeEmpty: -1
        function toggleEmptyWorkspace() {
            if (lastWsBeforeEmpty > 0) {
                Hyprland.dispatch("workspace " + lastWsBeforeEmpty);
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
                Hyprland.dispatch("workspace " + emptyWs);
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
        Rectangle {
            id: topIsland
            readonly property int slotStep: 17
            readonly property int activeIndex: Math.max(0, Math.min(barWindow.maxVisibleWs - 1, barWindow.activeWsId - 1))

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


            // Колёсико мыши: переключение воркспейсов
            WheelHandler {
                target: topIsland
                onWheel: (event) => {
                    if (event.angleDelta.y > 0) {
                        Hyprland.dispatch("workspace e-1");
                    } else if (event.angleDelta.y < 0) {
                        Hyprland.dispatch("workspace e+1");
                    }
                }
            }

            // Микро-жесты по topIsland: СКМ (devx-wall), ПКМ (PowerMenu), Двойной клик (пустой воркспейс)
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

                // Жидкая пилюля с физикой растяжения и анимацией жевания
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
                        // Анимация жевания при перемещении
                        text: (stretchTimer.running && pillYAnim.running) ? "󰊠" : "󰮯"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.bgBase
                    }
                }

                // Индикаторы воркспейсов: точки или вертикальные микро-риски
                Repeater {
                    model: barWindow.maxVisibleWs

                    delegate: Item {
                        required property int index
                        readonly property int wsId: index + 1
                        readonly property bool isCurrent: barWindow.activeWsId === wsId
                        readonly property int winCount: barWindow.wsWindowCount(wsId)
                        readonly property bool occupied: winCount > 0
                        readonly property bool isUrgent: SystemState.urgentWsId === wsId
                        readonly property string appGlyph: barWindow.wsAppGlyph(wsId)

                        y: index * topIsland.slotStep
                        width: 18
                        height: topIsland.slotStep

                        // Иконка приложения (терминал / браузер / редактор)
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

                        // Обычная точка / микро-риска, если окно другого типа или стол пуст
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
                            cursorShape: Qt.PointingHandCursor
                            z: 10
                            onClicked: Hyprland.dispatch("workspace " + wsId)
                        }
                    }
                }
            }

            // --- ИНДИКАТОР SPECIAL WORKSPACE (SCRATCHPAD) ---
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

            // Тонкий разделитель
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

            // --- КНОПКА ПЕРЕКЛЮЧЕНИЯ ОКОН (WIN CYCLE) СО СКРОЛЛОМ ---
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
                            Hyprland.dispatch("cyclenext prev");
                        } else if (event.angleDelta.y < 0) {
                            Hyprland.dispatch("cyclenext");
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
                            Hyprland.dispatch("cyclenext prev");
                        } else {
                            Hyprland.dispatch("cyclenext");
                        }
                    }
                }
            }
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
                    layer.enabled: true
                    layer.smooth: true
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
                            running: mediaIsland.isPlaying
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
                            running: mediaIsland.isPlaying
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
                            running: mediaIsland.isPlaying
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
                            running: mediaIsland.isPlaying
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
        Rectangle {
            id: bottomIsland
            readonly property bool osdMode: SystemState.osdVisible
            readonly property bool layoutOsd: osdMode && SystemState.osdType === "layout"
            readonly property bool isOverheated: SystemState.cpuTemp >= 85
            readonly property int notifCount: NotifService.history.count

            x: (barWindow.shown || osdMode) ? 11 : -44
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10

            width: 28

            height: osdMode ? 102 : (contentColumn.implicitHeight + 16)
            radius: width / 2
            color: Theme.bgBase

            border.width: isOverheated ? 1 : 0
            border.color: isOverheated ? "#ff3333" : "transparent"

            clip: true
            antialiasing: true

            Canvas {
                anchors.fill: parent
                z: 20
                visible: !bottomIsland.isOverheated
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
                    let r = (width - 1.2) / 2;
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

            scale: bottomIslandMouse.pressed ? 0.95 : 1.0
            Behavior on scale {
                NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
            }
            Behavior on x {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
            Behavior on height {
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }
            Behavior on border.color {
                ColorAnimation { duration: 160 }
            }

            // Пульсация рамки при перегреве CPU >= 85°C
            SequentialAnimation on border.color {
                running: bottomIsland.isOverheated
                loops: Animation.Infinite
                ColorAnimation { to: "#ff3333"; duration: 400 }
                ColorAnimation { to: "#770000"; duration: 400 }
            }

            // Скролл по bottomIsland: громкость ±5%, с Shift — яркость ±5%
            WheelHandler {
                target: bottomIsland
                acceptedModifiers: Qt.NoModifier | Qt.ShiftModifier
                onWheel: (event) => {
                    let step = (event.angleDelta.y > 0) ? 5 : -5;
                    if (event.modifiers & Qt.ShiftModifier) {
                        SystemState.setBrightnessPercent(SystemState.brightness + step);
                        SystemState.showOsd("brightness");
                    } else {
                        SystemState.setVolumePercent(SystemState.volume + step);
                        SystemState.showOsd("volume");
                    }
                }
            }

            // Клики по bottomIsland: ЛКМ CC, СКМ Mute, ПКМ Dash, Долгое нажатие (500мс) DND
            MouseArea {
                id: bottomIslandMouse
                anchors.fill: parent
                z: 5
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                pressAndHoldInterval: 500

                property bool held: false
                onPressAndHold: {
                    held = true;
                    NotifService.toggleDnd();
                }
                onClicked: (mouse) => {
                    if (held) {
                        held = false;
                        return;
                    }
                    if (mouse.button === Qt.LeftButton) {
                        SystemState.toggleControlCenter();
                    } else if (mouse.button === Qt.MiddleButton) {
                        SystemState.toggleMute();
                    } else if (mouse.button === Qt.RightButton) {
                        SystemState.toggleDashboard();
                    }
                }
                onReleased: {
                    held = false;
                }
            }

            // Общий вертикальный контейнер содержимого
            Column {
                id: contentColumn
                anchors.centerIn: parent
                spacing: 6
                width: parent.width

                // --- ЕДИНЫЙ МОНОЛИТНЫЙ МОРФИНГ ПРИ ЗАПИСИ ЭКРАНА ---
                Item {
                    id: recSection
                    width: parent.width
                    height: SystemState.isRecording ? 30 : 0
                    visible: height > 0
                    clip: true

                    Behavior on height {
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 2

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 7
                            height: 7
                            radius: 3.5
                            color: "#ff5555"

                            SequentialAnimation on opacity {
                                running: SystemState.isRecording
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.25; duration: 600 }
                                NumberAnimation { to: 1.0; duration: 600 }
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: SystemState.formatTimeSec(SystemState.recordingSeconds)
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: "#ff5555"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        z: 15
                        onClicked: SystemState.toggleScreenRecord()
                    }
                }

                // Разделитель под секцией записи
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: SystemState.isRecording && !bottomIsland.osdMode
                    width: 10
                    height: 1
                    color: "#ff5555"
                    opacity: 0.5
                }

                // --- БЕЙДЖ НЕПРОЧИТАННЫХ УВЕДОМЛЕНИЙ НА ВЕРХНЕМ КРАЕ ---
                Item {
                    id: notifBadge
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 18
                    height: 12
                    visible: bottomIsland.notifCount > 0 && !bottomIsland.osdMode

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.max(12, notifText.implicitWidth + 6)
                        height: 12
                        radius: 6
                        color: Theme.accentPrimary

                        Text {
                            id: notifText
                            anchors.centerIn: parent
                            text: bottomIsland.notifCount > 9 ? "9+" : ("" + bottomIsland.notifCount)
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: Theme.bgBase
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -2
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        z: 15
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.MiddleButton) {
                                NotifService.clearHistory();
                            } else {
                                SystemState.openControlCenterTab("notifs");
                            }
                        }
                    }
                }

                // --- ДИОДЫ ПРИВАТНОСТИ (МИКРОФОН И КАМЕРА) ---
                Row {
                    id: privacyLeds
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4
                    visible: (SystemState.micActive || SystemState.camActive) && !bottomIsland.osdMode

                    // Оранжевый диод микрофона
                    Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        color: "#ff9e64"
                        visible: SystemState.micActive
                        SequentialAnimation on opacity {
                            running: SystemState.micActive
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.35; duration: 500 }
                            NumberAnimation { to: 1.0; duration: 500 }
                        }
                    }

                    // Зеленый диод веб-камеры
                    Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        color: "#9ece6a"
                        visible: SystemState.camActive
                        SequentialAnimation on opacity {
                            running: SystemState.camActive
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.35; duration: 500 }
                            NumberAnimation { to: 1.0; duration: 500 }
                        }
                    }
                }

                // --- OSD РАСКЛАДКИ (EN / RU) ---
                Column {
                    id: layoutCol
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4
                    visible: bottomIsland.layoutOsd

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰌌"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: Theme.accentPrimary
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: SystemState.layout
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                // --- OSD ГРОМКОСТИ И ЯРКОСТИ ---
                Column {
                    id: osdCol
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 86
                    spacing: 5
                    visible: bottomIsland.osdMode && !bottomIsland.layoutOsd

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: SystemState.osdType === "volume"
                              ? (SystemState.muted || SystemState.volume === 0 ? "󰖁" : "󰕾")
                              : "󰃠"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        color: Theme.accentPrimary
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 4
                        height: 48
                        radius: 2
                        color: Theme.bgElevated

                        Rectangle {
                            id: osdFillBar
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            radius: 2
                            readonly property int pct: SystemState.osdType === "volume"
                                                     ? (SystemState.muted ? 0 : SystemState.volume)
                                                     : SystemState.brightness
                            height: Math.max(5, parent.height * Math.min(100, Math.max(0, pct)) / 100)
                            color: Theme.accentPrimary
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: SystemState.osdType === "volume"
                              ? (SystemState.muted ? "MUTE" : SystemState.volume + "%")
                              : (SystemState.brightness + "%")
                        font.family: Theme.fontMono
                        font.pixelSize: 7
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                // --- ОСНОВНЫЕ СТАТУСЫ СИСТЕМЫ И БАТАРЕЯ ---
                Column {
                    id: statusCol
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6
                    visible: !bottomIsland.osdMode

                    // WiFi
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: SystemState.wifiEnabled ? "󰤨" : "󰤭"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: SystemState.wifiEnabled ? Theme.textPrimary : Theme.textSecondary
                        opacity: SystemState.wifiEnabled ? 1.0 : 0.55
                    }

                    // Bluetooth
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: SystemState.btEnabled ? "󰂯" : "󰂲"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: SystemState.btEnabled ? Theme.textPrimary : Theme.textSecondary
                        opacity: SystemState.btEnabled ? 1.0 : 0.55
                    }

                    // Power Profile
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: SystemState.powerProfile === "performance" ? "󱐋"
                            : (SystemState.powerProfile === "power-saver" ? "󰌪" : "󰓅")
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: SystemState.powerProfile === "performance" ? Theme.accentPrimary : Theme.textPrimary
                    }

                    // Индикаторы железа: CapsLock, VPN, USB
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 3
                        visible: SystemState.capsLockOn || SystemState.vpnActive || SystemState.usbMounted

                        Text {
                            visible: SystemState.capsLockOn
                            text: "󰬈"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.accentPrimary
                        }
                        Text {
                            visible: SystemState.vpnActive
                            text: "󰖂"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: "#7aa2f7"
                        }
                        Text {
                            visible: SystemState.usbMounted
                            text: "󱊞"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: "#bb9af7"
                        }
                    }

                    // Тонкий разделитель перед батареей
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: SystemState.hasBattery
                        width: 10
                        height: 1
                        color: Theme.bgElevated
                    }

                    // Иконка батареи с плавной анимацией при Charging
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: SystemState.hasBattery
                        width: 14
                        height: 14

                        property int chargePhase: 0
                        Timer {
                            interval: 450
                            running: SystemState.batteryStatus === "Charging"
                            repeat: true
                            onTriggered: parent.chargePhase = (parent.chargePhase + 1) % 4
                        }

                        Text {
                            anchors.centerIn: parent
                            text: {
                                if (SystemState.batteryStatus === "Charging") {
                                    switch (parent.chargePhase) {
                                        case 0: return "󰂆";
                                        case 1: return "󰂈";
                                        case 2: return "󰂉";
                                        default: return "󰂄";
                                    }
                                }
                                if (SystemState.batteryPercent <= 15) return "󰂃";
                                if (SystemState.batteryPercent <= 30) return "󰁻";
                                if (SystemState.batteryPercent <= 60) return "󰁽";
                                if (SystemState.batteryPercent <= 85) return "󰁿";
                                return "󰁹";
                            }
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: (SystemState.batteryPercent <= 20 && SystemState.batteryStatus !== "Charging")
                                   ? "#ff5555"
                                   : Theme.accentPrimary
                        }
                    }
                }

                // --- ТОЧКА НЕСИНХРОНИЗИРОВАННОГО GIT В САМОМ НИЗУ ---
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 4
                    height: 4
                    radius: 2
                    visible: SystemState.gitDirty && !bottomIsland.osdMode
                    color: "#e0af68"
                    antialiasing: true
                }
            }
        }
        }
    }
}
