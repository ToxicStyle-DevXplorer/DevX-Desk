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
    spacing: 4

    // Капсула сигнала / канала
    Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: sigTxt.implicitWidth + 10
        radius: Theme.uiRad(6)
        color: Theme.uiCard
        border.width: 1
        border.color: Theme.uiBorder
        Text {
            id: sigTxt
            anchors.centerIn: parent
            text: netRoot.ethActive
                  ? ("󰈀 " + netRoot.ethLinkSpeed)
                  : ("󰤨 " + netRoot.signalPct + "% · " + netRoot.wifiChanWidth)
            font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true; color: Theme.uiText
        }
    }

    // Интерактивный IP (ЛКМ = копировать IP, ПКМ = открыть роутер)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 22
        radius: Theme.uiRad(6)
        color: ipHover.hovered ? Qt.alpha(Theme.uiAccent, 0.12) : Theme.uiCard
        border.width: 1
        border.color: ipHover.hovered ? Theme.uiAccent : Theme.uiBorder
        scale: ipMa.pressed ? 0.96 : 1.0

        Behavior on color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            width: parent.width - 8
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: netRoot.localIp + " · " + netRoot.wanCountry
            font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true; color: Theme.uiAccent
        }

        HoverHandler { id: ipHover }
        MouseArea {
            id: ipMa
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) Quickshell.execDetached(["xdg-open", "http://" + netRoot.gatewayIp]);
                else netRoot.copyText(netRoot.localIp, "LAN IP COPIED");
            }
        }
    }

    // Переключатель DNS
    Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: dnsTxt.implicitWidth + 10
        radius: Theme.uiRad(6)
        color: netRoot.dnsModeIdx > 0 ? Theme.uiAccent : (dnsHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiCard)
        border.width: 1
        border.color: (netRoot.dnsModeIdx > 0 || dnsHover.hovered) ? Theme.uiAccent : Theme.uiBorder
        scale: dnsMa.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            id: dnsTxt
            anchors.centerIn: parent
            text: "DNS:" + netRoot.dnsModes[netRoot.dnsModeIdx]
            font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
            color: netRoot.dnsModeIdx > 0 ? Theme.uiOnAccent : Theme.uiText
        }

        HoverHandler { id: dnsHover }
        MouseArea { id: dnsMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: netRoot.cycleDns() }
    }

    // Кнопка QR-кода Wi-Fi
    Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: 26
        radius: Theme.uiRad(6)
        color: netRoot.activeDrawer === "qr" ? Theme.uiAccent : (qrHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiCard)
        border.width: 1
        border.color: (netRoot.activeDrawer === "qr" || qrHover.hovered) ? Theme.uiAccent : Theme.uiBorder
        scale: qrMa.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

        Text { anchors.centerIn: parent; text: "QR"; font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true; color: netRoot.activeDrawer === "qr" ? Theme.uiOnAccent : Theme.uiText }
        HoverHandler { id: qrHover }
        MouseArea {
            id: qrMa
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: {
                netRoot.activeDrawer = (netRoot.activeDrawer === "qr" ? "" : "qr");
                if (netRoot.activeDrawer === "qr" && !netRoot.qrGenProc.running) netRoot.qrGenProc.running = true;
            }
        }
    }

    // Кнопка скрытых инструментов (Hotspot, Metered, Proxy, Tunnel, ADB и др.)
    Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: 42
        radius: Theme.uiRad(6)
        color: netRoot.activeDrawer === "dev" ? Theme.uiAccent : (devHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiCard)
        border.width: 1
        border.color: (netRoot.activeDrawer === "dev" || devHover.hovered) ? Theme.uiAccent : Theme.uiBorder
        scale: devMa.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            text: netRoot.activeDrawer === "dev" ? "TOOLS ▴" : "TOOLS ▾"
            font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
            color: netRoot.activeDrawer === "dev" ? Theme.uiOnAccent : Theme.uiAccent
        }

        HoverHandler { id: devHover }
        MouseArea {
            id: devMa
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: netRoot.activeDrawer = (netRoot.activeDrawer === "dev" ? "" : "dev")
        }
    }
}
