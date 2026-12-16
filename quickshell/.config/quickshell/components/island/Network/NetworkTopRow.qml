import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import ".."

RowLayout {
    required property var netRoot
    Layout.fillWidth: true
    spacing: 8

    // Интерактивное орбитальное лого: ЛКМ = рефреш, ПКМ = Airplane, удержание = Heal
    Item {
        id: netLogoEmblem
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44
        scale: netReactorMouse.pressed ? 0.90 : (netReactorMouse.containsMouse ? 1.05 : 1.0)
        Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutBack } }

        readonly property color reactorAccent: (!netRoot.internetOnline || netRoot.captivePortalDetected)
                                             ? "#F43F5E"
                                             : (netRoot.airplaneMode ? "#F59E0B" : (netRoot.vpnActive ? "#A855F7" : (netRoot.usbTetherActive ? "#06B6D4" : Theme.uiAccent)))
        readonly property real arcRatio: netRoot.airplaneMode
                                       ? 0.0
                                       : (netRoot.ethActive || netRoot.usbTetherActive ? Math.max(0.18, netRoot.channelLoadRatio) : Math.max(0.08, netRoot.signalPct / 100.0))

        // Внешняя орбита с 6 маркерами
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: (netRoot.isCurrentTab && !netRoot.airplaneMode) && Theme.uiAllowAnims
                from: 0; to: 360
                duration: netRoot.hasActiveTraffic ? 2400 : 18000
                loops: Animation.Infinite
            }

            Repeater {
                model: 6
                delegate: Item {
                    anchors.fill: parent
                    rotation: index * 60
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 1.5
                        width: (netReactorMouse.containsMouse || netRoot.hasActiveTraffic) ? 3.2 : 2.0
                        height: 1.5
                        radius: 0.75
                        color: (netReactorMouse.containsMouse || netRoot.hasActiveTraffic) ? netLogoEmblem.reactorAccent : Theme.uiMatrixOff
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                        Behavior on color { ColorAnimation { duration: netRoot.animFast } }
                    }
                }
            }
        }

        // Внутренняя встречная орбита
        Item {
            anchors.fill: parent
            anchors.margins: 4
            RotationAnimator on rotation {
                running: (netRoot.isCurrentTab && !netRoot.airplaneMode) && Theme.uiAllowAnims
                from: 360; to: 0
                duration: netRoot.hasActiveTraffic ? 1700 : 13000
                loops: Animation.Infinite
            }

            Repeater {
                model: 4
                delegate: Item {
                    anchors.fill: parent
                    rotation: index * 90 + 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 1.5
                        height: 1.5
                        radius: 0.75
                        color: Theme.uiTextDim
                        opacity: 0.55
                    }
                }
            }
        }

        // Векторная дуга уровня сигнала / активности канала
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                strokeWidth: 2.0
                strokeColor: Theme.uiMatrixOff
                fillColor: "transparent"
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
            }

            ShapePath {
                strokeWidth: 2.0
                strokeColor: netLogoEmblem.reactorAccent
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                    startAngle: -90; sweepAngle: netLogoEmblem.arcRatio * 360
                }
            }
        }

        // Центральная капсула с вращающимся при рефреше глифом интерфейса
        Rectangle {
            width: 28
            height: 28
            radius: 14
            anchors.centerIn: parent
            color: Theme.uiCard
            border.width: 1
            border.color: !netRoot.internetOnline ? "#F43F5E" : (netReactorMouse.containsMouse ? netLogoEmblem.reactorAccent : Theme.uiBorder)
            Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }

            Text {
                anchors.centerIn: parent
                rotation: netRoot.logoSpinAngle
                text: netRoot.airplaneMode ? "󰀝" : (netRoot.usbTetherActive ? "󰕓" : (netRoot.ethActive ? "󰈀" : (SystemState.wifiEnabled ? "󰤨" : "󰤭")))
                font.family: Theme.uiFontMono
                font.pixelSize: 15
                color: netLogoEmblem.reactorAccent
                Behavior on color { ColorAnimation { duration: netRoot.animSmooth } }
            }
        }

        MouseArea {
            id: netReactorMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) netRoot.toggleAirplaneMode();
                else netRoot.refreshAllNet(true);
            }
            onPressAndHold: netRoot.runAutoHeal()
        }
    }

    // Основные метрики: интерфейс + чистый пинг + текущая скорость
    ColumnLayout {
        id: netMetaBox
        Layout.fillWidth: true
        spacing: 2

        property real slideOffset: 0
        property real slideAlpha: 1.0

        Connections {
            target: netRoot
            function onInternetOnlineChanged() {
                netUpdateAnim.restart();
            }
        }

        ParallelAnimation {
            id: netUpdateAnim
            NumberAnimation { target: netMetaBox; property: "slideOffset"; from: 6; to: 0; duration: 240; easing.type: Easing.OutExpo }
            NumberAnimation { target: netMetaBox; property: "slideAlpha"; from: 0.25; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            Text {
                text: netRoot.airplaneMode ? "AIRPLANE" : (netRoot.activeIface.toUpperCase() + " · " + (netRoot.ethActive ? netRoot.ethLinkSpeed : netRoot.wifiBand))
                font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
                color: Theme.uiTextDim
                elide: Text.ElideRight
            }

            // Бейдж тревоги показывается только при Captive Portal или Offline
            Rectangle {
                visible: netRoot.captivePortalDetected || !netRoot.internetOnline
                height: 14
                width: alertNetTxt.implicitWidth + 6
                radius: Theme.uiRad(4)
                color: Qt.rgba(0.96, 0.25, 0.37, 0.18)
                border.width: 1
                border.color: "#F43F5E"
                Text {
                    id: alertNetTxt
                    anchors.centerIn: parent
                    text: netRoot.captivePortalDetected ? "PORTAL" : "OFFLINE"
                    font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                    color: "#FCA5A5"
                }
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            opacity: netMetaBox.slideAlpha
            transform: Translate { x: netMetaBox.slideOffset }

            Text {
                text: netRoot.airplaneMode ? "OFF" : (netRoot.internetOnline ? (netRoot.pingMs + "ms") : "LOSS")
                font.family: Theme.uiFontMono; font.pixelSize: 17; font.bold: true
                color: Theme.uiText
            }

            Text {
                visible: !netRoot.airplaneMode
                text: "↓" + netRoot.rxRateText + " ↑" + netRoot.txRateText
                font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
                color: netRoot.hasActiveTraffic ? "#38BDF8" : Theme.uiTextDim
            }

            Item { Layout.fillWidth: true }
        }
    }

    // 3 кнопки управления интерфейсами: WI-FI/USB, BT, VPN
    Row {
        spacing: 4

        // WI-FI / USB (ЛКМ = вкл/выкл, ПКМ = список сетей)
        Rectangle {
            height: 44
            width: 74
            radius: Theme.uiRad(7)
            property color btnAccent: netRoot.usbTetherActive ? "#06B6D4" : Theme.uiAccent
            property bool isActive: SystemState.wifiEnabled || netRoot.usbTetherActive
            color: isActive ? btnAccent : (wifiHover.hovered ? Qt.alpha(btnAccent, 0.14) : Theme.uiCard)
            border.width: 1
            border.color: isActive ? btnAccent : (wifiHover.hovered ? btnAccent : Theme.uiBorder)
            scale: wifiMa.pressed ? 0.94 : 1.0

            Behavior on color { ColorAnimation { duration: netRoot.animFast } }
            Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

            Column {
                anchors.centerIn: parent
                width: parent.width - 8
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: netRoot.usbTetherActive ? "󰕓 USB" : (SystemState.wifiEnabled ? "󰤨 WI-FI" : "󰤭 OFF")
                    font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
                    color: parent.parent.isActive ? Theme.uiOnAccent : Theme.uiText
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: netRoot.usbTetherActive ? netRoot.usbIfaceName : (SystemState.wifiEnabled ? netRoot.ssidName : "DISABLED")
                    font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                    color: parent.parent.isActive ? Theme.uiOnAccent : Theme.uiTextDim
                }
            }

            HoverHandler { id: wifiHover }
            MouseArea {
                id: wifiMa
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        netRoot.activeDrawer = (netRoot.activeDrawer === "wifi" ? "" : "wifi");
                        if (netRoot.activeDrawer === "wifi" && !netRoot.wifiScanProc.running) netRoot.wifiScanProc.running = true;
                    } else {
                        SystemState.toggleWifi();
                    }
                }
            }
        }

        // BLUETOOTH
        Rectangle {
            height: 44
            width: 42
            radius: Theme.uiRad(7)
            color: SystemState.btEnabled ? Theme.uiAccent : (btHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiCard)
            border.width: 1
            border.color: SystemState.btEnabled ? Theme.uiAccent : (btHover.hovered ? Theme.uiAccent : Theme.uiBorder)
            scale: btMa.pressed ? 0.94 : 1.0

            Behavior on color { ColorAnimation { duration: netRoot.animFast } }
            Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

            Column {
                anchors.centerIn: parent
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.btEnabled ? "󰂯" : "󰂲"
                    font.family: Theme.uiFontMono; font.pixelSize: 12
                    color: SystemState.btEnabled ? Theme.uiOnAccent : Theme.uiText
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.btEnabled ? "BT ON" : "BT"
                    font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                    color: SystemState.btEnabled ? Theme.uiOnAccent : Theme.uiTextDim
                }
            }

            HoverHandler { id: btHover }
            MouseArea {
                id: btMa
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemState.toggleBluetooth()
            }
        }

        // VPN
        Rectangle {
            height: 44
            width: 50
            radius: Theme.uiRad(7)
            color: netRoot.vpnActive ? "#A855F7" : (vpnHover.hovered ? Qt.alpha("#A855F7", 0.14) : Theme.uiCard)
            border.width: 1
            border.color: netRoot.vpnActive ? "#C084FC" : (vpnHover.hovered ? "#A855F7" : Theme.uiBorder)
            scale: vpnMa.pressed ? 0.94 : 1.0

            Behavior on color { ColorAnimation { duration: netRoot.animFast } }
            Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

            Column {
                anchors.centerIn: parent
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: netRoot.vpnActive ? "󰖂" : "󰦞"
                    font.family: Theme.uiFontMono; font.pixelSize: 12
                    color: netRoot.vpnActive ? "#FFFFFF" : Theme.uiText
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: netRoot.vpnActive ? (netRoot.wanCountry + "·VPN") : "VPN"
                    font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                    color: netRoot.vpnActive ? "#FFFFFF" : Theme.uiTextDim
                }
            }

            HoverHandler { id: vpnHover }
            MouseArea {
                id: vpnMa
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: netRoot.toggleVpn()
            }
        }
    }
}
