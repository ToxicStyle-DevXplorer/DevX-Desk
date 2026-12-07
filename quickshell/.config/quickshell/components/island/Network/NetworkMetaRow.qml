import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

RowLayout {
    required property var netRoot
    Layout.fillWidth: true
    spacing: 4

    // Капсула сигнала / канала
    Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: sigTxt.implicitWidth + 10
        radius: 6
        color: Theme.bgElevated
        border.width: 1
        border.color: Theme.borderDefault
        Text {
            id: sigTxt
            anchors.centerIn: parent
            text: netRoot.ethActive
                  ? ("󰈀 " + netRoot.ethLinkSpeed)
                  : ("󰤨 " + netRoot.signalPct + "% · " + netRoot.wifiChanWidth)
            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
        }
    }

    // Интерактивный IP (ЛКМ = копировать IP, ПКМ = открыть роутер)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 22
        radius: 6
        color: ipHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.12) : Theme.bgElevated
        border.width: 1
        border.color: ipHover.hovered ? Theme.accentPrimary : Theme.borderDefault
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
            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.accentPrimary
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
        radius: 6
        color: netRoot.dnsModeIdx > 0 ? Theme.accentPrimary : (dnsHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
        border.width: 1
        border.color: (netRoot.dnsModeIdx > 0 || dnsHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
        scale: dnsMa.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            id: dnsTxt
            anchors.centerIn: parent
            text: "DNS:" + netRoot.dnsModes[netRoot.dnsModeIdx]
            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
            color: netRoot.dnsModeIdx > 0 ? Theme.bgBase : Theme.textPrimary
        }

        HoverHandler { id: dnsHover }
        MouseArea { id: dnsMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: netRoot.cycleDns() }
    }

    // Кнопка QR-кода Wi-Fi
    Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: 26
        radius: 6
        color: netRoot.activeDrawer === "qr" ? Theme.accentPrimary : (qrHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
        border.width: 1
        border.color: (netRoot.activeDrawer === "qr" || qrHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
        scale: qrMa.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

        Text { anchors.centerIn: parent; text: "QR"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: netRoot.activeDrawer === "qr" ? Theme.bgBase : Theme.textPrimary }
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
        radius: 6
        color: netRoot.activeDrawer === "dev" ? Theme.accentPrimary : (devHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
        border.width: 1
        border.color: (netRoot.activeDrawer === "dev" || devHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
        scale: devMa.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: netRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: netRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            text: netRoot.activeDrawer === "dev" ? "TOOLS ▴" : "TOOLS ▾"
            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
            color: netRoot.activeDrawer === "dev" ? Theme.bgBase : Theme.accentPrimary
        }

        HoverHandler { id: devHover }
        MouseArea {
            id: devMa
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: netRoot.activeDrawer = (netRoot.activeDrawer === "dev" ? "" : "dev")
        }
    }
}
