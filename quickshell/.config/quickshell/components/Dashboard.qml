import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: dashWindow

    visible: SystemState.dashboardOpen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#88000000"

    onVisibleChanged: {
        if (visible) {
            dashScope.forceActiveFocus();
            cpuCanvas.requestPaint();
            ramCanvas.requestPaint();
        }
    }

    Connections {
        target: SystemState
        function onCpuHistoryChanged() { if (dashWindow.visible) cpuCanvas.requestPaint(); }
        function onRamHistoryChanged() { if (dashWindow.visible) ramCanvas.requestPaint(); }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: SystemState.dashboardOpen = false
    }

    FocusScope {
        id: dashScope
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: SystemState.dashboardOpen = false

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 680)
            height: dashCol.implicitHeight + 36
            radius: Theme.radiusOuter
            color: Theme.bgBase
            border.width: 1
            border.color: Theme.borderActive

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: dashCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 18
                spacing: 14

                // Заголовок + Uptime
                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "DEVX // TELEMETRY DASHBOARD"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.accentPrimary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "UP: " + SystemState.uptimeStr.toUpperCase()
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textSecondary
                    }
                }

                // Графики CPU и RAM
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Карточка CPU
                    Rectangle {
                        Layout.fillWidth: true
                        height: 135
                        radius: Theme.radiusInner
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "CPU LOAD"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: SystemState.cpuUsage + "%"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Theme.accentPrimary
                                }
                            }

                            Canvas {
                                id: cpuCanvas
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                onPaint: {
                                    let ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    let data = SystemState.cpuHistory;
                                    if (!data || data.length < 2) return;

                                    ctx.strokeStyle = Theme.accentPrimary;
                                    ctx.lineWidth = 2;
                                    ctx.beginPath();
                                    let step = width / (data.length - 1);
                                    for (let i = 0; i < data.length; i++) {
                                        let x = i * step;
                                        let y = height - (Math.min(100, Math.max(0, data[i])) / 100) * (height - 6) - 3;
                                        if (i === 0) ctx.moveTo(x, y);
                                        else ctx.lineTo(x, y);
                                    }
                                    ctx.stroke();
                                }
                            }
                        }
                    }

                    // Карточка RAM
                    Rectangle {
                        Layout.fillWidth: true
                        height: 135
                        radius: Theme.radiusInner
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "MEMORY"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: SystemState.ramUsedGb.toFixed(1) + " / " + SystemState.ramTotalGb.toFixed(1) + " GB"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.accentPrimary
                                }
                            }

                            Canvas {
                                id: ramCanvas
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                onPaint: {
                                    let ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    let data = SystemState.ramHistory;
                                    if (!data || data.length < 2) return;

                                    ctx.strokeStyle = Theme.accentPrimary;
                                    ctx.lineWidth = 2;
                                    ctx.beginPath();
                                    let step = width / (data.length - 1);
                                    for (let i = 0; i < data.length; i++) {
                                        let x = i * step;
                                        let y = height - (Math.min(100, Math.max(0, data[i])) / 100) * (height - 6) - 3;
                                        if (i === 0) ctx.moveTo(x, y);
                                        else ctx.lineTo(x, y);
                                    }
                                    ctx.stroke();
                                }
                            }
                        }
                    }
                }

                // Dot-matrix шкалы температуры и диска
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Температура CPU
                    Rectangle {
                        Layout.fillWidth: true
                        height: 62
                        radius: Theme.radiusInner
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "THERMAL"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: SystemState.cpuTemp + "°C"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: SystemState.cpuTemp >= 85 ? "#ff5555" : Theme.textPrimary
                                }
                            }

                            Row {
                                spacing: 4
                                Layout.alignment: Qt.AlignHCenter
                                Repeater {
                                    model: 24
                                    delegate: Rectangle {
                                        readonly property bool lit: ((index + 1) * (100 / 24)) <= SystemState.cpuTemp
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: lit ? (SystemState.cpuTemp >= 85 ? "#ff5555" : Theme.accentPrimary) : Theme.matrixOff
                                    }
                                }
                            }
                        }
                    }

                    // Диск /
                    Rectangle {
                        Layout.fillWidth: true
                        height: 62
                        radius: Theme.radiusInner
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "ROOT DISK"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: SystemState.diskLabel + " (" + SystemState.diskPercent + "%)"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }

                            Row {
                                spacing: 4
                                Layout.alignment: Qt.AlignHCenter
                                Repeater {
                                    model: 24
                                    delegate: Rectangle {
                                        readonly property bool lit: ((index + 1) * (100 / 24)) <= SystemState.diskPercent
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: lit ? Theme.accentPrimary : Theme.matrixOff
                                    }
                                }
                            }
                        }
                    }
                }

                // 6 быстрых действий
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { "id": "screenshot",  "icon": "󰄀", "label": "SHOT" },
                            { "id": "record",      "icon": "󰑋", "label": SystemState.isRecording ? "STOP REC" : "REC" },
                            { "id": "wallpapers",  "icon": "󰸉", "label": "WALLS" },
                            { "id": "colorpicker", "icon": "󰈊", "label": "PICKER" },
                            { "id": "clearclip",   "icon": "󰃢", "label": "WIPE CLIP" },
                            { "id": "reload",      "icon": "󰑓", "label": "RELOAD" }
                        ]

                        delegate: Rectangle {
                            readonly property bool isRecActive: modelData.id === "record" && SystemState.isRecording
                            Layout.fillWidth: true
                            height: 44
                            radius: Theme.radiusInner
                            color: isRecActive ? "#ff5555" : (actionMouse.containsMouse ? Theme.bgElevated : Theme.bgCard)
                            border.width: 1
                            border.color: isRecActive ? "#ff5555" : (actionMouse.containsMouse ? Theme.accentPrimary : Theme.borderDefault)

                            Column {
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.icon
                                    font.family: Theme.fontMono
                                    font.pixelSize: 14
                                    color: isRecActive ? Theme.bgBase : Theme.accentPrimary
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.label
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: isRecActive ? Theme.bgBase : Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: actionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemState.runQuickAction(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
