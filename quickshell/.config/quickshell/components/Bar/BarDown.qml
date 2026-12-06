import QtQuick
import "../../theme"
import "../../services"

Rectangle {
    id: bottomIsland
    required property var barWindow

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
