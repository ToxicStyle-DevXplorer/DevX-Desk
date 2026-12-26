pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../../../theme"
import "../../../services"

RowLayout {
    id: netTop
    required property var netRoot
    readonly property var sty: netRoot.sty
    Layout.fillWidth: true
    spacing: 8

    // Интерактивное орбитальное лого: ЛКМ = рефреш, ПКМ = Airplane, удержание = Heal
    Item {
        id: netLogoEmblem
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44
        scale: netReactorMouse.pressed ? 0.90 : (netReactorHover.hovered ? 1.05 : 1.0)
        Behavior on scale { enabled: netTop.sty.allowAnims; NumberAnimation { duration: netTop.netRoot.animFast; easing.type: Easing.OutBack } }

        readonly property color reactorAccent: (!netTop.netRoot.internetOnline || netTop.netRoot.captivePortalDetected)
                                             ? netTop.sty.dangerSolid
                                             : (netTop.netRoot.airplaneMode ? netTop.sty.warningSolid : (netTop.netRoot.vpnActive ? (netTop.sty.isDark ? "#A855F7" : "#7C3AED") : (netTop.netRoot.usbTetherActive ? netTop.sty.info : netTop.sty.accent)))
        readonly property real arcRatio: netTop.netRoot.airplaneMode
                                       ? 0.0
                                       : (netTop.netRoot.ethActive || netTop.netRoot.usbTetherActive ? Math.max(0.18, netTop.netRoot.channelLoadRatio) : Math.max(0.08, netTop.netRoot.signalPct / 100.0))

        // Внешняя орбита с 6 маркерами
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: netTop.netRoot.isCurrentTab && !netTop.netRoot.airplaneMode && netTop.sty.allowAnims
                from: 0; to: 360
                duration: netTop.netRoot.hasActiveTraffic ? 2400 : 18000
                loops: Animation.Infinite
            }

            Repeater {
                model: 6
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 60
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 1.5
                        width: 2.6
                        height: 1.5
                        radius: 0.75
                        scale: (netReactorHover.hovered || netTop.netRoot.hasActiveTraffic) ? 1.2 : 0.8
                        color: (netReactorHover.hovered || netTop.netRoot.hasActiveTraffic) ? netLogoEmblem.reactorAccent : netTop.sty.matrixOff
                        Behavior on scale { enabled: netTop.sty.allowAnims; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                        Behavior on color { enabled: netTop.sty.allowAnims; ColorAnimation { duration: netTop.netRoot.animFast } }
                    }
                }
            }
        }

        // Внутренняя встречная орбита
        Item {
            anchors.fill: parent
            anchors.margins: 4
            RotationAnimator on rotation {
                running: netTop.netRoot.isCurrentTab && !netTop.netRoot.airplaneMode && netTop.sty.allowAnims
                from: 360; to: 0
                duration: netTop.netRoot.hasActiveTraffic ? 1700 : 13000
                loops: Animation.Infinite
            }

            Repeater {
                model: 4
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 90 + 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 1.5
                        height: 1.5
                        radius: 0.75
                        color: netTop.sty.textDim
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
                strokeColor: netTop.sty.matrixOff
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
            color: netTop.sty.card
            border.width: 1
            border.color: !netTop.netRoot.internetOnline ? netTop.sty.dangerSolid : (netReactorHover.hovered ? netLogoEmblem.reactorAccent : netTop.sty.border)
            Behavior on border.color { enabled: netTop.sty.allowAnims; ColorAnimation { duration: netTop.netRoot.animFast } }

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                rotation: netTop.netRoot.logoSpinAngle
                text: netTop.netRoot.airplaneMode ? "󰀝" : (netTop.netRoot.usbTetherActive ? "󰕓" : (netTop.netRoot.ethActive ? "󰈀" : (SystemState.wifiEnabled ? "󰤨" : "󰤭")))
                textFormat: Text.PlainText
                font.family: netTop.sty.fontMono
                font.pixelSize: 15
                color: netLogoEmblem.reactorAccent
                Behavior on color { enabled: netTop.sty.allowAnims; ColorAnimation { duration: netTop.netRoot.animSmooth } }
            }
        }

        HoverHandler { id: netReactorHover; enabled: netTop.netRoot.isCurrentTab }
        MouseArea {
            id: netReactorMouse
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) netTop.netRoot.toggleAirplaneMode();
                else netTop.netRoot.refreshAllNet(true);
            }
            onPressAndHold: netTop.netRoot.runAutoHeal()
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
            target: netTop.netRoot
            function onInternetOnlineChanged(): void {
                if (netTop.sty.allowAnims) netUpdateAnim.restart();
                else { netMetaBox.slideOffset = 0; netMetaBox.slideAlpha = 1.0; }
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
                text: netTop.netRoot.airplaneMode ? "AIRPLANE" : (netTop.netRoot.activeIface.toUpperCase() + " · " + (netTop.netRoot.ethActive ? netTop.netRoot.ethLinkSpeed : netTop.netRoot.wifiBand))
                textFormat: Text.PlainText
                font.family: netTop.sty.fontMono; font.pixelSize: 9; font.bold: true
                color: netTop.sty.textDim
                elide: Text.ElideRight
            }

            Rectangle {
                visible: netTop.netRoot.captivePortalDetected || !netTop.netRoot.internetOnline
                Layout.preferredHeight: 14
                Layout.preferredWidth: alertNetTxt.implicitWidth + 6
                radius: netTop.sty.rad(4)
                color: Qt.alpha(netTop.sty.dangerSolid, 0.18)
                border.width: 1
                border.color: netTop.sty.dangerSolid
                Text {
                    id: alertNetTxt
                    anchors.centerIn: parent
                    text: netTop.netRoot.captivePortalDetected ? "PORTAL" : "OFFLINE"
                    textFormat: Text.PlainText
                    font.family: netTop.sty.fontMono; font.pixelSize: 7; font.bold: true
                    color: netTop.sty.danger
                }
            }

            Item { Layout.fillWidth: true }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            opacity: netMetaBox.slideAlpha
            transform: Translate { x: netMetaBox.slideOffset }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: netTop.netRoot.airplaneMode ? "OFF" : (netTop.netRoot.internetOnline ? (netTop.netRoot.pingMs + "ms") : "LOSS")
                    textFormat: Text.PlainText
                    font.family: netTop.sty.fontMono; font.pixelSize: 17; font.bold: true
                    color: netTop.sty.text
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !netTop.netRoot.airplaneMode
                    text: "↓" + netTop.netRoot.rxRateText + " ↑" + netTop.netRoot.txRateText
                    textFormat: Text.PlainText
                    font.family: netTop.sty.fontMono; font.pixelSize: 8; font.bold: true
                    color: netTop.netRoot.hasActiveTraffic ? netTop.sty.info : netTop.sty.textDim
                }
            }
        }
    }

    // 3 кнопки управления интерфейсами: WI-FI/USB, BT, VPN
    Row {
        spacing: 4

        Rectangle {
            id: wifiBtn
            height: 44
            width: 74
            radius: netTop.sty.rad(7)
            readonly property color btnAccent: netTop.netRoot.usbTetherActive ? netTop.sty.info : netTop.sty.accent
            readonly property bool isActive: SystemState.wifiEnabled || netTop.netRoot.usbTetherActive
            color: isActive ? btnAccent : (wifiHover.hovered ? Qt.alpha(btnAccent, 0.14) : netTop.sty.card)
            border.width: 1
            border.color: isActive ? btnAccent : (wifiHover.hovered ? btnAccent : netTop.sty.border)
            scale: wifiMa.pressed ? 0.94 : 1.0

            Behavior on color { enabled: netTop.sty.allowAnims; ColorAnimation { duration: netTop.netRoot.animFast } }
            Behavior on border.color { enabled: netTop.sty.allowAnims; ColorAnimation { duration: netTop.netRoot.animFast } }
            Behavior on scale { enabled: netTop.sty.allowAnims; NumberAnimation { duration: netTop.netRoot.animFast; easing.type: Easing.OutQuint } }

            Column {
                anchors.centerIn: parent
                width: parent.width - 8
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: netTop.netRoot.usbTetherActive ? "󰕓 USB" : (SystemState.wifiEnabled ? "󰤨 WI-FI" : "󰤭 OFF")
                    textFormat: Text.PlainText
                    font.family: netTop.sty.fontMono; font.pixelSize: 8; font.bold: true
                    color: wifiBtn.isActive ? netTop.sty.onAccent : netTop.sty.text
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: netTop.netRoot.usbTetherActive ? netTop.netRoot.usbIfaceName : (SystemState.wifiEnabled ? netTop.netRoot.ssidName : "DISABLED")
                    textFormat: Text.PlainText
                    font.family: netTop.sty.fontMono; font.pixelSize: 7; font.bold: true
                    color: wifiBtn.isActive ? netTop.sty.onAccent : netTop.sty.textDim
                }
            }

            HoverHandler { id: wifiHover; enabled: netTop.netRoot.isCurrentTab }
            MouseArea {
                id: wifiMa
                anchors.fill: parent
                hoverEnabled: false
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        netTop.netRoot.activeDrawer = (netTop.netRoot.activeDrawer === "wifi" ? "" : "wifi");
                        if (netTop.netRoot.activeDrawer === "wifi" && !netTop.netRoot.wifiScanProc.running) netTop.netRoot.wifiScanProc.running = true;
                    } else {
                        SystemState.toggleWifi();
                    }
                }
            }
        }

        Rectangle {
            height: 44
            width: 42
            radius: netTop.sty.rad(7)
            color: SystemState.btEnabled ? netTop.sty.accent : (btHover.hovered ? Qt.alpha(netTop.sty.accent, 0.14) : netTop.sty.card)
            border.width: 1
            border.color: SystemState.btEnabled ? netTop.sty.accent : (btHover.hovered ? netTop.sty.accent : netTop.sty.border)
            scale: btMa.pressed ? 0.94 : 1.0

            Behavior on color { enabled: netTop.sty.allowAnims; ColorAnimation { duration: netTop.netRoot.animFast } }
            Behavior on border.color { enabled: netTop.sty.allowAnims; ColorAnimation { duration: netTop.netRoot.animFast } }
            Behavior on scale { enabled: netTop.sty.allowAnims; NumberAnimation { duration: netTop.netRoot.animFast; easing.type: Easing.OutQuint } }

            Column {
                anchors.centerIn: parent
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.btEnabled ? "󰂯" : "󰂲"
                    textFormat: Text.PlainText
                    font.family: netTop.sty.fontMono; font.pixelSize: 12
                    color: SystemState.btEnabled ? netTop.sty.onAccent : netTop.sty.text
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.btEnabled ? "BT ON" : "BT"
                    textFormat: Text.PlainText
                    font.family: netTop.sty.fontMono; font.pixelSize: 7; font.bold: true
                    color: SystemState.btEnabled ? netTop.sty.onAccent : netTop.sty.textDim
                }
            }

            HoverHandler { id: btHover; enabled: netTop.netRoot.isCurrentTab }
            MouseArea {
                id: btMa
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemState.toggleBluetooth()
            }
        }

        Rectangle {
            height: 44
            width: 50
            radius: netTop.sty.rad(7)
            readonly property color vpnCol: netTop.sty.isDark ? "#A855F7" : "#7C3AED"
            color: netTop.netRoot.vpnActive ? vpnCol : (vpnHover.hovered ? Qt.alpha(vpnCol, 0.14) : netTop.sty.card)
            border.width: 1
            border.color: netTop.netRoot.vpnActive ? vpnCol : (vpnHover.hovered ? vpnCol : netTop.sty.border)
            scale: vpnMa.pressed ? 0.94 : 1.0

            Behavior on color { enabled: netTop.sty.allowAnims; ColorAnimation { duration: netTop.netRoot.animFast } }
            Behavior on border.color { enabled: netTop.sty.allowAnims; ColorAnimation { duration: netTop.netRoot.animFast } }
            Behavior on scale { enabled: netTop.sty.allowAnims; NumberAnimation { duration: netTop.netRoot.animFast; easing.type: Easing.OutQuint } }

            Column {
                anchors.centerIn: parent
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: netTop.netRoot.vpnActive ? "󰖂" : "󰦞"
                    textFormat: Text.PlainText
                    font.family: netTop.sty.fontMono; font.pixelSize: 12
                    color: netTop.netRoot.vpnActive ? "#FFFFFF" : netTop.sty.text
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: netTop.netRoot.vpnActive ? (netTop.netRoot.wanCountry + "·VPN") : "VPN"
                    textFormat: Text.PlainText
                    font.family: netTop.sty.fontMono; font.pixelSize: 7; font.bold: true
                    color: netTop.netRoot.vpnActive ? "#FFFFFF" : netTop.sty.textDim
                }
            }

            HoverHandler { id: vpnHover; enabled: netTop.netRoot.isCurrentTab }
            MouseArea {
                id: vpnMa
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: netTop.netRoot.toggleVpn()
            }
        }
    }
}
