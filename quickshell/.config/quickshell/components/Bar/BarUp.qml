import QtQuick
import Quickshell.Hyprland
import "../../theme"
import "../../services"

Rectangle {
    id: topIsland
    required property var barWindow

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