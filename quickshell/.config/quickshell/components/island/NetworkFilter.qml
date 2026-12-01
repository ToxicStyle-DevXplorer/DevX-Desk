import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "network"
    property string icon: "󰤨"
    property string label: "NET"
    property bool expanded: false
    property real expandedHeight: 108
    signal requestCollapse()

    function onMiddleAction() {
        SystemState.toggleWifi();
    }

    property Component compactView: Text {
        text: (SystemState.wifiEnabled ? (SystemState.wifiSsid || "WIFI ON") : "WIFI OFF") +
              (SystemState.btEnabled ? " · BT" : "")
        font.family: Theme.fontMono
        font.pixelSize: 10
        font.bold: true
        color: Theme.textPrimary
    }

    property Component expandedView: RowLayout {
        anchors.fill: parent
        spacing: 8

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: 8
            color: SystemState.wifiEnabled ? Theme.accentPrimary : Theme.bgElevated
            border.width: 1
            border.color: SystemState.wifiEnabled ? Theme.accentPrimary : Theme.borderDefault
            Text {
                anchors.centerIn: parent
                text: SystemState.wifiEnabled ? ("󰤨 " + (SystemState.wifiSsid || "CONNECTED")) : "󰤭 WI-FI OFF"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: SystemState.wifiEnabled ? Theme.bgBase : Theme.textPrimary
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemState.toggleWifi() }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: 8
            color: SystemState.btEnabled ? Theme.accentPrimary : Theme.bgElevated
            border.width: 1
            border.color: SystemState.btEnabled ? Theme.accentPrimary : Theme.borderDefault
            Text {
                anchors.centerIn: parent
                text: SystemState.btEnabled ? "󰂯 BLUETOOTH ON" : "󰂲 BLUETOOTH OFF"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: SystemState.btEnabled ? Theme.bgBase : Theme.textPrimary
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemState.toggleBluetooth() }
        }
    }
}