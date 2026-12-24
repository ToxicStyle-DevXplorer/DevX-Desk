import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    id: popoverCard
    required property var cc

    readonly property bool isOpen: cc.activePopover !== ""
    readonly property int targetHeight: Math.min(285, popHeader.implicitHeight + wifiPassBox.height + popScroll.contentHeight + 34)

    visible: opacity > 0.01
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.leftMargin: cc.activePopover === "bt" ? 118 : 14
    anchors.topMargin: 46
    width: 284
    height: isOpen ? targetHeight : 0
    opacity: isOpen ? 1.0 : 0.0
    radius: cc.uiRadInner
    color: Qt.alpha(cc.uiBg, Math.min(1.0, cc.uiPanelAlpha + 0.02))
    border.width: 1
    border.color: cc.uiAccent
    z: 50
    clip: true
    antialiasing: true

    Behavior on height { NumberAnimation { duration: cc.uiDur(190); easing.type: cc.uiEaseStd } }
    Behavior on opacity { NumberAnimation { duration: cc.uiDur(150); easing.type: cc.uiEaseStd } }

    Process {
        id: pastePassProc
        command: ["wl-paste", "-n"]
        stdout: StdioCollector {
            onStreamFinished: {
                const pasted = this.text.replace(/\r?\n/g, "");
                if (pasted !== "") {
                    wifiPassInput.text = pasted;
                    wifiPassInput.forceActiveFocus();
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1.5
        radius: Math.max(0, cc.uiRadInner - 1.5)
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(cc.uiAccent, 0.35)
        z: 1
    }

    Item {
        anchors.fill: parent
        visible: !cc.perfMode
        z: 2
        Rectangle { x: 3; y: 7; width: 11; height: 1; rotation: -45; color: cc.uiAccent; opacity: 0.75 }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3; anchors.bottomMargin: 7; width: 11; height: 1; rotation: -45; color: cc.uiAccent; opacity: 0.75 }
    }

    MouseArea { anchors.fill: parent }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6
        z: 3

        RowLayout {
            id: popHeader
            Layout.fillWidth: true
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: cc.activePopover === "wifi" ? "WI-FI NETWORKS" : "BLUETOOTH"
                font.family: cc.uiFontMono
                font.pixelSize: cc.uiFs(9)
                font.bold: true
                color: cc.uiAccent
                elide: Text.ElideRight
            }

            Rectangle {
                visible: cc.activePopover === "wifi"
                Layout.preferredHeight: 18
                Layout.preferredWidth: fullNetTxt.implicitWidth + 12
                radius: cc.uiRad(5)
                color: fullNetMouse.containsMouse ? cc.uiAccent : cc.uiElevated
                border.width: 1
                border.color: fullNetMouse.containsMouse ? cc.uiAccent : cc.uiBorderDefault
                scale: fullNetMouse.pressed ? 0.93 : 1.0
                Behavior on scale { NumberAnimation { duration: 90 } }

                Text {
                    id: fullNetTxt
                    anchors.centerIn: parent
                    text: "FULL ↗"
                    font.family: cc.uiFontMono
                    font.pixelSize: cc.uiFs(8)
                    font.bold: true
                    color: fullNetMouse.containsMouse ? cc.uiOnAccent : cc.uiText
                }

                MouseArea {
                    id: fullNetMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        cc.activePopover = "";
                        SystemState.controlCenterOpen = false;
                        Quickshell.execDetached(["quickshell", "ipc", "call", "network", "open"]);
                    }
                }
            }

            Rectangle {
                visible: cc.activePopover === "bt"
                Layout.preferredHeight: 18
                Layout.preferredWidth: scanTxt.implicitWidth + 12
                radius: cc.uiRad(5)
                color: SystemState.btScanning ? cc.uiAccent : cc.uiElevated
                border.width: 1
                border.color: SystemState.btScanning ? cc.uiAccent : cc.uiBorderDefault
                scale: scanMouse.pressed ? 0.93 : 1.0
                Behavior on scale { NumberAnimation { duration: 90 } }

                Text {
                    id: scanTxt
                    anchors.centerIn: parent
                    text: SystemState.btScanning ? "SCANNING" : "SCAN"
                    font.family: cc.uiFontMono
                    font.pixelSize: cc.uiFs(8)
                    font.bold: true
                    color: SystemState.btScanning ? cc.uiOnAccent : cc.uiText
                }

                MouseArea {
                    id: scanMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.scanBluetooth()
                }
            }

            Rectangle {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                radius: cc.uiRad(5)
                color: popRefMouse.containsMouse ? cc.uiElevated : "transparent"
                scale: popRefMouse.pressed ? 0.93 : 1.0
                Behavior on scale { NumberAnimation { duration: 90 } }

                Text {
                    anchors.centerIn: parent
                    text: "↻"
                    font.family: cc.uiFontMono
                    font.pixelSize: cc.uiFs(11)
                    color: popRefMouse.containsMouse ? cc.uiAccent : cc.uiTextDim
                }
                MouseArea {
                    id: popRefMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.refreshControlCenter()
                }
            }

            Rectangle {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                radius: cc.uiRad(5)
                color: popClsMouse.containsMouse ? cc.uiElevated : "transparent"
                scale: popClsMouse.pressed ? 0.93 : 1.0
                Behavior on scale { NumberAnimation { duration: 90 } }

                Text {
                    anchors.centerIn: parent
                    text: "✕"
                    font.family: cc.uiFontMono
                    font.pixelSize: cc.uiFs(10)
                    color: popClsMouse.containsMouse ? cc.uiAccent : cc.uiTextDim
                }
                MouseArea {
                    id: popClsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        cc.activePopover = "";
                        cc.pendingWifiSsid = "";
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: cc.uiAccent }
                GradientStop { position: 0.6; color: cc.uiElevated }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Rectangle {
            id: wifiPassBox
            visible: cc.activePopover === "wifi" && cc.pendingWifiSsid !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? 54 : 0
            radius: cc.uiRad(8)
            color: cc.uiCard
            border.width: 1
            border.color: cc.uiAccent

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "PASS: " + cc.pendingWifiSsid
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(8)
                        font.bold: true
                        color: cc.uiAccent
                        elide: Text.ElideRight
                    }
                    Text {
                        text: "CANCEL"
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(8)
                        color: cc.uiTextDim
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                cc.pendingWifiSsid = "";
                                wifiPassInput.text = "";
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 22
                        radius: cc.uiRad(5)
                        color: cc.uiBg
                        border.width: 1
                        border.color: cc.uiBorderActive

                        TextInput {
                            id: wifiPassInput
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: cc.uiFontMono
                            font.pixelSize: cc.uiFs(9)
                            color: cc.uiText
                            echoMode: TextInput.Password
                            clip: true
                            onAccepted: {
                                if (text.length > 0) {
                                    SystemState.connectWifi(cc.pendingWifiSsid, text);
                                    text = "";
                                    cc.pendingWifiSsid = "";
                                    cc.activePopover = "";
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 22
                        Layout.preferredWidth: pasteTxt.implicitWidth + 10
                        radius: cc.uiRad(5)
                        color: pasteMouse.containsMouse ? cc.uiBg : cc.uiElevated
                        border.width: 1
                        border.color: pasteMouse.containsMouse ? cc.uiAccent : cc.uiBorderDefault
                        scale: pasteMouse.pressed ? 0.93 : 1.0
                        Behavior on scale { NumberAnimation { duration: 90 } }

                        Text {
                            id: pasteTxt
                            anchors.centerIn: parent
                            text: "PASTE"
                            font.family: cc.uiFontMono
                            font.pixelSize: cc.uiFs(8)
                            font.bold: true
                            color: pasteMouse.containsMouse ? cc.uiAccent : cc.uiText
                        }

                        MouseArea {
                            id: pasteMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                pastePassProc.running = false;
                                pastePassProc.running = true;
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 22
                        Layout.preferredWidth: joinTxt.implicitWidth + 10
                        radius: cc.uiRad(5)
                        color: cc.uiAccent
                        scale: joinMouse.pressed ? 0.93 : 1.0
                        Behavior on scale { NumberAnimation { duration: 90 } }

                        Text {
                            id: joinTxt
                            anchors.centerIn: parent
                            text: "JOIN"
                            font.family: cc.uiFontMono
                            font.pixelSize: cc.uiFs(8)
                            font.bold: true
                            color: cc.uiOnAccent
                        }

                        MouseArea {
                            id: joinMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wifiPassInput.text.length > 0) {
                                    SystemState.connectWifi(cc.pendingWifiSsid, wifiPassInput.text);
                                    wifiPassInput.text = "";
                                    cc.pendingWifiSsid = "";
                                    cc.activePopover = "";
                                }
                            }
                        }
                    }
                }
            }
        }

        Flickable {
            id: popScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: popListCol.implicitHeight
            clip: true

            ColumnLayout {
                id: popListCol
                width: popScroll.width
                spacing: 5

                Text {
                    visible: (cc.activePopover === "wifi" && SystemState.wifiList.length === 0)
                          || (cc.activePopover === "bt" && SystemState.btDevices.length === 0)
                    Layout.fillWidth: true
                    text: cc.activePopover === "wifi"
                          ? (SystemState.wifiEnabled ? "SCANNING NETWORKS..." : "WI-FI IS DISABLED")
                          : (SystemState.btEnabled ? "NO DEVICES — TAP SCAN" : "BLUETOOTH IS DISABLED")
                    font.family: cc.uiFontMono
                    font.pixelSize: cc.uiFs(9)
                    color: cc.uiTextDim
                }

                Repeater {
                    model: cc.activePopover === "wifi" ? SystemState.wifiList : []

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: cc.uiRad(7)
                        color: (modelData.active || wifiRowMouse.containsMouse) ? cc.uiElevated : cc.uiCard
                        border.width: 1
                        border.color: (modelData.active || wifiRowMouse.containsMouse) ? cc.uiAccent : cc.uiBorderDefault
                        clip: true

                        scale: wifiRowMouse.pressed ? 0.96 : 1.0
                        Behavior on scale { NumberAnimation { duration: 90 } }

                        Rectangle {
                            visible: modelData.active
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.topMargin: 3
                            anchors.bottomMargin: 3
                            width: 2.5
                            radius: 1
                            color: cc.uiAccent
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                text: modelData.active ? "󰤨" : (modelData.secured ? "󰤪" : "󰤢")
                                font.family: cc.uiFontMono
                                font.pixelSize: cc.uiFs(11)
                                color: modelData.active ? cc.uiAccent : cc.uiTextDim
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.ssid
                                font.family: cc.uiFontMono
                                font.pixelSize: cc.uiFs(9)
                                font.bold: modelData.active
                                color: cc.uiText
                                elide: Text.ElideRight
                            }

                            Text {
                                text: modelData.signal + "%"
                                font.family: cc.uiFontMono
                                font.pixelSize: cc.uiFs(8)
                                color: cc.uiTextDim
                            }
                        }

                        MouseArea {
                            id: wifiRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.active || !modelData.secured || SystemState.isWifiSaved(modelData.ssid)) {
                                    SystemState.connectWifi(modelData.ssid, "");
                                    cc.pendingWifiSsid = "";
                                    cc.activePopover = "";
                                } else {
                                    cc.pendingWifiSsid = modelData.ssid;
                                    wifiPassInput.text = "";
                                    wifiPassInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                Repeater {
                    model: cc.activePopover === "bt" ? SystemState.btDevices : []

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: cc.uiRad(7)
                        color: (modelData.connected || btRowMouse.containsMouse) ? cc.uiElevated : cc.uiCard
                        border.width: 1
                        border.color: (modelData.connected || btRowMouse.containsMouse) ? cc.uiAccent : cc.uiBorderDefault
                        clip: true

                        scale: btRowMouse.pressed ? 0.96 : 1.0
                        Behavior on scale { NumberAnimation { duration: 90 } }

                        Rectangle {
                            visible: modelData.connected
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.topMargin: 3
                            anchors.bottomMargin: 3
                            width: 2.5
                            radius: 1
                            color: cc.uiAccent
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                text: modelData.connected ? "󰂱" : (modelData.paired ? "󰂯" : "󰂰")
                                font.family: cc.uiFontMono
                                font.pixelSize: cc.uiFs(11)
                                color: modelData.connected ? cc.uiAccent : cc.uiTextDim
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                font.family: cc.uiFontMono
                                font.pixelSize: cc.uiFs(9)
                                font.bold: modelData.connected
                                color: cc.uiText
                                elide: Text.ElideRight
                            }

                            Text {
                                text: modelData.connected ? "CONN" : (modelData.paired ? "SAVED" : "PAIR")
                                font.family: cc.uiFontMono
                                font.pixelSize: cc.uiFs(8)
                                font.bold: modelData.connected
                                color: modelData.connected ? cc.uiAccent : cc.uiTextDim
                            }
                        }

                        MouseArea {
                            id: btRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SystemState.handleBtDevice(modelData.mac, modelData.paired, modelData.connected);
                                cc.activePopover = "";
                            }
                        }
                    }
                }
            }
        }
    }
}