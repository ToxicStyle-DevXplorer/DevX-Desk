pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../../theme"
import "../../../../services"

ColumnLayout {
    id: rightWing
    required property var dash
    Layout.fillWidth: true
    Layout.preferredWidth: 300
    Layout.minimumWidth: 268
    Layout.fillHeight: true
    spacing: 7

    readonly property var chargeLimits: [80, 100]
    readonly property var quickKeyBtns: [
        { "id": "screenshot",  "key": "1", "icon": "󰄀", "label": "Shot" },
        { "id": "record",      "key": "2", "icon": "󰑊", "label": "Rec" },
        { "id": "wallpapers",  "key": "3", "icon": "󰸉", "label": "Walls" },
        { "id": "colorpicker", "key": "4", "icon": "󰈋", "label": "Pick" },
        { "id": "clearclip",   "key": "5", "icon": "󰃢", "label": "Wipe" },
        { "id": "reload",      "key": "6", "icon": "󰑐", "label": "Reload" }
    ]

    // 1. Карточка WI-FI & NETWORK (88px)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 88
        radius: rightWing.dash.rad16
        color: rightWing.dash.cCard85
        border.width: 1
        border.color: rightWing.dash.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Rectangle {
                    Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: rightWing.dash.rad3
                    color: rightWing.dash.wifiSignalPct >= 0 ? "#22C55E" : "#F43F5E"
                }

                Text {
                    Layout.fillWidth: true
                    text: rightWing.dash.wifiSsid
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs10
                    font.bold: true
                    color: rightWing.dash.cText
                    elide: Text.ElideRight
                }

                Rectangle {
                    visible: rightWing.dash.wifiBand.length > 0
                    Layout.preferredWidth: bndTxt.implicitWidth + 8
                    Layout.preferredHeight: 15
                    radius: rightWing.dash.rad4
                    color: rightWing.dash.cElev90
                    border.width: 1
                    border.color: rightWing.dash.cBorder

                    Text {
                        id: bndTxt
                        anchors.centerIn: parent
                        text: rightWing.dash.wifiBand
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: rightWing.dash.fs7
                        font.bold: true
                        color: rightWing.dash.cAccent
                    }
                }

                Text {
                    text: rightWing.dash.wifiSignalPct >= 0
                          ? (rightWing.dash.wifiSignalPct + "% · " + rightWing.dash.wifiDbm)
                          : "NO LINK"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs8
                    font.bold: true
                    color: rightWing.dash.wifiSignalPct >= 50 ? "#22C55E" : (rightWing.dash.wifiSignalPct >= 0 ? "#F59E0B" : "#F43F5E")
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 4
                radius: rightWing.dash.rad2
                color: rightWing.dash.cElev90

                Rectangle {
                    width: Math.max(4, parent.width * Math.min(1.0, Math.max(0.0, (rightWing.dash.wifiSignalPct >= 0 ? rightWing.dash.wifiSignalPct : 0) * 0.01)))
                    height: parent.height
                    radius: rightWing.dash.rad2
                    color: rightWing.dash.wifiSignalPct >= 50 ? "#22C55E" : "#F59E0B"
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "↓" + rightWing.dash.netRxRate + " ↑" + rightWing.dash.netTxRate
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs8
                    font.bold: true
                    color: "#38BDF8"
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: rightWing.dash.wifiBitrate
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs8
                    color: rightWing.dash.cSubtext
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "IP " + rightWing.dash.localIpAddr
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs8
                    color: rightWing.dash.cSubtext
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Σ ↓" + rightWing.dash.netRxTotal + " ↑" + rightWing.dash.netTxTotal
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs8
                    color: rightWing.dash.cText
                }
            }
        }
    }

    // 2. Карточка BATTERY, HEALTH, CYCLES & BYPASS CHARGE LIMIT (122px)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 122
        radius: rightWing.dash.rad16
        color: rightWing.dash.cCard85
        border.width: 1
        border.color: (rightWing.dash.batChargeLimit > 0 && rightWing.dash.batChargeLimit < 100) ? "#22C55E" : rightWing.dash.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                spacing: 6

                Text {
                    text: "BAT " + (rightWing.dash.batCapacityPct >= 0 ? (rightWing.dash.batCapacityPct + "%") : "--")
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs10
                    font.bold: true
                    color: rightWing.dash.cText
                }

                Rectangle {
                    Layout.preferredWidth: bStTxt.implicitWidth + 8
                    Layout.preferredHeight: 15
                    radius: rightWing.dash.rad4
                    color: rightWing.dash.batStatus === "CHARGING" ? rightWing.dash.cCharge18 : rightWing.dash.cElev90
                    border.width: 1
                    border.color: rightWing.dash.batStatus === "CHARGING" ? "#22C55E" : rightWing.dash.cBorder

                    Text {
                        id: bStTxt
                        anchors.centerIn: parent
                        text: rightWing.dash.batStatus
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: rightWing.dash.fs7
                        font.bold: true
                        color: rightWing.dash.batStatus === "CHARGING" ? "#22C55E" : rightWing.dash.cSubtext
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: rightWing.dash.powerWattsText
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs12
                    font.bold: true
                    color: rightWing.dash.powerWattsText.indexOf("+") === 0 ? "#22C55E" : "#38BDF8"
                }
            }

            // Шкала заряда с маркером лимита
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 4
                radius: rightWing.dash.rad2
                color: rightWing.dash.cElev90

                Rectangle {
                    width: Math.max(4, parent.width * Math.min(1.0, Math.max(0.0, (rightWing.dash.batCapacityPct >= 0 ? rightWing.dash.batCapacityPct : 0) * 0.01)))
                    height: parent.height
                    radius: rightWing.dash.rad2
                    color: rightWing.dash.batStatus === "CHARGING" ? "#22C55E" : (rightWing.dash.batCapacityPct <= 20 ? "#F43F5E" : "#38BDF8")
                }

                Rectangle {
                    visible: rightWing.dash.batChargeLimit > 0 && rightWing.dash.batChargeLimit < 100
                    x: Math.max(0, Math.min(parent.width - 2, parent.width * (rightWing.dash.batChargeLimit * 0.01)))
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
                    text: "ETA " + rightWing.dash.batTimeLeft
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs8
                    font.bold: true
                    color: rightWing.dash.cText
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: rightWing.dash.batEnergyWh + " · " + rightWing.dash.batVoltage
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs8
                    color: rightWing.dash.cSubtext
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Text {
                    text: rightWing.dash.batHealthPct >= 0 ? ("HEALTH " + rightWing.dash.batHealthPct + "%") : "AC DIRECT"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs8
                    font.bold: true
                    color: rightWing.dash.cAccent
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: rightWing.dash.batCycles >= 0 ? ("CYCLES " + rightWing.dash.batCycles) : ""
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs8
                    font.bold: true
                    color: rightWing.dash.cText
                }
            }

            // Переключатель безопасного порога заряда
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 22
                Layout.maximumHeight: 22
                spacing: 4

                Text {
                    text: rightWing.dash.batChargeLimit >= 0 ? "LIMIT" : "NO EC"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs7
                    font.bold: true
                    color: rightWing.dash.batChargeLimit >= 0 ? rightWing.dash.cSubtext : "#F59E0B"
                }

                Repeater {
                    model: rightWing.chargeLimits
                    delegate: Rectangle {
                        id: limBtn
                        required property int modelData
                        readonly property bool isLim: rightWing.dash.batChargeLimit === modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: rightWing.dash.rad6
                        color: isLim ? (modelData < 100 ? "#22C55E" : rightWing.dash.cAccent) : rightWing.dash.cElev90
                        border.width: 1
                        border.color: isLim ? (modelData < 100 ? "#22C55E" : rightWing.dash.cAccent) : rightWing.dash.cBorder

                        Text {
                            anchors.centerIn: parent
                            text: limBtn.modelData + "%"
                            textFormat: Text.PlainText
                            font.family: Theme.fontMono
                            font.pixelSize: rightWing.dash.fs8
                            font.bold: true
                            color: limBtn.isLim ? rightWing.dash.onAccent : rightWing.dash.cText
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: rightWing.dash.setChargeLimit(limBtn.modelData)
                        }
                    }
                }
            }
        }
    }

    // 3. Карточка TOP MEMORY (88px — статичная модель 3, 0 пересозданий каждые 1.5с!)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 88
        radius: rightWing.dash.rad16
        color: rightWing.dash.cCard85
        border.width: 1
        border.color: rightWing.dash.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 9
            spacing: 3

            Text {
                text: "TOP MEMORY"
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: rightWing.dash.fs8
                font.bold: true
                font.letterSpacing: 0.7
                color: rightWing.dash.cSubtext
            }

            Repeater {
                model: 3
                delegate: RowLayout {
                    id: topRow
                    required property int index
                    readonly property var entry: (rightWing.dash.topRamProcs && index < rightWing.dash.topRamProcs.length)
                                                 ? rightWing.dash.topRamProcs[index] : null
                    visible: entry !== null
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.preferredWidth: 108
                        text: topRow.entry ? topRow.entry.name : ""
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: rightWing.dash.fs9
                        font.bold: topRow.index === 0
                        color: topRow.index === 0 ? rightWing.dash.cText : rightWing.dash.cSubtext
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 4
                        radius: rightWing.dash.rad2
                        color: rightWing.dash.cElev90

                        Rectangle {
                            width: Math.max(4, parent.width * Math.min(1.0, topRow.entry ? (topRow.entry.pctNum / 35.0) : 0))
                            height: parent.height
                            radius: rightWing.dash.rad2
                            color: topRow.index === 0 ? rightWing.dash.ramAccent : rightWing.dash.cAccent
                        }
                    }

                    Text {
                        Layout.preferredWidth: 42
                        horizontalAlignment: Text.AlignRight
                        text: topRow.entry ? topRow.entry.rss : ""
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: rightWing.dash.fs9
                        font.bold: true
                        color: topRow.index === 0 ? rightWing.dash.ramAccent : rightWing.dash.cText
                    }
                }
            }
        }
    }

    // 4. Тактильная матрица кейкапов 3x2 (статичная модель, 0 пересозданий при записи экрана)
    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: 3
        rowSpacing: 6
        columnSpacing: 6

        Repeater {
            model: rightWing.quickKeyBtns

            delegate: Rectangle {
                id: keyCap
                required property var modelData
                readonly property bool isRec: modelData.id === "record" && SystemState.isRecording

                Layout.fillWidth: true
                Layout.preferredWidth: 84
                Layout.fillHeight: true
                radius: rightWing.dash.rad12
                color: isRec ? "#F43F5E" : (keyMouse.containsMouse ? rightWing.dash.cElev90 : rightWing.dash.cCard85)
                border.width: 1
                border.color: isRec ? "#F43F5E" : (keyMouse.containsMouse ? rightWing.dash.cAccent : rightWing.dash.cBorder)

                scale: keyMouse.pressed ? 0.91 : 1.0
                Behavior on scale {
                    enabled: !rightWing.dash.perfMode && !rightWing.dash.reduceMotion && rightWing.dash.durMul > 0
                    NumberAnimation { duration: rightWing.dash.dur(110); easing.type: Easing.OutBack }
                }
                Behavior on color {
                    enabled: !rightWing.dash.perfMode && !rightWing.dash.reduceMotion && rightWing.dash.durMul > 0
                    ColorAnimation { duration: rightWing.dash.dur(130) }
                }

                Text {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: 3
                    anchors.leftMargin: 6
                    text: keyCap.modelData.key
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: rightWing.dash.fs7
                    font.bold: true
                    color: keyCap.isRec ? rightWing.dash.onAccent : rightWing.dash.cSubtext
                    opacity: keyMouse.containsMouse || keyCap.isRec ? 0.95 : 0.5
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 1

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: keyCap.modelData.icon
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: rightWing.dash.fs13
                        color: keyCap.isRec ? rightWing.dash.onAccent : (keyMouse.containsMouse ? rightWing.dash.cAccent : rightWing.dash.cText)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: keyCap.isRec ? "Stop" : keyCap.modelData.label
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: rightWing.dash.fs8
                        font.bold: true
                        color: keyCap.isRec ? rightWing.dash.onAccent : rightWing.dash.cSubtext
                    }
                }

                MouseArea {
                    id: keyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.runQuickAction(keyCap.modelData.id)
                }
            }
        }
    }
}
