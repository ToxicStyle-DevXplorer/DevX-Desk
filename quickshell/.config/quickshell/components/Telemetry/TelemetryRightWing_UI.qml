import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

ColumnLayout {
    required property var dash
    Layout.preferredWidth: 284
    Layout.minimumWidth: 268
    Layout.fillHeight: true
    spacing: 7

    // 1. Карточка WI-FI & NETWORK (88px)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 88
        radius: dash.r(16)
        color: dash.glass(dash.cBgCard, 0.85)
        border.width: 1
        border.color: dash.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Rectangle {
                    width: 6; height: 6; radius: dash.r(3)
                    color: dash.wifiSignalPct >= 0 ? "#22C55E" : "#F43F5E"
                }

                Text {
                    Layout.fillWidth: true
                    text: dash.wifiSsid
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(10)
                    font.bold: true
                    color: dash.cText
                    elide: Text.ElideRight
                }

                Rectangle {
                    visible: dash.wifiBand.length > 0
                    Layout.preferredWidth: bndTxt.implicitWidth + 8
                    Layout.preferredHeight: 15
                    radius: dash.r(4)
                    color: dash.glass(dash.cBgElevated, 0.9)
                    border.width: 1
                    border.color: dash.cBorder

                    Text {
                        id: bndTxt
                        anchors.centerIn: parent
                        text: dash.wifiBand
                        font.family: Theme.fontMono
                        font.pixelSize: dash.fs(7)
                        font.bold: true
                        color: dash.cAccent
                    }
                }

                Text {
                    text: dash.wifiSignalPct >= 0
                          ? (dash.wifiSignalPct + "% · " + dash.wifiDbm)
                          : "NO LINK"
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(8)
                    font.bold: true
                    color: dash.wifiSignalPct >= 50 ? "#22C55E" : (dash.wifiSignalPct >= 0 ? "#F59E0B" : "#F43F5E")
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 4
                radius: dash.r(2)
                color: dash.glass(dash.cBgElevated, 0.9)

                Rectangle {
                    width: Math.max(4, parent.width * Math.min(1.0, Math.max(0.0, (dash.wifiSignalPct >= 0 ? dash.wifiSignalPct : 0) / 100.0)))
                    height: parent.height
                    radius: dash.r(2)
                    color: dash.wifiSignalPct >= 50 ? "#22C55E" : "#F59E0B"
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "↓" + dash.netRxRate + " ↑" + dash.netTxRate
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(8)
                    font.bold: true
                    color: "#38BDF8"
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: dash.wifiBitrate
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(8)
                    color: dash.cSubtext
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "IP " + dash.localIpAddr
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(8)
                    color: dash.cSubtext
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Σ ↓" + dash.netRxTotal + " ↑" + dash.netTxTotal
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(8)
                    color: dash.cText
                }
            }
        }
    }

    // 2. Карточка BATTERY, HEALTH, CYCLES & BYPASS CHARGE LIMIT (122px)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 122
        radius: dash.r(16)
        color: dash.glass(dash.cBgCard, 0.85)
        border.width: 1
        border.color: (dash.batChargeLimit > 0 && dash.batChargeLimit < 100) ? "#22C55E" : dash.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                spacing: 6

                Text {
                    text: "BAT " + (dash.batCapacityPct >= 0 ? (dash.batCapacityPct + "%") : "--")
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(10)
                    font.bold: true
                    color: dash.cText
                }

                Rectangle {
                    Layout.preferredWidth: bStTxt.implicitWidth + 8
                    Layout.preferredHeight: 15
                    radius: dash.r(4)
                    color: dash.batStatus === "CHARGING" ? Qt.rgba(0.13, 0.77, 0.37, 0.18) : dash.glass(dash.cBgElevated, 0.9)
                    border.width: 1
                    border.color: dash.batStatus === "CHARGING" ? "#22C55E" : dash.cBorder

                    Text {
                        id: bStTxt
                        anchors.centerIn: parent
                        text: dash.batStatus
                        font.family: Theme.fontMono
                        font.pixelSize: dash.fs(7)
                        font.bold: true
                        color: dash.batStatus === "CHARGING" ? "#22C55E" : dash.cSubtext
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: dash.powerWattsText
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(12)
                    font.bold: true
                    color: dash.powerWattsText.indexOf("+") === 0 ? "#22C55E" : "#38BDF8"
                }
            }

            // Шкала заряда с маркером лимита
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 4
                radius: dash.r(2)
                color: dash.glass(dash.cBgElevated, 0.9)

                Rectangle {
                    width: Math.max(4, parent.width * Math.min(1.0, Math.max(0.0, (dash.batCapacityPct >= 0 ? dash.batCapacityPct : 0) / 100.0)))
                    height: parent.height
                    radius: dash.r(2)
                    color: dash.batStatus === "CHARGING" ? "#22C55E" : (dash.batCapacityPct <= 20 ? "#F43F5E" : "#38BDF8")
                }

                Rectangle {
                    visible: dash.batChargeLimit > 0 && dash.batChargeLimit < 100
                    x: Math.max(0, Math.min(parent.width - 2, parent.width * (dash.batChargeLimit / 100.0)))
                    width: 2
                    height: parent.height + 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#FACC15"
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Text {
                    text: "ETA " + dash.batTimeLeft
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(8)
                    font.bold: true
                    color: dash.cText
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: dash.batEnergyWh + " · " + dash.batVoltage
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(8)
                    color: dash.cSubtext
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Text {
                    text: dash.batHealthPct >= 0 ? ("HEALTH " + dash.batHealthPct + "%") : "AC DIRECT"
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(8)
                    font.bold: true
                    color: dash.cAccent
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: dash.batCycles >= 0 ? ("CYCLES " + dash.batCycles) : ""
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(8)
                    font.bold: true
                    color: dash.cText
                }
            }

            // Переключатель безопасного порога заряда (AC Bypass / Long Life)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 22
                Layout.maximumHeight: 22
                spacing: 4

                Text {
                    text: dash.batChargeLimit >= 0 ? "LIMIT" : "NO EC"
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(7)
                    font.bold: true
                    color: dash.batChargeLimit >= 0 ? dash.cSubtext : "#F59E0B"
                }

                Repeater {
                    model: [80, 100]
                    delegate: Rectangle {
                        required property int modelData
                        readonly property bool isLim: dash.batChargeLimit === modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: dash.r(6)
                        color: isLim ? (modelData < 100 ? "#22C55E" : dash.cAccent) : dash.glass(dash.cBgElevated, 0.9)
                        border.width: 1
                        border.color: isLim ? (modelData < 100 ? "#22C55E" : dash.cAccent) : dash.cBorder

                        Text {
                            anchors.centerIn: parent
                            text: modelData + "%"
                            font.family: Theme.fontMono
                            font.pixelSize: dash.fs(8)
                            font.bold: true
                            color: isLim ? dash.onAccent : dash.cText
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dash.setChargeLimit(modelData)
                        }
                    }
                }
            }
        }
    }

    // 3. Карточка TOP MEMORY (88px)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 88
        radius: dash.r(16)
        color: dash.glass(dash.cBgCard, 0.85)
        border.width: 1
        border.color: dash.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 9
            spacing: 3

            Text {
                text: "TOP MEMORY"
                font.family: Theme.fontMono
                font.pixelSize: dash.fs(8)
                font.bold: true
                font.letterSpacing: 0.7
                color: dash.cSubtext
            }

            Repeater {
                model: dash.topRamProcs
                delegate: RowLayout {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.preferredWidth: 108
                        text: modelData.name
                        font.family: Theme.fontMono
                        font.pixelSize: dash.fs(9)
                        font.bold: index === 0
                        color: index === 0 ? dash.cText : dash.cSubtext
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 4
                        radius: dash.r(2)
                        color: dash.glass(dash.cBgElevated, 0.9)

                        Rectangle {
                            width: Math.max(4, parent.width * Math.min(1.0, modelData.pctNum / 35.0))
                            height: parent.height
                            radius: dash.r(2)
                            color: index === 0 ? dash.ramAccent : dash.cAccent
                        }
                    }

                    Text {
                        Layout.preferredWidth: 42
                        horizontalAlignment: Text.AlignRight
                        text: modelData.rss
                        font.family: Theme.fontMono
                        font.pixelSize: dash.fs(9)
                        font.bold: true
                        color: index === 0 ? dash.ramAccent : dash.cText
                    }
                }
            }
        }
    }

    // 4. Тактильная матрица кейкапов 3x2
    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: 3
        rowSpacing: 6
        columnSpacing: 6

        Repeater {
            model: [
                { "id": "screenshot",  "key": "1", "icon": "󰄀", "label": "Shot" },
                { "id": "record",      "key": "2", "icon": "󰑊", "label": SystemState.isRecording ? "Stop" : "Rec" },
                { "id": "wallpapers",  "key": "3", "icon": "󰸉", "label": "Walls" },
                { "id": "colorpicker", "key": "4", "icon": "󰈋", "label": "Pick" },
                { "id": "clearclip",   "key": "5", "icon": "󰃢", "label": "Wipe" },
                { "id": "reload",      "key": "6", "icon": "󰑐", "label": "Reload" }
            ]

            delegate: Rectangle {
                required property var modelData
                readonly property bool isRec: modelData.id === "record" && SystemState.isRecording

                Layout.fillWidth: true
                Layout.preferredWidth: 84
                Layout.fillHeight: true
                radius: dash.r(12)
                color: isRec ? "#F43F5E" : (keyMouse.containsMouse ? dash.glass(dash.cBgElevated, 0.9) : dash.glass(dash.cBgCard, 0.85))
                border.width: 1
                border.color: isRec ? "#F43F5E" : (keyMouse.containsMouse ? dash.cAccent : dash.cBorder)

                scale: keyMouse.pressed ? 0.91 : 1.0
                Behavior on scale { NumberAnimation { duration: dash.dur(110); easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: dash.dur(130) } }

                Text {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: 3
                    anchors.leftMargin: 6
                    text: modelData.key
                    font.family: Theme.fontMono
                    font.pixelSize: dash.fs(7)
                    font.bold: true
                    color: isRec ? dash.onAccent : dash.cSubtext
                    opacity: keyMouse.containsMouse || isRec ? 0.95 : 0.5
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 1

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.icon
                        font.family: Theme.fontMono
                        font.pixelSize: dash.fs(13)
                        color: isRec ? dash.onAccent : (keyMouse.containsMouse ? dash.cAccent : dash.cText)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.label
                        font.family: Theme.fontMono
                        font.pixelSize: dash.fs(8)
                        font.bold: true
                        color: isRec ? dash.onAccent : dash.cSubtext
                    }
                }

                MouseArea {
                    id: keyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.runQuickAction(modelData.id)
                }
            }
        }
    }
}
