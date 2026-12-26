pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../../../theme"
import "../../../services"

RowLayout {
    id: headerRow
    required property var sysRoot
    readonly property var sty: sysRoot.sty
    Layout.fillWidth: true
    Layout.preferredHeight: sysRoot.baseExpandedHeight - (sysRoot.gridGap * 2)
    spacing: 8

    // -------------------------------------------------------------
    // 1. ИНТЕРАКТИВНЫЙ ЛОГОТИП-РЕАКТОР (44x44)
    // -------------------------------------------------------------
    Item {
        id: reactorLogo
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44
        Layout.alignment: Qt.AlignVCenter

        readonly property color ringColor: headerRow.sysRoot.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
        readonly property real loadRatio: Math.max(0.04, Math.min(1.0, SystemState.cpuUsage / 100.0))

        // Векторный реактор на GPU (Shape.CurveRenderer вместо Canvas)
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                strokeWidth: 2.0
                strokeColor: headerRow.sty.matrixOff
                fillColor: "transparent"
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 19.5; radiusY: 19.5; startAngle: -90; sweepAngle: 360 }
            }

            ShapePath {
                strokeWidth: 2.2
                strokeColor: reactorLogo.ringColor
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 19.5; radiusY: 19.5; startAngle: -90; sweepAngle: reactorLogo.loadRatio * 360 }
            }

            ShapePath {
                strokeWidth: 1.0
                strokeColor: headerRow.sty.border
                fillColor: headerRow.sty.trackBg
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 13.5; radiusY: 13.5; startAngle: 0; sweepAngle: 360 }
            }
        }

        // Орбитальные маркеры (плавное вращение в покое, ускорение при активности)
        Item {
            id: orbitalRing
            anchors.fill: parent

            RotationAnimator on rotation {
                from: 0
                to: 360
                duration: (headerRow.sysRoot.fastTelemetryProc.running || headerRow.sysRoot.fanBoostActive || SystemState.cpuUsage >= 75) ? 1600 : 7500
                loops: Animation.Infinite
                running: headerRow.sysRoot.isCurrentTab && headerRow.sty.allowAnims
            }

            Rectangle {
                width: 3
                height: 3
                radius: 1.5
                color: reactorLogo.ringColor
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 1
            }

            Rectangle {
                width: 2.5
                height: 2.5
                radius: 1.25
                color: headerRow.sty.textDim
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 1
            }
        }

        // Центральный глиф с импульсным поворотом на клик
        Text {
            anchors.centerIn: parent
            text: headerRow.sysRoot.icon
            textFormat: Text.PlainText
            font.family: headerRow.sty.fontMono
            font.pixelSize: 16
            color: reactorHover.hovered ? headerRow.sty.text : reactorLogo.ringColor
            rotation: headerRow.sysRoot.logoSpinAngle
            scale: reactorMouse.pressed ? 0.88 : (reactorHover.hovered ? 1.06 : 1.0)

            Behavior on scale { enabled: headerRow.sty.allowAnims; NumberAnimation { duration: headerRow.sysRoot.animFast } }
            Behavior on color { enabled: headerRow.sty.allowAnims; ColorAnimation { duration: headerRow.sysRoot.animFast } }
        }

        HoverHandler { id: reactorHover; enabled: headerRow.sysRoot.isCurrentTab }

        MouseArea {
            id: reactorMouse
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.LeftButton) headerRow.sysRoot.triggerManualRefresh();
                else if (mouse.button === Qt.RightButton) headerRow.sysRoot.cyclePowerProfile();
                else if (mouse.button === Qt.MiddleButton) headerRow.sysRoot.launchMonitorTool();
            }
            onPressAndHold: headerRow.sysRoot.copyFastfetchSummary()
        }
    }

    // -------------------------------------------------------------
    // 2. ЦЕНТРАЛЬНАЯ СВОДКА ТЕЛЕМЕТРИИ И СТАТУСОВ
    // -------------------------------------------------------------
    ColumnLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        spacing: 4

        // Строка 1: Ключевые метрики
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "CPU " + SystemState.cpuUsage + "%"
                textFormat: Text.PlainText
                font.family: headerRow.sty.fontMono
                font.pixelSize: 10
                font.bold: true
                color: headerRow.sysRoot.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
            }

            Text {
                text: SystemState.cpuTemp + "°C"
                textFormat: Text.PlainText
                font.family: headerRow.sty.fontMono
                font.pixelSize: 10
                font.bold: true
                color: headerRow.sysRoot.thermalColor(SystemState.cpuTemp)
            }

            Text {
                text: "·"
                textFormat: Text.PlainText
                font.family: headerRow.sty.fontMono
                font.pixelSize: 10
                color: headerRow.sty.textDim
            }

            Text {
                text: "RAM " + SystemState.ramPercent + "%"
                textFormat: Text.PlainText
                font.family: headerRow.sty.fontMono
                font.pixelSize: 10
                font.bold: true
                color: headerRow.sty.info
            }

            Text {
                text: "·"
                textFormat: Text.PlainText
                font.family: headerRow.sty.fontMono
                font.pixelSize: 10
                color: headerRow.sty.textDim
            }

            Text {
                text: "BAT " + SystemState.batteryPercent + "%"
                textFormat: Text.PlainText
                font.family: headerRow.sty.fontMono
                font.pixelSize: 10
                font.bold: true
                color: headerRow.sysRoot.isCharging ? headerRow.sty.successSolid : (SystemState.batteryPercent < headerRow.sysRoot.lowAlertPct ? headerRow.sty.dangerSolid : headerRow.sty.text)
            }

            Item { Layout.fillWidth: true }
        }

        // Строка 2: Питание, ядро и тревожные индикаторы (только при отклонении)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: headerRow.sysRoot.powerWattsText + " · " + headerRow.sysRoot.batTimeLeft
                textFormat: Text.PlainText
                font.family: headerRow.sty.fontMono
                font.pixelSize: 9
                color: headerRow.sty.textDim
            }

            Text {
                text: "·"
                textFormat: Text.PlainText
                font.family: headerRow.sty.fontMono
                font.pixelSize: 9
                color: headerRow.sty.textDim
            }

            Text {
                text: (headerRow.sysRoot.kernelRebootNeeded ? "REBOOT " : "") + headerRow.sysRoot.kernelShort
                textFormat: Text.PlainText
                font.family: headerRow.sty.fontMono
                font.pixelSize: 9
                font.bold: headerRow.sysRoot.kernelRebootNeeded
                color: headerRow.sysRoot.kernelRebootNeeded ? headerRow.sty.warningSolid : headerRow.sty.textDim
            }

            Text {
                visible: headerRow.sysRoot.pkgUpdatesCount > 0 && headerRow.sysRoot.failedUnits.length === 0 && headerRow.sysRoot.lastUsbDev === ""
                text: "· UPD " + headerRow.sysRoot.pkgUpdatesCount
                textFormat: Text.PlainText
                font.family: headerRow.sty.fontMono
                font.pixelSize: 9
                color: headerRow.sysRoot.pkgUpdatesCount > 40 ? headerRow.sty.info : headerRow.sty.textDim
            }

            // Критический индикатор упавшего юнита systemd
            Rectangle {
                visible: headerRow.sysRoot.failedUnits.length > 0
                enabled: headerRow.sysRoot.failedUnits.length > 0
                radius: 3
                Layout.preferredWidth: fixTxt.implicitWidth + 8
                Layout.preferredHeight: 15
                color: Qt.alpha(headerRow.sty.dangerSolid, 0.18)
                border.width: 1
                border.color: headerRow.sty.dangerSolid

                Text {
                    id: fixTxt
                    anchors.centerIn: parent
                    text: headerRow.sysRoot.failedUnits.length > 0 ? ("FIX " + headerRow.sysRoot.failedUnits[0]) : ""
                    textFormat: Text.PlainText
                    font.family: headerRow.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: headerRow.sty.dangerSolid
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (headerRow.sysRoot.failedUnits.length > 0)
                            headerRow.sysRoot.restartFailedUnit(headerRow.sysRoot.failedUnits[0]);
                    }
                }
            }

            // Индикатор подключённого USB накопителя
            Rectangle {
                visible: headerRow.sysRoot.lastUsbDev !== ""
                enabled: headerRow.sysRoot.lastUsbDev !== ""
                radius: 3
                Layout.preferredWidth: usbChipTxt.implicitWidth + 8
                Layout.preferredHeight: 15
                color: Qt.alpha(headerRow.sty.info, 0.16)
                border.width: 1
                border.color: headerRow.sty.info

                Text {
                    id: usbChipTxt
                    anchors.centerIn: parent
                    text: "MOUNT " + headerRow.sysRoot.lastUsbLabel
                    textFormat: Text.PlainText
                    font.family: headerRow.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: headerRow.sty.info
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: headerRow.sysRoot.mountLastUsb()
                }
            }

            Item { Layout.fillWidth: true }
        }
    }

    // -------------------------------------------------------------
    // 3. ПРАВАЯ ГРУППА: БЫСТРЫЕ ТУМБЛЕРЫ + КНОПКИ ДРОВЕРОВ
    // -------------------------------------------------------------
    Column {
        Layout.alignment: Qt.AlignVCenter
        spacing: 4

        // Верхний ряд: Лимит АКБ + Профиль питания
        Row {
            anchors.right: parent.right
            spacing: 4

            Rectangle {
                id: saveBtn
                radius: 3
                width: Math.max(42, saveBtnTxt.implicitWidth + 10)
                height: 20
                color: headerRow.sysRoot.conservationMode ? headerRow.sty.successSolid : (saveHover.hovered ? Qt.alpha(headerRow.sty.successSolid, 0.22) : headerRow.sty.card)
                border.width: 1
                border.color: headerRow.sysRoot.conservationMode ? headerRow.sty.successSolid : headerRow.sty.border
                Behavior on color { enabled: headerRow.sty.allowAnims; ColorAnimation { duration: headerRow.sysRoot.animFast } }

                Text {
                    id: saveBtnTxt
                    anchors.centerIn: parent
                    text: headerRow.sysRoot.conservationMode ? ("SAVE " + headerRow.sysRoot.saveThresholdPct + "%") : "100%"
                    textFormat: Text.PlainText
                    font.family: headerRow.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: headerRow.sysRoot.conservationMode ? headerRow.sty.onAccent : headerRow.sty.text
                }
                HoverHandler { id: saveHover; enabled: headerRow.sysRoot.isCurrentTab }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: headerRow.sysRoot.toggleConservationMode()
                }
            }

            Rectangle {
                id: profBtn
                readonly property color pCol: headerRow.sysRoot.powerProfile === "power-saver"
                                              ? headerRow.sty.info
                                              : (headerRow.sysRoot.powerProfile === "performance" ? headerRow.sty.dangerSolid : headerRow.sty.accent)
                radius: 3
                width: Math.max(38, profBtnTxt.implicitWidth + 10)
                height: 20
                color: profHover.hovered ? profBtn.pCol : Qt.alpha(profBtn.pCol, 0.15)
                border.width: 1
                border.color: profBtn.pCol
                Behavior on color { enabled: headerRow.sty.allowAnims; ColorAnimation { duration: headerRow.sysRoot.animFast } }

                Text {
                    id: profBtnTxt
                    anchors.centerIn: parent
                    text: headerRow.sysRoot.powerProfile === "power-saver" ? "SAVER" : (headerRow.sysRoot.powerProfile === "performance" ? "PERF" : "BAL")
                    textFormat: Text.PlainText
                    font.family: headerRow.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: profHover.hovered ? headerRow.sty.onAccent : profBtn.pCol
                }
                HoverHandler { id: profHover; enabled: headerRow.sysRoot.isCurrentTab }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: headerRow.sysRoot.cyclePowerProfile()
                }
            }
        }

        // Нижний ряд: Кнопки выдвижных панелей (SCOPE / TOOLS)
        Row {
            anchors.right: parent.right
            spacing: 4

            Rectangle {
                id: scopeChip
                readonly property bool active: headerRow.sysRoot.activeDrawer === "scope"
                radius: 3
                width: Math.max(42, scopeChipTxt.implicitWidth + 10)
                height: 20
                color: scopeChip.active ? headerRow.sty.accent : (scopeChipHover.hovered ? Qt.alpha(headerRow.sty.text, 0.09) : headerRow.sty.card)
                border.width: 1
                border.color: scopeChip.active ? headerRow.sty.accent : headerRow.sty.border
                Behavior on color { enabled: headerRow.sty.allowAnims; ColorAnimation { duration: headerRow.sysRoot.animFast } }

                Text {
                    id: scopeChipTxt
                    anchors.centerIn: parent
                    text: "SCOPE"
                    textFormat: Text.PlainText
                    font.family: headerRow.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: scopeChip.active ? headerRow.sty.onAccent : headerRow.sty.textDim
                }
                HoverHandler { id: scopeChipHover; enabled: headerRow.sysRoot.isCurrentTab }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: headerRow.sysRoot.toggleDrawer("scope")
                }
            }

            Rectangle {
                id: toolsChip
                readonly property bool active: headerRow.sysRoot.activeDrawer === "tools"
                radius: 3
                width: Math.max(42, toolsChipTxt.implicitWidth + 10)
                height: 20
                color: toolsChip.active ? headerRow.sty.accent : (headerRow.sysRoot.fanBoostActive ? Qt.alpha(headerRow.sty.info, 0.2) : (toolsChipHover.hovered ? Qt.alpha(headerRow.sty.text, 0.09) : headerRow.sty.card))
                border.width: 1
                border.color: toolsChip.active ? headerRow.sty.accent : (headerRow.sysRoot.fanBoostActive ? headerRow.sty.info : headerRow.sty.border)
                Behavior on color { enabled: headerRow.sty.allowAnims; ColorAnimation { duration: headerRow.sysRoot.animFast } }

                Text {
                    id: toolsChipTxt
                    anchors.centerIn: parent
                    text: headerRow.sysRoot.fanBoostActive ? ("MAX " + headerRow.sysRoot.fanBoostLeftSec + "s") : "TOOLS"
                    textFormat: Text.PlainText
                    font.family: headerRow.sty.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: toolsChip.active ? headerRow.sty.onAccent : (headerRow.sysRoot.fanBoostActive ? headerRow.sty.info : headerRow.sty.textDim)
                }
                HoverHandler { id: toolsChipHover; enabled: headerRow.sysRoot.isCurrentTab }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: headerRow.sysRoot.toggleDrawer("tools")
                }
            }
        }
    }
}
