pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../../theme"
import "../../../../services"

Rectangle {
    id: leftWing
    required property var dash
    Layout.fillWidth: true
    Layout.preferredWidth: 300
    Layout.minimumWidth: 260
    Layout.fillHeight: true
    radius: dash.r(18)
    color: dash.cCard85
    border.width: 1
    border.color: dash.cBorder

    readonly property var powerProfileBtns: [
        { "id": "power-saver", "label": "LOW",  "tint": "#22C55E" },
        { "id": "balanced",    "label": "BAL",  "tint": "#38BDF8" },
        { "id": "performance", "label": "PERF", "tint": "#F59E0B" }
    ]

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 7

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false

            Column {
                spacing: 2
                Text {
                    text: "COMPUTE UNIT · " + leftWing.dash.cpuGovernor.toUpperCase()
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: leftWing.dash.fs8
                    font.bold: true
                    font.letterSpacing: 0.6
                    color: leftWing.dash.cSubtext
                }
                Text {
                    text: leftWing.dash.cpuFreqGhz + (SystemState.cpuTemp > 0 ? (" · " + SystemState.cpuTemp + "°C") : "")
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: leftWing.dash.fs10
                    font.bold: true
                    color: leftWing.dash.cpuAccent
                }
            }

            Item { Layout.fillWidth: true }

            RowLayout {
                spacing: 1
                Text {
                    Layout.alignment: Qt.AlignBaseline
                    text: String(SystemState.cpuUsage)
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: leftWing.dash.fs25
                    font.bold: true
                    color: leftWing.dash.cText
                }
                Text {
                    Layout.alignment: Qt.AlignBaseline
                    text: "%"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: leftWing.dash.fs11
                    font.bold: true
                    color: leftWing.dash.cpuAccent
                }
            }
        }

        // Компактный переключатель профилей питания: LOW / BAL / PERF
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 24
            Layout.maximumHeight: 24
            spacing: 5

            Repeater {
                model: leftWing.powerProfileBtns

                delegate: Rectangle {
                    id: profBtn
                    required property var modelData
                    readonly property bool isAct: leftWing.dash.powerProfileName === modelData.id

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: leftWing.dash.r(7)
                    color: isAct ? modelData.tint : leftWing.dash.cElev90
                    border.width: 1
                    border.color: isAct ? modelData.tint : (profBtnMouse.containsMouse ? modelData.tint : leftWing.dash.cBorder)

                    Text {
                        anchors.centerIn: parent
                        text: profBtn.modelData.label
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: leftWing.dash.fs8
                        font.bold: true
                        color: profBtn.isAct ? leftWing.dash.onAccent : leftWing.dash.cText
                    }

                    MouseArea {
                        id: profBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: leftWing.dash.setPowerProfile(profBtn.modelData.id)
                    }
                }
            }
        }

        // Большой эквалайзер потоков (индексная модель — 0 пересозданий 16 полос каждые 1.5с!)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 145
            radius: leftWing.dash.r(13)
            color: leftWing.dash.cElev90
            border.width: 1
            border.color: leftWing.dash.cBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 9
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Text {
                        text: leftWing.dash.hoveredCore >= 0 && leftWing.dash.hoveredCore < leftWing.dash.coreLoads.length
                              ? ("CORE " + leftWing.dash.hoveredCore + " · " + Math.round(leftWing.dash.coreLoads[leftWing.dash.hoveredCore] * 100) + "%")
                              : "THREAD EQUALIZER"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: leftWing.dash.fs8
                        font.bold: true
                        font.letterSpacing: 0.7
                        color: leftWing.dash.hoveredCore >= 0 ? leftWing.dash.cAccent : leftWing.dash.cSubtext
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: leftWing.dash.coreLoads.length + "T"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: leftWing.dash.fs8
                        font.bold: true
                        color: leftWing.dash.cAccent
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Column {
                        anchors.fill: parent
                        spacing: Math.max(1, (height - 3) * 0.25)
                        Item { width: parent.width; height: 1 }
                        Rectangle { width: parent.width; height: 1; color: leftWing.dash.cWhite04 }
                        Rectangle { width: parent.width; height: 1; color: leftWing.dash.cWhite06 }
                        Rectangle { width: parent.width; height: 1; color: leftWing.dash.cWhite04 }
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 3

                        Repeater {
                            model: Math.max(0, leftWing.dash.coreLoads.length)
                            delegate: Item {
                                id: coreBar
                                required property int index
                                readonly property real loadVal: index < leftWing.dash.coreLoads.length ? leftWing.dash.coreLoads[index] : 0
                                readonly property real peakVal: (leftWing.dash.corePeaks && index < leftWing.dash.corePeaks.length) ? leftWing.dash.corePeaks[index] : loadVal
                                readonly property color barCol: loadVal >= 0.85 ? "#F43F5E" : (loadVal >= 0.6 ? "#F59E0B" : leftWing.dash.cAccent)
                                readonly property bool isHov: leftWing.dash.hoveredCore === index

                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Rectangle {
                                    anchors.fill: parent
                                    radius: leftWing.dash.rad3
                                    color: coreBar.isHov ? leftWing.dash.cWhite09 : leftWing.dash.cWhite03
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    radius: leftWing.dash.rad3
                                    height: Math.max(4, Math.round(coreBar.height * Math.max(0.05, Math.min(1.0, coreBar.loadVal))))
                                    color: coreBar.barCol
                                    opacity: coreBar.isHov ? 1.0 : 0.9
                                    Behavior on height {
                                        enabled: !leftWing.dash.perfMode && !leftWing.dash.reduceMotion && leftWing.dash.durMul > 0
                                        NumberAnimation { duration: leftWing.dash.dur(180); easing.type: Easing.OutCubic }
                                    }
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 2
                                    radius: leftWing.dash.r(1)
                                    color: coreBar.isHov ? leftWing.dash.cText : coreBar.barCol
                                    opacity: 0.75
                                    transform: Translate {
                                        y: Math.max(0, coreBar.height - Math.max(5, Math.round(coreBar.height * Math.max(0.06, Math.min(0.98, coreBar.peakVal)))) - 2)
                                        Behavior on y {
                                            enabled: !leftWing.dash.perfMode && !leftWing.dash.reduceMotion && leftWing.dash.durMul > 0
                                            NumberAnimation { duration: leftWing.dash.dur(220); easing.type: Easing.OutCubic }
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onEntered: leftWing.dash.hoveredCore = coreBar.index
                                    onExited: if (leftWing.dash.hoveredCore === coreBar.index) leftWing.dash.hoveredCore = -1
                                }
                            }
                        }
                    }
                }
            }
        }

        // Термоблок и 3 контрастные кнопки форсажа вентиляторов
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 74
            Layout.maximumHeight: 74
            radius: leftWing.dash.r(13)
            color: leftWing.dash.cElev90
            border.width: 1
            border.color: leftWing.dash.fanBoostActive ? "#38BDF8" : leftWing.dash.cBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 9
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Text {
                        text: "iGPU " + (leftWing.dash.igpuTemp >= 0 ? leftWing.dash.igpuTemp + "°" : "--") + " · NVMe " + (leftWing.dash.nvmeTemp >= 0 ? leftWing.dash.nvmeTemp + "°" : "--")
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: leftWing.dash.fs9
                        color: leftWing.dash.cSubtext
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: leftWing.dash.fanRpm > 0
                              ? (leftWing.dash.fanRpm + " RPM")
                              : (leftWing.dash.fanBoostActive ? "TURBO MAX" : "FAN AUTO")
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: leftWing.dash.fs9
                        font.bold: true
                        color: leftWing.dash.fanBoostActive ? "#38BDF8" : leftWing.dash.cAccent
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 28
                    Layout.maximumHeight: 28
                    spacing: 6

                    Rectangle {
                        id: fanAutoBtn
                        readonly property bool isAct: !leftWing.dash.fanBoostActive
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: leftWing.dash.rad8
                        color: isAct ? leftWing.dash.cAccent : leftWing.dash.cCard85
                        border.width: 1
                        border.color: isAct ? leftWing.dash.cAccent : leftWing.dash.cBorderActive

                        Text {
                            anchors.centerIn: parent
                            text: "AUTO"
                            textFormat: Text.PlainText
                            font.family: Theme.fontMono
                            font.pixelSize: leftWing.dash.fs9
                            font.bold: true
                            color: fanAutoBtn.isAct ? leftWing.dash.onAccent : leftWing.dash.cText
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: leftWing.dash.setFanMode(0)
                        }
                    }

                    Rectangle {
                        id: fan1mBtn
                        readonly property bool isAct: leftWing.dash.fanBoostActive && leftWing.dash.fanBoostDuration === 60
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: leftWing.dash.rad8
                        color: isAct ? "#38BDF8" : leftWing.dash.cCard85
                        border.width: 1
                        border.color: isAct ? "#38BDF8" : (fan1mMouse.containsMouse ? "#38BDF8" : leftWing.dash.cBorderActive)

                        Text {
                            anchors.centerIn: parent
                            text: fan1mBtn.isAct ? leftWing.dash.formatCountdown(leftWing.dash.fanBoostSecondsLeft) : "MAX 1M"
                            textFormat: Text.PlainText
                            font.family: Theme.fontMono
                            font.pixelSize: leftWing.dash.fs9
                            font.bold: true
                            color: fan1mBtn.isAct ? leftWing.dash.onAccent : leftWing.dash.cText
                        }

                        MouseArea {
                            id: fan1mMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: leftWing.dash.setFanMode(60)
                        }
                    }

                    Rectangle {
                        id: fan3mBtn
                        readonly property bool isAct: leftWing.dash.fanBoostActive && leftWing.dash.fanBoostDuration === 180
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: leftWing.dash.rad8
                        color: isAct ? "#38BDF8" : leftWing.dash.cCard85
                        border.width: 1
                        border.color: isAct ? "#38BDF8" : (fan3mMouse.containsMouse ? "#38BDF8" : leftWing.dash.cBorderActive)

                        Text {
                            anchors.centerIn: parent
                            text: fan3mBtn.isAct ? leftWing.dash.formatCountdown(leftWing.dash.fanBoostSecondsLeft) : "MAX 3M"
                            textFormat: Text.PlainText
                            font.family: Theme.fontMono
                            font.pixelSize: leftWing.dash.fs9
                            font.bold: true
                            color: fan3mBtn.isAct ? leftWing.dash.onAccent : leftWing.dash.cText
                        }

                        MouseArea {
                            id: fan3mMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: leftWing.dash.setFanMode(180)
                        }
                    }
                }
            }
        }
    }
}
