import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

ColumnLayout {
    property alias scopeCanvas: scopeCanvas
    required property var dash
    Layout.fillWidth: true
    Layout.minimumWidth: 380
    Layout.preferredWidth: 426
    Layout.fillHeight: true
    spacing: 8

    // 1. 3-канальный осциллограф SIGNAL SCOPE
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 132
        radius: 18
        color: Theme.bgCard
        border.width: 1
        border.color: Theme.borderDefault

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 7

                Text {
                    text: "SCOPE"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    font.letterSpacing: 0.8
                    color: Theme.textSecondary
                }

                Row {
                    spacing: 3
                    visible: dash.scopeFilter === 0 || dash.scopeFilter === 1
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5; color: dash.cpuAccent }
                    Text { text: "CPU " + SystemState.cpuUsage + "%"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: dash.cpuAccent }
                }

                Row {
                    spacing: 3
                    visible: (dash.scopeFilter === 0 || dash.scopeFilter === 2) && dash.gpuBusyPct >= 0
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5; color: dash.gpuAccent }
                    Text { text: "GPU " + dash.gpuBusyPct + "%"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: dash.gpuAccent }
                }

                Row {
                    spacing: 3
                    visible: dash.scopeFilter === 0 || dash.scopeFilter === 3
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5; color: dash.ramAccent }
                    Text { text: "RAM " + dash.ramPercentSafe + "%"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: dash.ramAccent }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: modeRow.implicitWidth + 6
                    radius: 9.5
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Row {
                        id: modeRow
                        anchors.centerIn: parent
                        spacing: 2

                        Repeater {
                            model: ["ALL", "CPU", "GPU", "RAM"]
                            delegate: Rectangle {
                                required property string modelData
                                required property int index
                                readonly property bool act: dash.scopeFilter === index
                                width: mTxt.implicitWidth + 8
                                height: 14
                                radius: 7
                                color: act ? Theme.accentPrimary : "transparent"

                                Text {
                                    id: mTxt
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: Theme.fontMono
                                    font.pixelSize: 7
                                    font.bold: true
                                    color: act ? "#090D16" : Theme.textSecondary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: dash.scopeFilter = index
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 11
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.borderDefault

                Canvas {
                    id: scopeCanvas
                    anchors.fill: parent
                    anchors.margins: 6
                    antialiasing: true

                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    function drawTrace(ctx, data, w, h, col, fillAlpha) {
                        if (!data || data.length < 2) return;
                        let step = w / (data.length - 1);

                        let grad = ctx.createLinearGradient(0, 0, 0, h);
                        grad.addColorStop(0, Qt.rgba(col.r, col.g, col.b, fillAlpha));
                        grad.addColorStop(1, Qt.rgba(col.r, col.g, col.b, 0.0));

                        ctx.beginPath();
                        ctx.moveTo(0, h);
                        for (let i = 0; i < data.length; i++) {
                            let x = i * step;
                            let y = h - (Math.min(100, Math.max(0, data[i])) / 100) * (h - 8) - 4;
                            ctx.lineTo(x, y);
                        }
                        ctx.lineTo(w, h);
                        ctx.closePath();
                        ctx.fillStyle = grad;
                        ctx.fill();

                        ctx.strokeStyle = col;
                        ctx.lineWidth = 1.8;
                        ctx.lineJoin = "round";
                        ctx.beginPath();
                        let lx = 0;
                        let ly = h;
                        for (let j = 0; j < data.length; j++) {
                            let x = j * step;
                            let y = h - (Math.min(100, Math.max(0, data[j])) / 100) * (h - 8) - 4;
                            if (j === 0) ctx.moveTo(x, y);
                            else ctx.lineTo(x, y);
                            lx = x;
                            ly = y;
                        }
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.arc(lx - 2, ly, 2.3, 0, Math.PI * 2);
                        ctx.fillStyle = col;
                        ctx.fill();
                    }

                    onPaint: {
                        let w = width;
                        let h = height;
                        if (w <= 4 || h <= 4) return;
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, w, h);

                        ctx.strokeStyle = "rgba(255, 255, 255, 0.05)";
                        ctx.lineWidth = 1;
                        for (let r = 1; r <= 2; r++) {
                            let gy = Math.round((h / 3) * r) + 0.5;
                            ctx.beginPath();
                            ctx.moveTo(0, gy);
                            ctx.lineTo(w, gy);
                            ctx.stroke();
                        }
                        for (let c = 1; c <= 5; c++) {
                            let gx = Math.round((w / 6) * c) + 0.5;
                            ctx.beginPath();
                            ctx.moveTo(gx, 0);
                            ctx.lineTo(gx, h);
                            ctx.stroke();
                        }

                        if (dash.scopeFilter === 0 || dash.scopeFilter === 3) {
                            drawTrace(ctx, SystemState.ramHistory, w, h, dash.ramAccent, 0.14);
                        }
                        if (dash.scopeFilter === 0 || dash.scopeFilter === 2) {
                            drawTrace(ctx, dash.gpuHistory, w, h, dash.gpuAccent, 0.18);
                        }
                        if (dash.scopeFilter === 0 || dash.scopeFilter === 1) {
                            drawTrace(ctx, SystemState.cpuHistory, w, h, dash.cpuAccent, 0.22);
                        }
                    }
                }
            }
        }
    }

    // 2. Расширенный блок GRAPHICS GPU
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 150
        radius: 18
        color: Theme.bgCard
        border.width: 1
        border.color: Theme.borderDefault

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 11
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "GRAPHICS GPU"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Theme.textSecondary
                }

                Rectangle {
                    visible: dash.gpuClockMhz > 0
                    Layout.preferredWidth: sClkTxt.implicitWidth + 10
                    Layout.preferredHeight: 17
                    radius: 5
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        id: sClkTxt
                        anchors.centerIn: parent
                        text: "SCLK " + dash.gpuClockMhz + "MHz"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: dash.gpuAccent
                    }
                }

                Rectangle {
                    visible: dash.gpuMemClockMhz > 0
                    Layout.preferredWidth: mClkTxt.implicitWidth + 10
                    Layout.preferredHeight: 17
                    radius: 5
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        id: mClkTxt
                        anchors.centerIn: parent
                        text: "MCLK " + dash.gpuMemClockMhz + "MHz"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textSecondary
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: dash.gpuBusyPct >= 0 ? (dash.gpuBusyPct + "%") : "--"
                    font.family: Theme.fontMono
                    font.pixelSize: 18
                    font.bold: true
                    color: dash.gpuAccent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "SHADER / CORE LOAD"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textSecondary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: (dash.igpuTemp >= 0 ? ("EDGE " + dash.igpuTemp + "°C") : "") +
                              (dash.gpuPowerWatts !== "--" ? (" · PWR " + dash.gpuPowerWatts) : "")
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: 3
                    color: Theme.bgElevated

                    Rectangle {
                        width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, (dash.gpuBusyPct >= 0 ? dash.gpuBusyPct : 0) / 100.0)))
                        height: parent.height
                        radius: 3
                        color: dash.gpuAccent
                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: dash.vramTotalGb > 0
                              ? ("VRAM " + dash.vramUsedGb.toFixed(2) + " / " + dash.vramTotalGb.toFixed(1) + " GB (" + dash.vramPercentSafe + "%)")
                              : "DEDICATED VRAM"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: dash.gttUsedGb > 0 ? ("GTT " + dash.gttUsedGb.toFixed(1) + "G") : ""
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textSecondary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: 3
                    color: Theme.bgElevated

                    Rectangle {
                        width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, dash.vramPercentSafe / 100.0)))
                        height: parent.height
                        radius: 3
                        color: "#38BDF8"
                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }

    // 3. Нижний ряд: MEMORY & STORAGE
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8

        // MEMORY
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 200
            Layout.fillHeight: true
            radius: 16
            color: Theme.bgCard
            border.width: 1
            border.color: Theme.borderDefault

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 11
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "MEMORY"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 0.7
                        color: Theme.textSecondary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: dash.ramPercentSafe + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 16
                        font.bold: true
                        color: dash.ramAccent
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: 3
                    color: Theme.bgElevated

                    Rectangle {
                        width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, dash.ramPercentSafe / 100.0)))
                        height: parent.height
                        radius: 3
                        color: dash.ramAccent
                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: SystemState.ramUsedGb.toFixed(1) + "/" + SystemState.ramTotalGb.toFixed(1) + "G"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "ZRAM " + dash.zramText
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.textSecondary
                    }
                }
            }
        }

        // STORAGE
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 200
            Layout.fillHeight: true
            radius: 16
            color: Theme.bgCard
            border.width: 1
            border.color: Theme.borderDefault

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 11
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "STORAGE"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 0.7
                        color: Theme.textSecondary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: SystemState.diskPercent + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 16
                        font.bold: true
                        color: SystemState.diskPercent >= 90 ? "#F43F5E" : Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: 3
                    color: Theme.bgElevated

                    Rectangle {
                        width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, SystemState.diskPercent / 100.0)))
                        height: parent.height
                        radius: 3
                        color: SystemState.diskPercent >= 90 ? "#F43F5E" : Theme.accentPrimary
                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: dash.homeFreeSpace + " free"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.textPrimary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "▲" + dash.diskReadRate + " ▼" + dash.diskWriteRate
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: "#38BDF8"
                    }
                }
            }
        }
    }
}
