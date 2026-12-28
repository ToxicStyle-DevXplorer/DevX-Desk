pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../services"

Rectangle {
    id: popoverCard
    required property var cc

    readonly property bool isOpen: cc.activePopover !== ""
    readonly property var emptyList: []
    readonly property int targetHeight: Math.round(Math.min(285, popHeader.implicitHeight + wifiPassBox.height + popScroll.contentHeight + 34))

    visible: opacity > 0.01
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.leftMargin: cc.activePopover === "bt" ? 118 : 14
    anchors.topMargin: 46
    width: 284
    height: isOpen ? targetHeight : 0
    opacity: isOpen ? 1.0 : 0.0
    radius: cc.uiRadInner
    color: cc.cPopoverBg
    border.width: 1
    border.color: cc.uiAccent
    z: 50
    clip: true
    antialiasing: true

    Behavior on height { enabled: !popoverCard.cc.perfMode; NumberAnimation { duration: popoverCard.cc.uiDur(190); easing.type: popoverCard.cc.uiEaseStd } }
    Behavior on opacity { enabled: !popoverCard.cc.perfMode; NumberAnimation { duration: popoverCard.cc.uiDur(150); easing.type: popoverCard.cc.uiEaseStd } }

    onIsOpenChanged: {
        if (!isOpen) {
            pastePassProc.running = false;
            wifiPassInput.focus = false;
            wifiPassInput.text = "";
        }
    }

    Component.onDestruction: {
        pastePassProc.running = false;
    }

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
        radius: Math.max(0, popoverCard.cc.uiRadInner - 1.5)
        color: "transparent"
        border.width: 1
        border.color: popoverCard.cc.cAccent35
        z: 1
    }

    Item {
        anchors.fill: parent
        visible: !popoverCard.cc.perfMode
        z: 2
        Rectangle { x: 3; y: 7; width: 11; height: 1; rotation: -45; color: popoverCard.cc.uiAccent; opacity: 0.75 }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3; anchors.bottomMargin: 7; width: 11; height: 1; rotation: -45; color: popoverCard.cc.uiAccent; opacity: 0.75 }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: false
    }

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
                text: popoverCard.cc.activePopover === "wifi" ? "WI-FI NETWORKS" : "BLUETOOTH"
                textFormat: Text.PlainText
                font.family: popoverCard.cc.uiFontMono
                font.pixelSize: popoverCard.cc.fs9
                font.bold: true
                color: popoverCard.cc.uiAccent
                elide: Text.ElideRight
            }

            Rectangle {
                visible: popoverCard.cc.activePopover === "wifi" || popoverCard.cc.activePopover === "bt"
                Layout.preferredHeight: 18
                Layout.preferredWidth: Math.round(fullNetTxt.implicitWidth + 12)
                radius: popoverCard.cc.rad5
                color: fullNetMouse.containsMouse ? popoverCard.cc.uiAccent : popoverCard.cc.uiElevated
                border.width: 1
                border.color: fullNetMouse.containsMouse ? popoverCard.cc.uiAccent : popoverCard.cc.uiBorderDefault
                scale: fullNetMouse.pressed ? 0.93 : 1.0
                Behavior on scale { enabled: !popoverCard.cc.perfMode; NumberAnimation { duration: 90 } }

                Text {
                    id: fullNetTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "FULL ↗"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: popoverCard.cc.uiFontMono
                    font.pixelSize: popoverCard.cc.fs8
                    font.bold: true
                    color: fullNetMouse.containsMouse ? popoverCard.cc.uiOnAccent : popoverCard.cc.uiText
                }

                MouseArea {
                    id: fullNetMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const targetIpc = popoverCard.cc.activePopover === "bt" ? "blueteeth" : "network";
                        popoverCard.cc.activePopover = "";
                        SystemState.controlCenterOpen = false;
                        Quickshell.execDetached(["quickshell", "ipc", "call", targetIpc, "open"]);
                    }
                }
            }

            Rectangle {
                visible: popoverCard.cc.activePopover === "bt"
                Layout.preferredHeight: 18
                Layout.preferredWidth: Math.round(scanTxt.implicitWidth + 12)
                radius: popoverCard.cc.rad5
                color: SystemState.btScanning ? popoverCard.cc.uiAccent : popoverCard.cc.uiElevated
                border.width: 1
                border.color: SystemState.btScanning ? popoverCard.cc.uiAccent : popoverCard.cc.uiBorderDefault
                scale: scanMouse.pressed ? 0.93 : 1.0
                Behavior on scale { enabled: !popoverCard.cc.perfMode; NumberAnimation { duration: 90 } }

                Text {
                    id: scanTxt
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: SystemState.btScanning ? "SCANNING" : "SCAN"
                    textFormat: Text.PlainText
                    font.family: popoverCard.cc.uiFontMono
                    font.pixelSize: popoverCard.cc.fs8
                    font.bold: true
                    color: SystemState.btScanning ? popoverCard.cc.uiOnAccent : popoverCard.cc.uiText
                }

                MouseArea {
                    id: scanMouse
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.scanBluetooth()
                }
            }

            Rectangle {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                radius: popoverCard.cc.rad5
                color: popRefMouse.containsMouse ? popoverCard.cc.uiElevated : "transparent"
                scale: popRefMouse.pressed ? 0.93 : 1.0
                Behavior on scale { enabled: !popoverCard.cc.perfMode; NumberAnimation { duration: 90 } }

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "↻"
                    textFormat: Text.PlainText
                    font.family: popoverCard.cc.uiFontMono
                    font.pixelSize: popoverCard.cc.fs11
                    color: popRefMouse.containsMouse ? popoverCard.cc.uiAccent : popoverCard.cc.uiTextDim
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
                radius: popoverCard.cc.rad5
                color: popClsMouse.containsMouse ? popoverCard.cc.uiElevated : "transparent"
                scale: popClsMouse.pressed ? 0.93 : 1.0
                Behavior on scale { enabled: !popoverCard.cc.perfMode; NumberAnimation { duration: 90 } }

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "✕"
                    textFormat: Text.PlainText
                    font.family: popoverCard.cc.uiFontMono
                    font.pixelSize: popoverCard.cc.fs10
                    color: popClsMouse.containsMouse ? popoverCard.cc.uiAccent : popoverCard.cc.uiTextDim
                }
                MouseArea {
                    id: popClsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        popoverCard.cc.activePopover = "";
                        popoverCard.cc.pendingWifiSsid = "";
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: popoverCard.cc.uiAccent }
                GradientStop { position: 0.6; color: popoverCard.cc.uiElevated }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Rectangle {
            id: wifiPassBox
            visible: popoverCard.cc.activePopover === "wifi" && popoverCard.cc.pendingWifiSsid !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? 54 : 0
            radius: popoverCard.cc.rad8
            color: popoverCard.cc.uiCard
            border.width: 1
            border.color: popoverCard.cc.uiAccent

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "PASS: " + popoverCard.cc.pendingWifiSsid
                        textFormat: Text.PlainText
                        font.family: popoverCard.cc.uiFontMono
                        font.pixelSize: popoverCard.cc.fs8
                        font.bold: true
                        color: popoverCard.cc.uiAccent
                        elide: Text.ElideRight
                    }
                    Text {
                        text: "CANCEL"
                        textFormat: Text.PlainText
                        font.family: popoverCard.cc.uiFontMono
                        font.pixelSize: popoverCard.cc.fs8
                        color: popoverCard.cc.uiTextDim
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                popoverCard.cc.pendingWifiSsid = "";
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
                        radius: popoverCard.cc.rad5
                        color: popoverCard.cc.uiBg
                        border.width: 1
                        border.color: popoverCard.cc.uiBorderActive

                        TextInput {
                            id: wifiPassInput
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: popoverCard.cc.uiFontMono
                            font.pixelSize: popoverCard.cc.fs9
                            color: popoverCard.cc.uiText
                            echoMode: TextInput.Password
                            clip: true
                            onAccepted: {
                                if (text.length > 0) {
                                    SystemState.connectWifi(popoverCard.cc.pendingWifiSsid, text);
                                    text = "";
                                    popoverCard.cc.pendingWifiSsid = "";
                                    popoverCard.cc.activePopover = "";
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 22
                        Layout.preferredWidth: Math.round(pasteTxt.implicitWidth + 10)
                        radius: popoverCard.cc.rad5
                        color: pasteMouse.containsMouse ? popoverCard.cc.uiBg : popoverCard.cc.uiElevated
                        border.width: 1
                        border.color: pasteMouse.containsMouse ? popoverCard.cc.uiAccent : popoverCard.cc.uiBorderDefault
                        scale: pasteMouse.pressed ? 0.93 : 1.0
                        Behavior on scale { enabled: !popoverCard.cc.perfMode; NumberAnimation { duration: 90 } }

                        Text {
                            id: pasteTxt
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "PASTE"
                            textFormat: Text.PlainText
                            font.family: popoverCard.cc.uiFontMono
                            font.pixelSize: popoverCard.cc.fs8
                            font.bold: true
                            color: pasteMouse.containsMouse ? popoverCard.cc.uiAccent : popoverCard.cc.uiText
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
                        Layout.preferredWidth: Math.round(joinTxt.implicitWidth + 10)
                        radius: popoverCard.cc.rad5
                        color: popoverCard.cc.uiAccent
                        scale: joinMouse.pressed ? 0.93 : 1.0
                        Behavior on scale { enabled: !popoverCard.cc.perfMode; NumberAnimation { duration: 90 } }

                        Text {
                            id: joinTxt
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "JOIN"
                            textFormat: Text.PlainText
                            font.family: popoverCard.cc.uiFontMono
                            font.pixelSize: popoverCard.cc.fs8
                            font.bold: true
                            color: popoverCard.cc.uiOnAccent
                        }

                        MouseArea {
                            id: joinMouse
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wifiPassInput.text.length > 0) {
                                    SystemState.connectWifi(popoverCard.cc.pendingWifiSsid, wifiPassInput.text);
                                    wifiPassInput.text = "";
                                    popoverCard.cc.pendingWifiSsid = "";
                                    popoverCard.cc.activePopover = "";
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
            pixelAligned: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            ColumnLayout {
                id: popListCol
                width: popScroll.width
                spacing: 5

                Text {
                    visible: (popoverCard.cc.activePopover === "wifi" && SystemState.wifiList.length === 0)
                          || (popoverCard.cc.activePopover === "bt" && SystemState.btDevices.length === 0)
                    Layout.fillWidth: true
                    text: popoverCard.cc.activePopover === "wifi"
                          ? (SystemState.wifiEnabled ? "SCANNING NETWORKS..." : "WI-FI IS DISABLED")
                          : (SystemState.btEnabled ? "NO DEVICES — TAP SCAN" : "BLUETOOTH IS DISABLED")
                    textFormat: Text.PlainText
                    font.family: popoverCard.cc.uiFontMono
                    font.pixelSize: popoverCard.cc.fs9
                    color: popoverCard.cc.uiTextDim
                }

                Repeater {
                    model: popoverCard.cc.activePopover === "wifi" ? SystemState.wifiList : popoverCard.emptyList

                    delegate: Rectangle {
                        id: wifiRow
                        required property var modelData
                        readonly property bool isAct: Boolean(modelData.active)
                        readonly property bool isHot: isAct || wifiRowMouse.containsMouse

                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: popoverCard.cc.rad7
                        color: isHot ? popoverCard.cc.uiElevated : popoverCard.cc.uiCard
                        border.width: 1
                        border.color: isHot ? popoverCard.cc.uiAccent : popoverCard.cc.uiBorderDefault

                        scale: wifiRowMouse.pressed ? 0.96 : 1.0
                        Behavior on scale { enabled: !popoverCard.cc.perfMode; NumberAnimation { duration: 90 } }

                        Rectangle {
                            visible: wifiRow.isAct
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.topMargin: 3
                            anchors.bottomMargin: 3
                            width: 2.5
                            radius: 1
                            color: popoverCard.cc.uiAccent
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                text: wifiRow.isAct ? "󰤨" : (wifiRow.modelData.secured ? "󰤪" : "󰤢")
                                textFormat: Text.PlainText
                                font.family: popoverCard.cc.uiFontMono
                                font.pixelSize: popoverCard.cc.fs11
                                color: wifiRow.isAct ? popoverCard.cc.uiAccent : popoverCard.cc.uiTextDim
                            }

                            Text {
                                Layout.fillWidth: true
                                text: wifiRow.modelData.ssid
                                textFormat: Text.PlainText
                                font.family: popoverCard.cc.uiFontMono
                                font.pixelSize: popoverCard.cc.fs9
                                font.bold: wifiRow.isAct
                                color: popoverCard.cc.uiText
                                elide: Text.ElideRight
                            }

                            Text {
                                text: wifiRow.modelData.signal + "%"
                                textFormat: Text.PlainText
                                font.family: popoverCard.cc.uiFontMono
                                font.pixelSize: popoverCard.cc.fs8
                                color: popoverCard.cc.uiTextDim
                            }
                        }

                        MouseArea {
                            id: wifiRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wifiRow.isAct || !wifiRow.modelData.secured || SystemState.isWifiSaved(wifiRow.modelData.ssid)) {
                                    SystemState.connectWifi(wifiRow.modelData.ssid, "");
                                    popoverCard.cc.pendingWifiSsid = "";
                                    popoverCard.cc.activePopover = "";
                                } else {
                                    popoverCard.cc.pendingWifiSsid = wifiRow.modelData.ssid;
                                    wifiPassInput.text = "";
                                    wifiPassInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                Repeater {
                    model: popoverCard.cc.activePopover === "bt" ? SystemState.btDevices : popoverCard.emptyList

                    delegate: Rectangle {
                        id: btRow
                        required property var modelData
                        readonly property bool isConn: Boolean(modelData.connected)
                        readonly property bool isHot: isConn || btRowMouse.containsMouse

                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: popoverCard.cc.rad7
                        color: isHot ? popoverCard.cc.uiElevated : popoverCard.cc.uiCard
                        border.width: 1
                        border.color: isHot ? popoverCard.cc.uiAccent : popoverCard.cc.uiBorderDefault

                        scale: btRowMouse.pressed ? 0.96 : 1.0
                        Behavior on scale { enabled: !popoverCard.cc.perfMode; NumberAnimation { duration: 90 } }

                        Rectangle {
                            visible: btRow.isConn
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.topMargin: 3
                            anchors.bottomMargin: 3
                            width: 2.5
                            radius: 1
                            color: popoverCard.cc.uiAccent
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                text: btRow.isConn ? "󰂱" : (btRow.modelData.paired ? "󰂯" : "󰂰")
                                textFormat: Text.PlainText
                                font.family: popoverCard.cc.uiFontMono
                                font.pixelSize: popoverCard.cc.fs11
                                color: btRow.isConn ? popoverCard.cc.uiAccent : popoverCard.cc.uiTextDim
                            }

                            Text {
                                Layout.fillWidth: true
                                text: btRow.modelData.name
                                textFormat: Text.PlainText
                                font.family: popoverCard.cc.uiFontMono
                                font.pixelSize: popoverCard.cc.fs9
                                font.bold: btRow.isConn
                                color: popoverCard.cc.uiText
                                elide: Text.ElideRight
                            }

                            Text {
                                text: btRow.isConn ? "CONN" : (btRow.modelData.paired ? "SAVED" : "PAIR")
                                textFormat: Text.PlainText
                                font.family: popoverCard.cc.uiFontMono
                                font.pixelSize: popoverCard.cc.fs8
                                font.bold: btRow.isConn
                                color: btRow.isConn ? popoverCard.cc.uiAccent : popoverCard.cc.uiTextDim
                            }
                        }

                        MouseArea {
                            id: btRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SystemState.handleBtDevice(btRow.modelData.mac, btRow.modelData.paired, btRow.isConn);
                                popoverCard.cc.activePopover = "";
                            }
                        }
                    }
                }
            }
        }
    }
}
