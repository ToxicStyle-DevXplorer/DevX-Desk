import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

RowLayout {
    required property var sysRoot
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

        readonly property color ringColor: sysRoot.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
        readonly property real loadRatio: Math.max(0.04, Math.min(1.0, SystemState.cpuUsage / 100.0))

        // Векторный реактор на GPU (Shape.CurveRenderer вместо Canvas)
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                strokeWidth: 2.0
                strokeColor: Qt.rgba(1, 1, 1, 0.08)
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
                strokeColor: Qt.rgba(1, 1, 1, 0.12)
                fillColor: Qt.rgba(1, 1, 1, 0.03)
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
                duration: (sysRoot.fastTelemetryProc.running || sysRoot.fanBoostActive || SystemState.cpuUsage >= 75) ? 1600 : 7500
                loops: Animation.Infinite
                running: sysRoot.isCurrentTab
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
                color: Qt.rgba(1, 1, 1, 0.35)
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 1
            }
        }

        // Центральный глиф с импульсным поворотом на клик
        Text {
            anchors.centerIn: parent
            text: sysRoot.icon
            font.family: Theme.fontMono
            font.pixelSize: 16
            color: reactorHover.hovered ? Theme.textPrimary : reactorLogo.ringColor
            rotation: sysRoot.logoSpinAngle
            scale: reactorMouse.pressed ? 0.88 : (reactorHover.hovered ? 1.06 : 1.0)

            Behavior on scale { NumberAnimation { duration: sysRoot.animFast } }
            Behavior on color { ColorAnimation { duration: sysRoot.animFast } }
        }

        HoverHandler { id: reactorHover }

        MouseArea {
            id: reactorMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.LeftButton) sysRoot.triggerManualRefresh();
                else if (mouse.button === Qt.RightButton) sysRoot.cyclePowerProfile();
                else if (mouse.button === Qt.MiddleButton) sysRoot.launchMonitorTool();
            }
            onPressAndHold: sysRoot.copyFastfetchSummary()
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
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: sysRoot.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
            }

            Text {
                text: SystemState.cpuTemp + "°C"
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: sysRoot.thermalColor(SystemState.cpuTemp)
            }

            Text {
                text: "·"
                font.family: Theme.fontMono
                font.pixelSize: 10
                color: Theme.textSecondary
            }

            Text {
                text: "RAM " + SystemState.ramPercent + "%"
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: "#38BDF8"
            }

            Text {
                text: "·"
                font.family: Theme.fontMono
                font.pixelSize: 10
                color: Theme.textSecondary
            }

            Text {
                text: "BAT " + SystemState.batteryPercent + "%"
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: sysRoot.isCharging ? "#22C55E" : (SystemState.batteryPercent < sysRoot.lowAlertPct ? "#F43F5E" : Theme.textPrimary)
            }

            Item { Layout.fillWidth: true }
        }

        // Строка 2: Питание, ядро и тревожные индикаторы (только при отклонении)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: sysRoot.powerWattsText + " · " + sysRoot.batTimeLeft
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: Theme.textSecondary
            }

            Text {
                text: "·"
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: Theme.textSecondary
            }

            Text {
                text: (sysRoot.kernelRebootNeeded ? "REBOOT " : "") + sysRoot.kernelShort
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: sysRoot.kernelRebootNeeded
                color: sysRoot.kernelRebootNeeded ? "#F59E0B" : Theme.textSecondary
            }

            Text {
                visible: sysRoot.pkgUpdatesCount > 0 && sysRoot.failedUnits.length === 0 && sysRoot.lastUsbDev === ""
                text: "· UPD " + sysRoot.pkgUpdatesCount
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: sysRoot.pkgUpdatesCount > 40 ? "#38BDF8" : Theme.textSecondary
            }

            // Критический индикатор упавшего юнита systemd
            Rectangle {
                visible: sysRoot.failedUnits.length > 0
                enabled: sysRoot.failedUnits.length > 0
                radius: 3
                implicitWidth: fixTxt.implicitWidth + 8
                implicitHeight: 15
                color: Qt.rgba(0.96, 0.25, 0.37, 0.18)
                border.width: 1
                border.color: "#F43F5E"

                Text {
                    id: fixTxt
                    anchors.centerIn: parent
                    text: "FIX " + sysRoot.failedUnits[0]
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: "#F43F5E"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.restartFailedUnit(sysRoot.failedUnits[0])
                }
            }

            // Индикатор подключённого USB накопителя
            Rectangle {
                visible: sysRoot.lastUsbDev !== ""
                enabled: sysRoot.lastUsbDev !== ""
                radius: 3
                implicitWidth: usbChipTxt.implicitWidth + 8
                implicitHeight: 15
                color: Qt.rgba(0.22, 0.74, 0.97, 0.16)
                border.width: 1
                border.color: "#38BDF8"

                Text {
                    id: usbChipTxt
                    anchors.centerIn: parent
                    text: "MOUNT " + sysRoot.lastUsbLabel
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: "#38BDF8"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.mountLastUsb()
                }
            }

            Item { Layout.fillWidth: true }
        }
    }

    // -------------------------------------------------------------
    // 3. ПРАВАЯ ГРУППА: БЫСТРЫЕ ТУМБЛЕРЫ + КНОПКИ ДРОВЕРОВ (Row без смещения хитбоксов)
    // -------------------------------------------------------------
    Column {
        Layout.alignment: Qt.AlignVCenter
        spacing: 4

        // Верхний ряд: Лимит АКБ + Профиль питания
        Row {
            anchors.right: parent.right
            spacing: 4

            Rectangle {
                radius: 3
                width: Math.max(42, saveBtnTxt.implicitWidth + 10)
                height: 20
                color: sysRoot.conservationMode ? "#22C55E" : (saveHover.hovered ? Qt.rgba(0.13, 0.77, 0.37, 0.22) : Qt.rgba(1, 1, 1, 0.05))
                border.width: 1
                border.color: sysRoot.conservationMode ? "#22C55E" : Qt.rgba(1, 1, 1, 0.14)
                Behavior on color { ColorAnimation { duration: sysRoot.animFast } }

                Text {
                    id: saveBtnTxt
                    anchors.centerIn: parent
                    text: sysRoot.conservationMode ? ("SAVE " + sysRoot.saveThresholdPct + "%") : "100%"
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: sysRoot.conservationMode ? Theme.bgBase : Theme.textPrimary
                }
                HoverHandler { id: saveHover }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.toggleConservationMode()
                }
            }

            Rectangle {
                readonly property color pCol: sysRoot.powerProfile === "power-saver" ? "#38BDF8" : (sysRoot.powerProfile === "performance" ? "#F43F5E" : Theme.accentPrimary)
                radius: 3
                width: Math.max(38, profBtnTxt.implicitWidth + 10)
                height: 20
                color: profHover.hovered ? pCol : Qt.rgba(pCol.r, pCol.g, pCol.b, 0.15)
                border.width: 1
                border.color: pCol
                Behavior on color { ColorAnimation { duration: sysRoot.animFast } }

                Text {
                    id: profBtnTxt
                    anchors.centerIn: parent
                    text: sysRoot.powerProfile === "power-saver" ? "SAVER" : (sysRoot.powerProfile === "performance" ? "PERF" : "BAL")
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: profHover.hovered ? Theme.bgBase : parent.pCol
                }
                HoverHandler { id: profHover }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.cyclePowerProfile()
                }
            }
        }

        // Нижний ряд: Кнопки выдвижных панелей (SCOPE / TOOLS)
        Row {
            anchors.right: parent.right
            spacing: 4

            Rectangle {
                readonly property bool active: sysRoot.activeDrawer === "scope"
                radius: 3
                width: Math.max(42, scopeChipTxt.implicitWidth + 10)
                height: 20
                color: active ? Theme.accentPrimary : (scopeChipHover.hovered ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05))
                border.width: 1
                border.color: active ? Theme.accentPrimary : Qt.rgba(1, 1, 1, 0.14)
                Behavior on color { ColorAnimation { duration: sysRoot.animFast } }

                Text {
                    id: scopeChipTxt
                    anchors.centerIn: parent
                    text: "SCOPE"
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: parent.active ? Theme.bgBase : Theme.textSecondary
                }
                HoverHandler { id: scopeChipHover }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.toggleDrawer("scope")
                }
            }

            Rectangle {
                readonly property bool active: sysRoot.activeDrawer === "tools"
                radius: 3
                width: Math.max(42, toolsChipTxt.implicitWidth + 10)
                height: 20
                color: active ? Theme.accentPrimary : (sysRoot.fanBoostActive ? Qt.rgba(0.22, 0.74, 0.97, 0.2) : (toolsChipHover.hovered ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05)))
                border.width: 1
                border.color: active ? Theme.accentPrimary : (sysRoot.fanBoostActive ? "#38BDF8" : Qt.rgba(1, 1, 1, 0.14))
                Behavior on color { ColorAnimation { duration: sysRoot.animFast } }

                Text {
                    id: toolsChipTxt
                    anchors.centerIn: parent
                    text: sysRoot.fanBoostActive ? ("MAX " + sysRoot.fanBoostLeftSec + "s") : "TOOLS"
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: parent.active ? Theme.bgBase : (sysRoot.fanBoostActive ? "#38BDF8" : Theme.textSecondary)
                }
                HoverHandler { id: toolsChipHover }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sysRoot.toggleDrawer("tools")
                }
            }
        }
    }
}
