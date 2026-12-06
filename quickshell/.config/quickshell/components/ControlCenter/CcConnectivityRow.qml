import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

RowLayout {
    required property var cc
    Layout.fillWidth: true
    spacing: 8

    // Wi-Fi пилюля с мягким неоновым ореолом при включении
    Rectangle {
        Layout.preferredHeight: 28
        Layout.preferredWidth: Math.min(148, wifiRow.implicitWidth + 18)
        radius: 9
        color: SystemState.wifiEnabled ? Theme.accentPrimary : Theme.bgCard
        border.width: 1
        border.color: cc.activePopover === "wifi" ? Theme.textPrimary
                    : (SystemState.wifiEnabled ? Theme.accentPrimary : Theme.borderDefault)

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 12
            color: "transparent"
            border.width: 2
            border.color: Theme.accentPrimary
            opacity: SystemState.wifiEnabled ? 0.28 : 0.0
        }

        Row {
            id: wifiRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                width: Math.min(104, implicitWidth)
                elide: Text.ElideRight
                text: SystemState.wifiEnabled ? ("󰤨 " + (SystemState.wifiSsid || "ON")) : "󰤭 OFF"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: SystemState.wifiEnabled ? Theme.bgBase : Theme.textSecondary
            }

            Text {
                text: cc.activePopover === "wifi" ? "▴" : "▾"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: SystemState.wifiEnabled ? Theme.bgBase : Theme.textSecondary
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                cc.pendingWifiSsid = "";
                if (mouse.button === Qt.RightButton || mouse.x > width - 24) {
                    cc.activePopover = (cc.activePopover === "wifi") ? "" : "wifi";
                    if (cc.activePopover === "wifi") SystemState.refreshControlCenter();
                } else {
                    cc.activePopover = "";
                    SystemState.toggleWifi();
                }
            }
        }
    }

    // Bluetooth пилюля
    Rectangle {
        Layout.preferredHeight: 28
        Layout.preferredWidth: btRow.implicitWidth + 18
        radius: 9
        color: SystemState.btEnabled ? Theme.accentPrimary : Theme.bgCard
        border.width: 1
        border.color: cc.activePopover === "bt" ? Theme.textPrimary
                    : (SystemState.btEnabled ? Theme.accentPrimary : Theme.borderDefault)

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 12
            color: "transparent"
            border.width: 2
            border.color: Theme.accentPrimary
            opacity: SystemState.btEnabled ? 0.28 : 0.0
        }

        Row {
            id: btRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                text: SystemState.btEnabled ? "󰂯 BT" : "󰂲 BT"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: SystemState.btEnabled ? Theme.bgBase : Theme.textSecondary
            }

            Text {
                text: cc.activePopover === "bt" ? "▴" : "▾"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: SystemState.btEnabled ? Theme.bgBase : Theme.textSecondary
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                cc.pendingWifiSsid = "";
                if (mouse.button === Qt.RightButton || mouse.x > width - 24) {
                    cc.activePopover = (cc.activePopover === "bt") ? "" : "bt";
                    if (cc.activePopover === "bt") SystemState.refreshControlCenter();
                } else {
                    cc.activePopover = "";
                    SystemState.toggleBluetooth();
                }
            }
        }
    }

    Item { Layout.fillWidth: true }
}
