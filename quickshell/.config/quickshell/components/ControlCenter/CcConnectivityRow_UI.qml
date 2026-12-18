import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

RowLayout {
    id: connRow
    required property var cc
    readonly property real t: cc.shardT(0.0)
    Layout.fillWidth: true
    spacing: 8

    opacity: t
    transform: Translate { y: (1.0 - connRow.t) * -6 }

    // Wi-Fi пилюля (СКМ копирует SSID)
    Rectangle {
        id: wifiPill
        Layout.preferredHeight: 28
        Layout.preferredWidth: Math.min(148, wifiRow.implicitWidth + 18)
        radius: cc.uiRad(9)
        color: SystemState.wifiEnabled ? cc.uiAccent : cc.uiCard
        border.width: 1
        border.color: cc.activePopover === "wifi" ? cc.uiText
                    : (SystemState.wifiEnabled ? cc.uiAccent : cc.uiBorderDefault)
        antialiasing: true

        scale: wifiMouse.pressed ? 0.92 : (wifiMouse.containsMouse ? 1.03 : 1.0)
        Behavior on scale { NumberAnimation { duration: cc.uiDur(100); easing.type: Easing.OutBack } }
        Behavior on color { ColorAnimation { duration: cc.uiDur(140) } }

        // Глянцевый диагональный срез на активной пилюле
        Rectangle {
            visible: SystemState.wifiEnabled && !cc.perfMode
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            clip: true
            Rectangle {
                x: parent.width - 26
                y: -8
                width: 10
                height: parent.height + 16
                rotation: 24
                color: Qt.rgba(1, 1, 1, 0.26)
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: parent.radius + 3
            color: "transparent"
            border.width: 1.5
            border.color: cc.uiAccent
            opacity: SystemState.wifiEnabled ? 0.28 : 0.0
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(2, parent.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, SystemState.wifiEnabled ? 0.25 : 0.07)
        }

        Row {
            id: wifiRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                width: Math.min(104, implicitWidth)
                elide: Text.ElideRight
                text: SystemState.wifiEnabled ? ("󰤨 " + (SystemState.wifiSsid || "ON")) : "󰤭 OFF"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                font.bold: true
                color: SystemState.wifiEnabled ? cc.uiOnAccent : cc.uiTextDim
            }

            Text {
                text: cc.activePopover === "wifi" ? "▴" : "▾"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                font.bold: true
                color: SystemState.wifiEnabled ? cc.uiOnAccent : cc.uiTextDim
            }
        }

        MouseArea {
            id: wifiMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.MiddleButton) {
                    const ssid = SystemState.wifiSsid || (SystemState.wifiEnabled ? "ON" : "OFF");
                    cc.copyText(ssid, "SSID", "conn");
                    return;
                }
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
        id: btPill
        Layout.preferredHeight: 28
        Layout.preferredWidth: btRow.implicitWidth + 18
        radius: cc.uiRad(9)
        color: SystemState.btEnabled ? cc.uiAccent : cc.uiCard
        border.width: 1
        border.color: cc.activePopover === "bt" ? cc.uiText
                    : (SystemState.btEnabled ? cc.uiAccent : cc.uiBorderDefault)
        antialiasing: true

        scale: btMouse.pressed ? 0.92 : (btMouse.containsMouse ? 1.03 : 1.0)
        Behavior on scale { NumberAnimation { duration: cc.uiDur(100); easing.type: Easing.OutBack } }
        Behavior on color { ColorAnimation { duration: cc.uiDur(140) } }

        Rectangle {
            visible: SystemState.btEnabled && !cc.perfMode
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            clip: true
            Rectangle {
                x: parent.width - 22
                y: -8
                width: 9
                height: parent.height + 16
                rotation: 24
                color: Qt.rgba(1, 1, 1, 0.26)
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: parent.radius + 3
            color: "transparent"
            border.width: 1.5
            border.color: cc.uiAccent
            opacity: SystemState.btEnabled ? 0.28 : 0.0
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(2, parent.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, SystemState.btEnabled ? 0.25 : 0.07)
        }

        Row {
            id: btRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                text: SystemState.btEnabled ? "󰂯 BT" : "󰂲 BT"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                font.bold: true
                color: SystemState.btEnabled ? cc.uiOnAccent : cc.uiTextDim
            }

            Text {
                text: cc.activePopover === "bt" ? "▴" : "▾"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                font.bold: true
                color: SystemState.btEnabled ? cc.uiOnAccent : cc.uiTextDim
            }
        }

        MouseArea {
            id: btMouse
            anchors.fill: parent
            hoverEnabled: true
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

    // Кнопка-кристалл копирования HEX-акцента
    Rectangle {
        id: hexShardBtn
        Layout.preferredWidth: 28
        Layout.preferredHeight: 28
        radius: cc.uiRad(9)
        color: hexMouse.containsMouse ? cc.uiElevated : cc.uiCard
        border.width: 1
        border.color: hexMouse.containsMouse ? cc.uiAccent : cc.uiBorderDefault
        antialiasing: true

        scale: hexMouse.pressed ? 0.93 : 1.0
        Behavior on scale { NumberAnimation { duration: cc.uiDur(95); easing.type: Easing.OutQuad } }
        Behavior on border.color { ColorAnimation { duration: cc.uiDur(130) } }

        Rectangle {
            anchors.centerIn: parent
            width: 10
            height: 10
            rotation: hexMouse.containsMouse ? 135 : 45
            radius: 1.5
            color: cc.uiAccent
            border.width: 1
            border.color: "#ffffff"
            antialiasing: true
            Behavior on rotation { NumberAnimation { duration: cc.uiDur(220); easing.type: Easing.OutBack } }
        }

        MouseArea {
            id: hexMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: cc.copyText(cc.uiAccent.toString().toUpperCase(), "HEX", "conn")
        }
    }

    Item { Layout.fillWidth: true }

    // HUD-плашка статуса копирования
    Rectangle {
        id: copyHudBadge
        Layout.preferredHeight: 24
        Layout.preferredWidth: cc.copyHudVisible ? (hudRow.implicitWidth + 14) : 0
        radius: cc.uiRad(7)
        color: cc.uiAccent
        border.width: 1
        border.color: "#ffffff"
        opacity: cc.copyHudVisible ? 1.0 : 0.0
        visible: opacity > 0.01
        clip: true
        antialiasing: true

        scale: cc.copyHudVisible ? 1.0 : 0.88
        Behavior on opacity { NumberAnimation { duration: cc.uiDur(140); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: cc.uiDur(170); easing.type: cc.uiEaseEmph; easing.overshoot: 1.15 } }

        Row {
            id: hudRow
            anchors.centerIn: parent
            spacing: 4

            Text {
                text: "◆"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(8)
                color: cc.uiOnAccent
            }

            Text {
                text: "SHATTER // " + (cc.copyHudLabel !== "" ? cc.copyHudLabel : "COPIED")
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(8)
                font.bold: true
                color: cc.uiOnAccent
            }
        }
    }
}