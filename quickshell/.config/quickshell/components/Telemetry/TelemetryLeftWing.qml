import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    required property var dash
    Layout.preferredWidth: 274
    Layout.minimumWidth: 260
    Layout.fillHeight: true
    radius: 18
    color: Theme.bgCard
    border.width: 1
    border.color: Theme.borderDefault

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
                    text: "COMPUTE UNIT · " + dash.cpuGovernor.toUpperCase()
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.bold: true
                    font.letterSpacing: 0.6
                    color: Theme.textSecondary
                }
                Text {
                    text: dash.cpuFreqGhz + (SystemState.cpuTemp > 0 ? (" · " + SystemState.cpuTemp + "°C") : "")
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: dash.cpuAccent
                }
            }

            Item { Layout.fillWidth: true }

            RowLayout {
                spacing: 1
                Text {
                    Layout.alignment: Qt.AlignBaseline
                    text: String(SystemState.cpuUsage)
                    font.family: Theme.fontMono
                    font.pixelSize: 25
                    font.bold: true
                    color: Theme.textPrimary
                }
                Text {
                    Layout.alignment: Qt.AlignBaseline
                    text: "%"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: dash.cpuAccent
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
                model: [
                    { "id": "power-saver", "label": "LOW",  "tint": "#22C55E" },
                    { "id": "balanced",    "label": "BAL",  "tint": "#38BDF8" },
                    { "id": "performance", "label": "PERF", "tint": "#F59E0B" }
                ]

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isAct: dash.powerProfileName === modelData.id

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 7
                    color: isAct ? modelData.tint : Theme.bgElevated
                    border.width: 1
                    border.color: isAct ? modelData.tint : (profBtnMouse.containsMouse ? modelData.tint : Theme.borderDefault)

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: isAct ? "#090D16" : Theme.textPrimary
                    }

                    MouseArea {
                        id: profBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dash.setPowerProfile(modelData.id)
                    }
                }
            }
        }

        // Большой эквалайзер потоков
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 145
            radius: 13
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 9
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Text {
                        text: dash.hoveredCore >= 0 && dash.hoveredCore < dash.coreLoads.length
                              ? ("CORE " + dash.hoveredCore + " · " + Math.round(dash.coreLoads[dash.hoveredCore] * 100) + "%")
                              : "THREAD EQUALIZER"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        font.letterSpacing: 0.7
                        color: dash.hoveredCore >= 0 ? Theme.accentPrimary : Theme.textSecondary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: dash.coreLoads.length + "T"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.accentPrimary
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Column {
                        anchors.fill: parent
                        spacing: Math.max(1, (height - 3) / 4)
                        Item { width: parent.width; height: 1 }
                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.04) }
                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.06) }
                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.04) }
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 3

                        Repeater {
                            model: dash.coreLoads
                            delegate: Item {
                                required property real modelData
                                required property int index
                                readonly property real peakVal: (dash.corePeaks && dash.corePeaks.length > index) ? dash.corePeaks[index] : modelData
                                readonly property color barCol: modelData >= 0.85 ? "#F43F5E" : (modelData >= 0.6 ? "#F59E0B" : Theme.accentPrimary)
                                readonly property bool isHov: dash.hoveredCore === index

                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 3
                                    color: isHov ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.03)
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    radius: 3
                                    height: Math.max(4, Math.round(parent.height * Math.max(0.05, Math.min(1.0, modelData))))
                                    color: barCol
                                    opacity: isHov ? 1.0 : 0.9
                                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: Math.max(5, Math.round(parent.height * Math.max(0.06, Math.min(0.98, peakVal))))
                                    height: 2
                                    radius: 1
                                    color: isHov ? Theme.textPrimary : barCol
                                    opacity: 0.75
                                    Behavior on anchors.bottomMargin { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onEntered: dash.hoveredCore = index
                                    onExited: if (dash.hoveredCore === index) dash.hoveredCore = -1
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
            radius: 13
            color: Theme.bgElevated
            border.width: 1
            border.color: dash.fanBoostActive ? "#38BDF8" : Theme.borderDefault

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 9
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Text {
                        text: "iGPU " + (dash.igpuTemp >= 0 ? dash.igpuTemp + "°" : "--") + " · NVMe " + (dash.nvmeTemp >= 0 ? dash.nvmeTemp + "°" : "--")
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.textSecondary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: dash.fanRpm > 0
                              ? (dash.fanRpm + " RPM")
                              : (dash.fanBoostActive ? "TURBO MAX" : "FAN AUTO")
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: dash.fanBoostActive ? "#38BDF8" : Theme.accentPrimary
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 28
                    Layout.maximumHeight: 28
                    spacing: 6

                    // Кнопка AUTO
                    Rectangle {
                        readonly property bool isAct: !dash.fanBoostActive
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 8
                        color: isAct ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: isAct ? Theme.accentPrimary : Theme.borderActive

                        Text {
                            anchors.centerIn: parent
                            text: "AUTO"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: parent.isAct ? "#090D16" : Theme.textPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dash.setFanMode(0)
                        }
                    }

                    // Кнопка MAX 1M (60 сек)
                    Rectangle {
                        readonly property bool isAct: dash.fanBoostActive && dash.fanBoostDuration === 60
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 8
                        color: isAct ? "#38BDF8" : Theme.bgCard
                        border.width: 1
                        border.color: isAct ? "#38BDF8" : (fan1mMouse.containsMouse ? "#38BDF8" : Theme.borderActive)

                        Text {
                            anchors.centerIn: parent
                            text: parent.isAct ? dash.formatCountdown(dash.fanBoostSecondsLeft) : "MAX 1M"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: parent.isAct ? "#090D16" : Theme.textPrimary
                        }

                        MouseArea {
                            id: fan1mMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dash.setFanMode(60)
                        }
                    }

                    // Кнопка MAX 3M (180 сек)
                    Rectangle {
                        readonly property bool isAct: dash.fanBoostActive && dash.fanBoostDuration === 180
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 8
                        color: isAct ? "#38BDF8" : Theme.bgCard
                        border.width: 1
                        border.color: isAct ? "#38BDF8" : (fan3mMouse.containsMouse ? "#38BDF8" : Theme.borderActive)

                        Text {
                            anchors.centerIn: parent
                            text: parent.isAct ? dash.formatCountdown(dash.fanBoostSecondsLeft) : "MAX 3M"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: parent.isAct ? "#090D16" : Theme.textPrimary
                        }

                        MouseArea {
                            id: fan3mMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dash.setFanMode(180)
                        }
                    }
                }
            }
        }
    }
}
