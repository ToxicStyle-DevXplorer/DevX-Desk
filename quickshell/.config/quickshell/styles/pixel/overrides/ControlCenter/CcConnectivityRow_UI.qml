pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../services"
import "../Shared"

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
        readonly property bool wifiOn: SystemState.wifiEnabled

        Layout.preferredHeight: 28
        Layout.preferredWidth: Math.round(Math.min(148, wifiRow.implicitWidth + 18))
        radius: connRow.cc.rad9
        color: wifiOn ? connRow.cc.uiAccent : connRow.cc.uiCard
        border.width: 1
        border.color: connRow.cc.activePopover === "wifi" ? connRow.cc.uiText
                    : (wifiOn ? connRow.cc.uiAccent : connRow.cc.uiBorderDefault)
        antialiasing: true

        scale: wifiMouse.pressed ? 0.92 : (wifiMouse.containsMouse ? 1.03 : 1.0)
        Behavior on scale { enabled: !connRow.cc.perfMode; NumberAnimation { duration: connRow.cc.uiDur(100); easing.type: Easing.OutBack } }
        Behavior on color { enabled: !connRow.cc.perfMode; ColorAnimation { duration: connRow.cc.uiDur(140) } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: parent.radius + 3
            color: "transparent"
            border.width: 1.5
            border.color: connRow.cc.uiAccent
            opacity: wifiPill.wifiOn ? 0.28 : 0.0
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(2, parent.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: wifiPill.wifiOn ? connRow.cc.cWhite25 : connRow.cc.cWhite07
        }

        Row {
            id: wifiRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                width: Math.min(104, implicitWidth)
                elide: Text.ElideRight
                text: wifiPill.wifiOn ? ("󰤨 " + (SystemState.wifiSsid || "ON")) : "󰤭 OFF"
                textFormat: Text.PlainText
                font.family: connRow.cc.uiFontMono
                font.pixelSize: connRow.cc.fs9
                font.bold: true
                color: wifiPill.wifiOn ? connRow.cc.uiOnAccent : connRow.cc.uiTextDim
            }

            Text {
                text: connRow.cc.activePopover === "wifi" ? "▴" : "▾"
                textFormat: Text.PlainText
                font.family: connRow.cc.uiFontMono
                font.pixelSize: connRow.cc.fs9
                font.bold: true
                color: wifiPill.wifiOn ? connRow.cc.uiOnAccent : connRow.cc.uiTextDim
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
                    const ssid = SystemState.wifiSsid || (wifiPill.wifiOn ? "ON" : "OFF");
                    connRow.cc.copyText(ssid, "SSID", "conn");
                    return;
                }
                connRow.cc.pendingWifiSsid = "";
                if (mouse.button === Qt.RightButton || mouse.x > width - 24) {
                    connRow.cc.activePopover = (connRow.cc.activePopover === "wifi") ? "" : "wifi";
                    if (connRow.cc.activePopover === "wifi") SystemState.refreshControlCenter();
                } else {
                    connRow.cc.activePopover = "";
                    SystemState.toggleWifi();
                }
            }
        }
    }

    // Bluetooth пилюля
    Rectangle {
        id: btPill
        readonly property bool btOn: SystemState.btEnabled

        Layout.preferredHeight: 28
        Layout.preferredWidth: Math.round(btRow.implicitWidth + 18)
        radius: connRow.cc.rad9
        color: btOn ? connRow.cc.uiAccent : connRow.cc.uiCard
        border.width: 1
        border.color: connRow.cc.activePopover === "bt" ? connRow.cc.uiText
                    : (btOn ? connRow.cc.uiAccent : connRow.cc.uiBorderDefault)
        antialiasing: true

        scale: btMouse.pressed ? 0.92 : (btMouse.containsMouse ? 1.03 : 1.0)
        Behavior on scale { enabled: !connRow.cc.perfMode; NumberAnimation { duration: connRow.cc.uiDur(100); easing.type: Easing.OutBack } }
        Behavior on color { enabled: !connRow.cc.perfMode; ColorAnimation { duration: connRow.cc.uiDur(140) } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: parent.radius + 3
            color: "transparent"
            border.width: 1.5
            border.color: connRow.cc.uiAccent
            opacity: btPill.btOn ? 0.28 : 0.0
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(2, parent.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: btPill.btOn ? connRow.cc.cWhite25 : connRow.cc.cWhite07
        }

        Row {
            id: btRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                text: btPill.btOn ? "󰂯 BT" : "󰂲 BT"
                textFormat: Text.PlainText
                font.family: connRow.cc.uiFontMono
                font.pixelSize: connRow.cc.fs9
                font.bold: true
                color: btPill.btOn ? connRow.cc.uiOnAccent : connRow.cc.uiTextDim
            }

            Text {
                text: connRow.cc.activePopover === "bt" ? "▴" : "▾"
                textFormat: Text.PlainText
                font.family: connRow.cc.uiFontMono
                font.pixelSize: connRow.cc.fs9
                font.bold: true
                color: btPill.btOn ? connRow.cc.uiOnAccent : connRow.cc.uiTextDim
            }
        }

        MouseArea {
            id: btMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                connRow.cc.pendingWifiSsid = "";
                if (mouse.button === Qt.RightButton || mouse.x > width - 24) {
                    connRow.cc.activePopover = (connRow.cc.activePopover === "bt") ? "" : "bt";
                    if (connRow.cc.activePopover === "bt") SystemState.refreshControlCenter();
                } else {
                    connRow.cc.activePopover = "";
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
        radius: connRow.cc.rad9
        color: hexMouse.containsMouse ? connRow.cc.uiElevated : connRow.cc.uiCard
        border.width: 1
        border.color: hexMouse.containsMouse ? connRow.cc.uiAccent : connRow.cc.uiBorderDefault
        antialiasing: true

        scale: hexMouse.pressed ? 0.93 : 1.0
        Behavior on scale { enabled: !connRow.cc.perfMode; NumberAnimation { duration: connRow.cc.uiDur(95); easing.type: Easing.OutQuad } }
        Behavior on border.color { enabled: !connRow.cc.perfMode; ColorAnimation { duration: connRow.cc.uiDur(130) } }

        Rectangle {
            anchors.centerIn: parent
            width: 10
            height: 10
            rotation: hexMouse.containsMouse ? 135 : 45
            radius: 1.5
            color: connRow.cc.uiAccent
            border.width: 1
            border.color: "#ffffff"
            antialiasing: true
            Behavior on rotation { enabled: !connRow.cc.perfMode; NumberAnimation { duration: connRow.cc.uiDur(220); easing.type: Easing.OutBack } }
        }

        MouseArea {
            id: hexMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: connRow.cc.copyText(connRow.cc.uiAccent.toString().toUpperCase(), "HEX", "conn")
        }
    }

    Item { Layout.fillWidth: true }

    // HUD-плашка статуса копирования
    Rectangle {
        id: copyHudBadge
        Layout.preferredHeight: 24
        Layout.preferredWidth: connRow.cc.copyHudVisible ? Math.round(hudRow.implicitWidth + 14) : 0
        radius: connRow.cc.rad7
        color: connRow.cc.uiAccent
        border.width: 1
        border.color: "#ffffff"
        opacity: connRow.cc.copyHudVisible ? 1.0 : 0.0
        visible: opacity > 0.01
        clip: opacity < 0.99
        antialiasing: true

        scale: connRow.cc.copyHudVisible ? 1.0 : 0.88
        Behavior on opacity { enabled: !connRow.cc.perfMode; NumberAnimation { duration: connRow.cc.uiDur(140); easing.type: Easing.OutCubic } }
        Behavior on scale { enabled: !connRow.cc.perfMode; NumberAnimation { duration: connRow.cc.uiDur(170); easing.type: connRow.cc.uiEaseEmph; easing.overshoot: 1.15 } }

        Row {
            id: hudRow
            anchors.centerIn: parent
            spacing: 4

            Text {
                text: "◆"
                textFormat: Text.PlainText
                font.family: connRow.cc.uiFontMono
                font.pixelSize: connRow.cc.fs8
                color: connRow.cc.uiOnAccent
            }

            Text {
                text: "SHATTER // " + (connRow.cc.copyHudLabel !== "" ? connRow.cc.copyHudLabel : "COPIED")
                textFormat: Text.PlainText
                font.family: connRow.cc.uiFontMono
                font.pixelSize: connRow.cc.fs8
                font.bold: true
                color: connRow.cc.uiOnAccent
            }
        }
    }

    StyleTriggerBtn_UI {
        Layout.alignment: Qt.AlignVCenter
        moduleId: "control-center"
        moduleTitle: "Control Center"
        btnSize: 26
    }
}
