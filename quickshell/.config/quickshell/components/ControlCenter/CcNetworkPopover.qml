import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    required property var cc
    id: popoverCard
    visible: cc.activePopover !== ""
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.leftMargin: cc.activePopover === "bt" ? 118 : 14
    anchors.topMargin: 46
    width: 284
    height: Math.min(285, popHeader.implicitHeight + wifiPassBox.height + popScroll.contentHeight + 34)
    radius: Theme.radiusInner
    color: Theme.bgBase
    border.width: 1
    border.color: Theme.accentPrimary
    z: 50
    clip: true

    MouseArea { anchors.fill: parent }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        RowLayout {
            id: popHeader
            Layout.fillWidth: true
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: cc.activePopover === "wifi" ? "WI-FI NETWORKS" : "BLUETOOTH"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: Theme.accentPrimary
                elide: Text.ElideRight
            }

            Rectangle {
                visible: cc.activePopover === "bt"
                Layout.preferredHeight: 18
                Layout.preferredWidth: scanTxt.implicitWidth + 12
                radius: 5
                color: SystemState.btScanning ? Theme.accentPrimary : Theme.bgElevated
                border.width: 1
                border.color: SystemState.btScanning ? Theme.accentPrimary : Theme.borderDefault

                Text {
                    id: scanTxt
                    anchors.centerIn: parent
                    text: SystemState.btScanning ? "SCANNING" : "SCAN"
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    color: SystemState.btScanning ? Theme.bgBase : Theme.textPrimary
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.scanBluetooth()
                }
            }

            Rectangle {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                radius: 5
                color: "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "↻"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    color: Theme.textSecondary
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.refreshControlCenter()
                }
            }

            Rectangle {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                radius: 5
                color: "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "✕"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textSecondary
                }
                MouseArea {
                    anchors.fill: parent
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
            color: Theme.bgElevated
        }

        // Форма ввода пароля для новой защищённой Wi-Fi сети
        Rectangle {
            id: wifiPassBox
            visible: cc.activePopover === "wifi" && cc.pendingWifiSsid !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? 52 : 0
            radius: 8
            color: Theme.bgCard
            border.width: 1
            border.color: Theme.accentPrimary

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "PASS: " + cc.pendingWifiSsid
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.accentPrimary
                        elide: Text.ElideRight
                    }
                    Text {
                        text: "CANCEL"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textSecondary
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
                        radius: 5
                        color: Theme.bgBase
                        border.width: 1
                        border.color: Theme.borderActive

                        TextInput {
                            id: wifiPassInput
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textPrimary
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
                        Layout.preferredWidth: joinTxt.implicitWidth + 10
                        radius: 5
                        color: Theme.accentPrimary

                        Text {
                            id: joinTxt
                            anchors.centerIn: parent
                            text: "JOIN"
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: Theme.bgBase
                        }

                        MouseArea {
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

        // Прокручиваемый список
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
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textSecondary
                }

                // Wi-Fi
                Repeater {
                    model: cc.activePopover === "wifi" ? SystemState.wifiList : []

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: 7
                        color: modelData.active ? Theme.bgElevated : Theme.bgCard
                        border.width: 1
                        border.color: modelData.active ? Theme.accentPrimary : Theme.borderDefault

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                text: modelData.active ? "󰤨" : (modelData.secured ? "󰤪" : "󰤢")
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: modelData.active ? Theme.accentPrimary : Theme.textSecondary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.ssid
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: modelData.active
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                text: modelData.signal + "%"
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                color: Theme.textSecondary
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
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

                // Bluetooth
                Repeater {
                    model: cc.activePopover === "bt" ? SystemState.btDevices : []

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: 7
                        color: modelData.connected ? Theme.bgElevated : Theme.bgCard
                        border.width: 1
                        border.color: modelData.connected ? Theme.accentPrimary : Theme.borderDefault

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                text: modelData.connected ? "󰂱" : (modelData.paired ? "󰂯" : "󰂰")
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: modelData.connected ? Theme.accentPrimary : Theme.textSecondary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: modelData.connected
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Text {
                                text: modelData.connected ? "CONN" : (modelData.paired ? "SAVED" : "PAIR")
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: modelData.connected
                                color: modelData.connected ? Theme.accentPrimary : Theme.textSecondary
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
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
