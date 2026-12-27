pragma ComponentBehavior: Bound
import QtQuick
import "../../../../services"

Item {
    id: bottomIsland
    required property var barWindow
    readonly property var ui: barWindow.ui

    readonly property bool osdMode: SystemState.osdVisible
    readonly property bool layoutOsd: osdMode && SystemState.osdType === "layout"
    readonly property bool isOverheated: SystemState.cpuTemp >= 85
    readonly property bool isLowBattery: SystemState.hasBattery && SystemState.batteryPercent <= 15 && SystemState.batteryStatus !== "Charging"
    readonly property int notifCount: NotifService.history.count
    readonly property bool containsPointer: islandHoverHandler.hovered
    readonly property bool isVisibleOnScreen: barWindow.shown || osdMode

    property string clipMiniStatus: ""

    function triggerClipNotice(label: string): void {
        clipMiniStatus = label || "COPY";
        clipStatusTimer.restart();
    }

    Timer {
        id: clipStatusTimer
        interval: 950
        onTriggered: bottomIsland.clipMiniStatus = ""
    }

    // Позиционирование справа сверху
    anchors.right: parent.right
    anchors.rightMargin: barWindow.barMargin
    y: isVisibleOnScreen ? barWindow.visibleY : barWindow.hiddenY
    width: Math.max(120, contentRow.implicitWidth + 28)
    height: barWindow.plaqueHeight

    Behavior on y {
        enabled: !bottomIsland.ui.perfMode
        NumberAnimation { duration: bottomIsland.ui.uiDur(210); easing.type: bottomIsland.ui.uiEaseStd }
    }
    Behavior on width {
        enabled: !bottomIsland.ui.perfMode
        NumberAnimation { duration: bottomIsland.ui.uiDur(180); easing.type: bottomIsland.ui.uiEaseStd }
    }

    // Пиксель-арт пергаментная табличка
    Canvas {
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        readonly property bool darkFlag: bottomIsland.ui.isDark
        onDarkFlagChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: bottomIsland.ui.paintParchmentPlaque(getContext("2d"), width, height)
    }

    HoverHandler { id: islandHoverHandler }

    // Скролл по правой табличке: громкость ±5%, с Shift — яркость ±5%
    WheelHandler {
        target: bottomIsland
        acceptedModifiers: Qt.NoModifier | Qt.ShiftModifier
        onWheel: function(event) {
            const step = (event.angleDelta.y > 0) ? 5 : -5;
            if (event.modifiers & Qt.ShiftModifier) {
                const curB = SystemState.brightness;
                if ((step > 0 && curB >= 100) || (step < 0 && curB <= 0)) {
                    SystemState.showOsd("brightness");
                    return;
                }
                SystemState.setBrightnessPercent(curB + step);
                SystemState.showOsd("brightness");
            } else {
                const curV = SystemState.volume;
                if ((step > 0 && curV >= 100) || (step < 0 && curV <= 0)) {
                    SystemState.showOsd("volume");
                    return;
                }
                SystemState.setVolumePercent(curV + step);
                SystemState.showOsd("volume");
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 2
        hoverEnabled: false
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        pressAndHoldInterval: 500

        property bool held: false
        onPressAndHold: function(mouse) {
            if (mouse.modifiers !== Qt.NoModifier) return;
            held = true;
            NotifService.toggleDnd();
        }
        onClicked: function(mouse) {
            if (held) { held = false; return; }
            const ctrl = (mouse.modifiers & Qt.ControlModifier) !== 0;
            const shift = (mouse.modifiers & Qt.ShiftModifier) !== 0;

            if (ctrl && shift && mouse.button === Qt.MiddleButton) { bottomIsland.barWindow.wipeClipboard(); return; }
            if (ctrl && !shift && mouse.button === Qt.LeftButton) { bottomIsland.barWindow.copySystemSnapshot(); return; }
            if (shift && !ctrl && mouse.button === Qt.LeftButton) { bottomIsland.barWindow.searchPrimary(); return; }
            if (shift && !ctrl && mouse.button === Qt.MiddleButton) { bottomIsland.barWindow.copyAccentHex(); return; }
            if (shift && !ctrl && mouse.button === Qt.RightButton) { bottomIsland.barWindow.appendClipInbox(); return; }

            if (mouse.button === Qt.LeftButton) SystemState.toggleControlCenter();
            else if (mouse.button === Qt.MiddleButton) SystemState.toggleMute();
            else if (mouse.button === Qt.RightButton) SystemState.toggleDashboard();
        }
        onReleased: held = false
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 8
        z: 10

        // --- ЗАПИСЬ ЭКРАНА ---
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            visible: SystemState.isRecording

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 4
                color: bottomIsland.ui.pxRedBadge
                border.width: 1
                border.color: bottomIsland.ui.pxOutline
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemState.formatTimeSec(SystemState.recordingSeconds)
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs9
                font.bold: true
                color: bottomIsland.ui.pxRedBadge
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemState.toggleScreenRecord()
            }
        }

        // --- OSD: РАСКЛАДКА ---
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            visible: bottomIsland.layoutOsd

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf11c"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs13
                color: bottomIsland.ui.pxOrangeBadge
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemState.layout
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs12
                font.bold: true
                color: bottomIsland.ui.pxInk
            }
        }

        // --- OSD: ГОРИЗОНТАЛЬНЫЙ ПИКСЕЛЬНЫЙ ПОЛЗУНОК ГРОМКОСТИ / ЯРКОСТИ ---
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            visible: bottomIsland.osdMode && !bottomIsland.layoutOsd

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemState.osdType === "volume"
                      ? (SystemState.muted || SystemState.volume === 0 ? "\uf026" : "\uf028")
                      : "\uf185"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs13
                color: bottomIsland.ui.pxOrangeBadge
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 96
                height: 10
                color: bottomIsland.ui.pxParchmentShade
                border.width: 2
                border.color: bottomIsland.ui.pxOutline

                readonly property real pct: Math.max(0, Math.min(100,
                    SystemState.osdType === "volume"
                    ? (SystemState.muted ? 0 : SystemState.volume)
                    : SystemState.brightness))

                Rectangle {
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 2 }
                    width: Math.round((parent.width - 4) * parent.pct / 100.0)
                    color: SystemState.osdType === "volume" ? bottomIsland.ui.pxLeafGreen : bottomIsland.ui.pxGoldBg
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemState.osdType === "volume"
                      ? (SystemState.muted ? "MUTE" : SystemState.volume + "%")
                      : (SystemState.brightness + "%")
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs10
                font.bold: true
                color: bottomIsland.ui.pxInk
            }
        }

        // --- ОСНОВНОЙ РЯД СТАТУСОВ (КАК НА ФОТО) ---
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            visible: !bottomIsland.osdMode

            // 1. Красный медальон уведомлений 9+
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                visible: bottomIsland.notifCount > 0

                Rectangle {
                    anchors.fill: parent
                    radius: 11
                    color: bottomIsland.ui.pxRedBadge
                    border.width: 2
                    border.color: bottomIsland.ui.pxOutline

                    Text {
                        anchors.centerIn: parent
                        text: bottomIsland.notifCount > 9 ? "9+" : String(bottomIsland.notifCount)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: bottomIsland.ui.uiFontMono
                        font.pixelSize: bottomIsland.ui.fs9
                        font.bold: true
                        color: "#fff9ec"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: function(mouse) {
                        if (mouse.button === Qt.MiddleButton) NotifService.clearHistory();
                        else SystemState.openControlCenterTab("notifs");
                    }
                }
            }

            // 2. Зачёркнутый колокольчик / звук (DND или Mute)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: SystemState.muted || NotifService.dndEnabled
                text: NotifService.dndEnabled ? "\uf1f6" : "\uf026"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs13
                color: bottomIsland.ui.pxRedBadge
            }

            // 3. Wi-Fi
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemState.wifiEnabled ? "\uf1eb" : "\uf127"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs13
                color: SystemState.wifiEnabled ? bottomIsland.ui.pxInk : bottomIsland.ui.pxInkDim
                opacity: SystemState.wifiEnabled ? 1.0 : 0.55
            }

            // 4. Bluetooth (стальной синий, как на фото)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf293"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs13
                color: SystemState.btEnabled ? bottomIsland.ui.pxBlueBt : bottomIsland.ui.pxInkDim
                opacity: SystemState.btEnabled ? 1.0 : 0.50
            }

            // 5. Профиль питания (оливковый лист / молния / весы)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemState.powerProfile === "performance" ? "\uf0e7"
                    : (SystemState.powerProfile === "power-saver" ? "\uf06c" : "\uf24e")
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs13
                color: SystemState.powerProfile === "performance" ? bottomIsland.ui.pxOrangeBadge : bottomIsland.ui.pxLeafGreen
            }

            // 6. Буфер обмена (янтарная иконка картинки / ссылки / текста)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: bottomIsland.barWindow.clipType !== "empty" || bottomIsland.clipMiniStatus !== ""
                text: bottomIsland.clipMiniStatus !== ""
                      ? bottomIsland.clipMiniStatus
                      : (bottomIsland.barWindow.clipType === "image" ? "\uf03e"
                         : (bottomIsland.barWindow.clipType === "link" ? "\uf0c1" : "\uf0c5"))
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.clipMiniStatus !== "" ? bottomIsland.ui.fs9 : bottomIsland.ui.fs13
                font.bold: bottomIsland.clipMiniStatus !== ""
                color: bottomIsland.ui.pxAmber
            }

            // 7. VPN / Mic / Cam / CapsLock
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: SystemState.vpnActive
                text: "\uf023"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs11
                color: bottomIsland.ui.pxBlueBt
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: SystemState.micActive || SystemState.camActive
                text: SystemState.camActive ? "\uf03d" : "\uf130"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs11
                color: bottomIsland.ui.pxOrangeBadge
            }

            // 8. Горизонтальная пиксельная батарейка с зелёным заполнением
            Item {
                id: batGauge
                anchors.verticalCenter: parent.verticalCenter
                visible: SystemState.hasBattery
                width: 22
                height: 12

                property int chargePhase: 0
                readonly property bool isCharging: SystemState.batteryStatus === "Charging"
                readonly property int effPct: isCharging
                    ? Math.min(100, Math.max(18, SystemState.batteryPercent + chargePhase * 8))
                    : Math.max(0, Math.min(100, SystemState.batteryPercent))

                Timer {
                    interval: 450
                    running: batGauge.isCharging && bottomIsland.barWindow.shown && !bottomIsland.osdMode && !bottomIsland.ui.perfMode
                    repeat: true
                    onTriggered: batGauge.chargePhase = (batGauge.chargePhase + 1) % 4
                }

                // Корпус батареи
                Rectangle {
                    x: 0; y: 0; width: 19; height: 12
                    color: bottomIsland.ui.pxParchmentLight
                    border.width: 2
                    border.color: bottomIsland.ui.pxOutline

                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 2 }
                        width: Math.max(2, Math.round((parent.width - 4) * batGauge.effPct / 100.0))
                        color: (SystemState.batteryPercent <= 20 && !batGauge.isCharging)
                               ? bottomIsland.ui.pxRedBadge
                               : bottomIsland.ui.pxLeafGreen
                    }
                }
                // Клемма справа
                Rectangle {
                    x: 19; y: 3; width: 3; height: 6
                    color: bottomIsland.ui.pxOutline
                }
            }

            // 9. Счётчик процента заряда / раскладки с тёплым золотым сиянием
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(18, tailTxt.implicitWidth + 6)
                height: 20

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width + 2
                    height: 18
                    radius: 9
                    color: Qt.alpha(bottomIsland.ui.pxLanternGlow, bottomIsland.isLowBattery ? 0.55 : 0.34)
                }

                Text {
                    id: tailTxt
                    anchors.centerIn: parent
                    text: SystemState.hasBattery ? String(SystemState.batteryPercent) : SystemState.layout
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs11
                    font.bold: true
                    color: bottomIsland.isLowBattery ? bottomIsland.ui.pxRedBadge : bottomIsland.ui.pxInk
                }
            }
        }
    }
}