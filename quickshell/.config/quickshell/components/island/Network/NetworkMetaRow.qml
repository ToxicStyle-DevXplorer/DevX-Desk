pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../theme"

RowLayout {
    id: metaRow
    required property var netRoot
    readonly property var sty: netRoot.sty
    Layout.fillWidth: true
    spacing: 4

    // Капсула сигнала / канала
    Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: sigTxt.implicitWidth + 10
        radius: metaRow.sty.rad(6)
        color: metaRow.sty.card
        border.width: 1
        border.color: metaRow.sty.border
        Text {
            id: sigTxt
            anchors.centerIn: parent
            text: metaRow.netRoot.ethActive
                  ? ("󰈀 " + metaRow.netRoot.ethLinkSpeed)
                  : ("󰤨 " + metaRow.netRoot.signalPct + "% · " + metaRow.netRoot.wifiChanWidth)
            textFormat: Text.PlainText
            font.family: metaRow.sty.fontMono; font.pixelSize: 7; font.bold: true; color: metaRow.sty.text
        }
    }

    // Интерактивный IP (ЛКМ = копировать IP, ПКМ = открыть роутер)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 22
        radius: metaRow.sty.rad(6)
        color: ipHover.hovered ? Qt.alpha(metaRow.sty.accent, 0.12) : metaRow.sty.card
        border.width: 1
        border.color: ipHover.hovered ? metaRow.sty.accent : metaRow.sty.border
        scale: ipMa.pressed ? 0.96 : 1.0

        Behavior on color { enabled: metaRow.sty.allowAnims; ColorAnimation { duration: metaRow.netRoot.animFast } }
        Behavior on border.color { enabled: metaRow.sty.allowAnims; ColorAnimation { duration: metaRow.netRoot.animFast } }
        Behavior on scale { enabled: metaRow.sty.allowAnims; NumberAnimation { duration: metaRow.netRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            width: parent.width - 8
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: metaRow.netRoot.localIp + " · " + metaRow.netRoot.wanCountry
            textFormat: Text.PlainText
            font.family: metaRow.sty.fontMono; font.pixelSize: 7; font.bold: true; color: metaRow.sty.accent
        }

        HoverHandler { id: ipHover; enabled: metaRow.netRoot.isCurrentTab }
        MouseArea {
            id: ipMa
            anchors.fill: parent
            hoverEnabled: false
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) Quickshell.execDetached(["xdg-open", "http://" + metaRow.netRoot.gatewayIp]);
                else metaRow.netRoot.copyText(metaRow.netRoot.localIp, "LAN IP COPIED");
            }
        }
    }

    // Переключатель DNS
    Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: dnsTxt.implicitWidth + 10
        radius: metaRow.sty.rad(6)
        color: metaRow.netRoot.dnsModeIdx > 0 ? metaRow.sty.accent : (dnsHover.hovered ? Qt.alpha(metaRow.sty.accent, 0.14) : metaRow.sty.card)
        border.width: 1
        border.color: (metaRow.netRoot.dnsModeIdx > 0 || dnsHover.hovered) ? metaRow.sty.accent : metaRow.sty.border
        scale: dnsMa.pressed ? 0.93 : 1.0

        Behavior on color { enabled: metaRow.sty.allowAnims; ColorAnimation { duration: metaRow.netRoot.animFast } }
        Behavior on border.color { enabled: metaRow.sty.allowAnims; ColorAnimation { duration: metaRow.netRoot.animFast } }
        Behavior on scale { enabled: metaRow.sty.allowAnims; NumberAnimation { duration: metaRow.netRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            id: dnsTxt
            anchors.centerIn: parent
            text: "DNS:" + metaRow.netRoot.dnsModes[metaRow.netRoot.dnsModeIdx]
            textFormat: Text.PlainText
            font.family: metaRow.sty.fontMono; font.pixelSize: 7; font.bold: true
            color: metaRow.netRoot.dnsModeIdx > 0 ? metaRow.sty.onAccent : metaRow.sty.text
        }

        HoverHandler { id: dnsHover; enabled: metaRow.netRoot.isCurrentTab }
        MouseArea { id: dnsMa; anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: metaRow.netRoot.cycleDns() }
    }

    // Кнопка QR-кода Wi-Fi
    Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: 26
        radius: metaRow.sty.rad(6)
        color: metaRow.netRoot.activeDrawer === "qr" ? metaRow.sty.accent : (qrHover.hovered ? Qt.alpha(metaRow.sty.accent, 0.14) : metaRow.sty.card)
        border.width: 1
        border.color: (metaRow.netRoot.activeDrawer === "qr" || qrHover.hovered) ? metaRow.sty.accent : metaRow.sty.border
        scale: qrMa.pressed ? 0.93 : 1.0

        Behavior on color { enabled: metaRow.sty.allowAnims; ColorAnimation { duration: metaRow.netRoot.animFast } }
        Behavior on border.color { enabled: metaRow.sty.allowAnims; ColorAnimation { duration: metaRow.netRoot.animFast } }
        Behavior on scale { enabled: metaRow.sty.allowAnims; NumberAnimation { duration: metaRow.netRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "QR"
            textFormat: Text.PlainText
            font.family: metaRow.sty.fontMono; font.pixelSize: 7; font.bold: true
            color: metaRow.netRoot.activeDrawer === "qr" ? metaRow.sty.onAccent : metaRow.sty.text
        }
        HoverHandler { id: qrHover; enabled: metaRow.netRoot.isCurrentTab }
        MouseArea {
            id: qrMa
            anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
            onClicked: {
                metaRow.netRoot.activeDrawer = (metaRow.netRoot.activeDrawer === "qr" ? "" : "qr");
                if (metaRow.netRoot.activeDrawer === "qr" && !metaRow.netRoot.qrGenProc.running) metaRow.netRoot.qrGenProc.running = true;
            }
        }
    }

    // Кнопка скрытых инструментов
    Rectangle {
        Layout.preferredHeight: 22
        Layout.preferredWidth: 42
        radius: metaRow.sty.rad(6)
        color: metaRow.netRoot.activeDrawer === "dev" ? metaRow.sty.accent : (devHover.hovered ? Qt.alpha(metaRow.sty.accent, 0.14) : metaRow.sty.card)
        border.width: 1
        border.color: (metaRow.netRoot.activeDrawer === "dev" || devHover.hovered) ? metaRow.sty.accent : metaRow.sty.border
        scale: devMa.pressed ? 0.93 : 1.0

        Behavior on color { enabled: metaRow.sty.allowAnims; ColorAnimation { duration: metaRow.netRoot.animFast } }
        Behavior on border.color { enabled: metaRow.sty.allowAnims; ColorAnimation { duration: metaRow.netRoot.animFast } }
        Behavior on scale { enabled: metaRow.sty.allowAnims; NumberAnimation { duration: metaRow.netRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: metaRow.netRoot.activeDrawer === "dev" ? "TOOLS ▴" : "TOOLS ▾"
            textFormat: Text.PlainText
            font.family: metaRow.sty.fontMono; font.pixelSize: 7; font.bold: true
            color: metaRow.netRoot.activeDrawer === "dev" ? metaRow.sty.onAccent : metaRow.sty.accent
        }

        HoverHandler { id: devHover; enabled: metaRow.netRoot.isCurrentTab }
        MouseArea {
            id: devMa
            anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
            onClicked: metaRow.netRoot.activeDrawer = (metaRow.netRoot.activeDrawer === "dev" ? "" : "dev")
        }
    }
}
