pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../../theme"
import "../../../../services"

ColumnLayout {
    id: centerWing
    property alias scopeCanvas: scopeCanvas
    required property var dash
    Layout.fillWidth: true
    Layout.minimumWidth: 380
    Layout.preferredWidth: 460
    Layout.fillHeight: true
    spacing: 8

    readonly property var scopeModes: ["ALL", "CPU", "GPU", "RAM"]

    // 1. 3-канальный осциллограф SIGNAL SCOPE
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 132
        radius: centerWing.dash.r(18)
        color: centerWing.dash.cCard85
        border.width: 1
        border.color: centerWing.dash.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 7

                Text {
                    text: "SCOPE"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: centerWing.dash.fs9
                    font.bold: true
                    font.letterSpacing: 0.8
                    color: centerWing.dash.cSubtext
                }

                Row {
                    spacing: 3
                    visible: centerWing.dash.scopeFilter === 0 || centerWing.dash.scopeFilter === 1
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: centerWing.dash.r(2.5); color: centerWing.dash.cpuAccent }
                    Text { text: "CPU " + SystemState.cpuUsage + "%"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: centerWing.dash.fs8; font.bold: true; color: centerWing.dash.cpuAccent }
                }

                Row {
                    spacing: 3
                    visible: (centerWing.dash.scopeFilter === 0 || centerWing.dash.scopeFilter === 2) && centerWing.dash.gpuBusyPct >= 0
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: centerWing.dash.r(2.5); color: centerWing.dash.gpuAccent }
                    Text { text: "GPU " + centerWing.dash.gpuBusyPct + "%"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: centerWing.dash.fs8; font.bold: true; color: centerWing.dash.gpuAccent }
                }

                Row {
                    spacing: 3
                    visible: centerWing.dash.scopeFilter === 0 || centerWing.dash.scopeFilter === 3
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: centerWing.dash.r(2.5); color: centerWing.dash.ramAccent }
                    Text { text: "RAM " + centerWing.dash.ramPercentSafe + "%"; textFormat: Text.PlainText; font.family: Theme.fontMono; font.pixelSize: centerWing.dash.fs8; font.bold: true; color: centerWing.dash.ramAccent }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: modeRow.implicitWidth + 6
                    radius: centerWing.dash.r(9.5)
                    color: centerWing.dash.cElev90
                    border.width: 1
                    border.color: centerWing.dash.cBorder

                    Row {
                        id: modeRow
                        anchors.centerIn: parent
                        spacing: 2

                        Repeater {
                            model: centerWing.scopeModes
                            delegate: Rectangle {
                                id: modePill
                                required property string modelData
                                required property int index
                                readonly property bool act: centerWing.dash.scopeFilter === index
                                width: mTxt.implicitWidth + 8
                                height: 14
                                radius: centerWing.dash.r(7)
                                color: act ? centerWing.dash.cAccent : "transparent"

                                Text {
                                    id: mTxt
                                    anchors.centerIn: parent
                                    text: modePill.modelData
                                    textFormat: Text.PlainText
                                    font.family: Theme.fontMono
                                    font.pixelSize: centerWing.dash.fs7
                                    font.bold: true
                                    color: modePill.act ? centerWing.dash.onAccent : centerWing.dash.cSubtext
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: centerWing.dash.scopeFilter = modePill.index
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: centerWing.dash.rad11
                color: centerWing.dash.cElev90
                border.width: 1
                border.color: centerWing.dash.cBorder

                Canvas {
                    id: scopeCanvas
                    anchors.fill: parent
                    anchors.margins: 6
                    antialiasing: true
                    renderStrategy: Canvas.Cooperative

                    onWidthChanged: if (visible) requestPaint()
                    onHeightChanged: if (visible) requestPaint()

                    function drawTrace(ctx, data, w, h, col, fillAlpha): void {
                        if (!data || data.length < 2) return;
                        const len = data.length;
                        const step = w / (len - 1);
                        const spanH = h - 8;

                        const grad = ctx.createLinearGradient(0, 0, 0, h);
                        grad.addColorStop(0, Qt.rgba(col.r, col.g, col.b, fillAlpha));
                        grad.addColorStop(1, Qt.rgba(col.r, col.g, col.b, 0.0));

                        ctx.beginPath();
                        ctx.moveTo(0, h);
                        let lx = 0, ly = h;
                        for (let i = 0; i < len; i++) {
                            const x = i * step;
                            const y = h - (Math.min(100, Math.max(0, data[i])) * 0.01) * spanH - 4;
                            ctx.lineTo(x, y);
                            lx = x;
                            ly = y;
                        }
                        ctx.lineTo(w, h);
                        ctx.closePath();
                        ctx.fillStyle = grad;
                        ctx.fill();

                        ctx.strokeStyle = col;
                        ctx.lineWidth = 1.8;
                        ctx.lineJoin = "round";
                        ctx.beginPath();
                        for (let j = 0; j < len; j++) {
                            const x = j * step;
                            const y = h - (Math.min(100, Math.max(0, data[j])) * 0.01) * spanH - 4;
                            if (j === 0) ctx.moveTo(x, y);
                            else ctx.lineTo(x, y);
                        }
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.arc(lx - 2, ly, 2.3, 0, 6.2831853);
                        ctx.fillStyle = col;
                        ctx.fill();
                    }

                    onPaint: {
                        if (!visible) return;
                        const w = width;
                        const h = height;
                        if (w <= 4 || h <= 4) return;
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, w, h);

                        // Единый путь для сетки (1 stroke вместо 7)
                        ctx.strokeStyle = "rgba(255, 255, 255, 0.05)";
                        ctx.lineWidth = 1;
                        ctx.beginPath();
                        for (let r = 1; r <= 2; r++) {
                            const gy = Math.round((h / 3) * r) + 0.5;
                            ctx.moveTo(0, gy);
                            ctx.lineTo(w, gy);
                        }
                        for (let c = 1; c <= 5; c++) {
                            const gx = Math.round((w / 6) * c) + 0.5;
                            ctx.moveTo(gx, 0);
                            ctx.lineTo(gx, h);
                        }
                        ctx.stroke();

                        const f = centerWing.dash.scopeFilter;
                        if (f === 0 || f === 3) drawTrace(ctx, SystemState.ramHistory, w, h, centerWing.dash.ramAccent, 0.14);
                        if (f === 0 || f === 2) drawTrace(ctx, centerWing.dash.gpuHistory, w, h, centerWing.dash.gpuAccent, 0.18);
                        if (f === 0 || f === 1) drawTrace(ctx, SystemState.cpuHistory, w, h, centerWing.dash.cpuAccent, 0.22);
                    }
                }
            }
        }
    }

    // 2. Расширенный блок GRAPHICS GPU
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 150
        radius: centerWing.dash.r(18)
        color: centerWing.dash.cCard85
        border.width: 1
        border.color: centerWing.dash.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 11
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "GRAPHICS GPU"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: centerWing.dash.fs9
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: centerWing.dash.cSubtext
                }

                Rectangle {
                    visible: centerWing.dash.gpuClockMhz > 0
                    Layout.preferredWidth: sClkTxt.implicitWidth + 10
                    Layout.preferredHeight: 17
                    radius: centerWing.dash.rad5
                    color: centerWing.dash.cElev90
                    border.width: 1
                    border.color: centerWing.dash.cBorder

                    Text {
                        id: sClkTxt
                        anchors.centerIn: parent
                        text: "SCLK " + centerWing.dash.gpuClockMhz + "MHz"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs8
                        font.bold: true
                        color: centerWing.dash.gpuAccent
                    }
                }

                Rectangle {
                    visible: centerWing.dash.gpuMemClockMhz > 0
                    Layout.preferredWidth: mClkTxt.implicitWidth + 10
                    Layout.preferredHeight: 17
                    radius: centerWing.dash.rad5
                    color: centerWing.dash.cElev90
                    border.width: 1
                    border.color: centerWing.dash.cBorder

                    Text {
                        id: mClkTxt
                        anchors.centerIn: parent
                        text: "MCLK " + centerWing.dash.gpuMemClockMhz + "MHz"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs8
                        color: centerWing.dash.cSubtext
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: centerWing.dash.gpuBusyPct >= 0 ? (centerWing.dash.gpuBusyPct + "%") : "--"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: centerWing.dash.fs18
                    font.bold: true
                    color: centerWing.dash.gpuAccent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "SHADER / CORE LOAD"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs8
                        color: centerWing.dash.cSubtext
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: (centerWing.dash.igpuTemp >= 0 ? ("EDGE " + centerWing.dash.igpuTemp + "°C") : "") +
                              (centerWing.dash.gpuPowerWatts !== "--" ? (" · PWR " + centerWing.dash.gpuPowerWatts) : "")
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs8
                        font.bold: true
                        color: centerWing.dash.cText
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: centerWing.dash.rad3
                    color: centerWing.dash.cElev90

                    Rectangle {
                        width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, (centerWing.dash.gpuBusyPct >= 0 ? centerWing.dash.gpuBusyPct : 0) * 0.01)))
                        height: parent.height
                        radius: centerWing.dash.rad3
                        color: centerWing.dash.gpuAccent
                        Behavior on width {
                            enabled: !centerWing.dash.perfMode && !centerWing.dash.reduceMotion && centerWing.dash.durMul > 0
                            NumberAnimation { duration: centerWing.dash.dur(240); easing.type: Easing.OutCubic }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: centerWing.dash.vramTotalGb > 0
                              ? ("VRAM " + centerWing.dash.vramUsedGb.toFixed(2) + " / " + centerWing.dash.vramTotalGb.toFixed(1) + " GB (" + centerWing.dash.vramPercentSafe + "%)")
                              : "DEDICATED VRAM"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs8
                        font.bold: true
                        color: centerWing.dash.cText
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: centerWing.dash.gttUsedGb > 0 ? ("GTT " + centerWing.dash.gttUsedGb.toFixed(1) + "G") : ""
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs8
                        color: centerWing.dash.cSubtext
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: centerWing.dash.rad3
                    color: centerWing.dash.cElev90

                    Rectangle {
                        width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, centerWing.dash.vramPercentSafe * 0.01)))
                        height: parent.height
                        radius: centerWing.dash.rad3
                        color: "#38BDF8"
                        Behavior on width {
                            enabled: !centerWing.dash.perfMode && !centerWing.dash.reduceMotion && centerWing.dash.durMul > 0
                            NumberAnimation { duration: centerWing.dash.dur(240); easing.type: Easing.OutCubic }
                        }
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
            radius: centerWing.dash.rad16
            color: centerWing.dash.cCard85
            border.width: 1
            border.color: centerWing.dash.cBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 11
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "MEMORY"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs9
                        font.bold: true
                        font.letterSpacing: 0.7
                        color: centerWing.dash.cSubtext
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: centerWing.dash.ramPercentSafe + "%"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs16
                        font.bold: true
                        color: centerWing.dash.ramAccent
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: centerWing.dash.rad3
                    color: centerWing.dash.cElev90

                    Rectangle {
                        width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, centerWing.dash.ramPercentSafe * 0.01)))
                        height: parent.height
                        radius: centerWing.dash.rad3
                        color: centerWing.dash.ramAccent
                        Behavior on width {
                            enabled: !centerWing.dash.perfMode && !centerWing.dash.reduceMotion && centerWing.dash.durMul > 0
                            NumberAnimation { duration: centerWing.dash.dur(240); easing.type: Easing.OutCubic }
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: SystemState.ramUsedGb.toFixed(1) + "/" + SystemState.ramTotalGb.toFixed(1) + "G"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs9
                        font.bold: true
                        color: centerWing.dash.cText
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "ZRAM " + centerWing.dash.zramText
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs9
                        color: centerWing.dash.cSubtext
                    }
                }
            }
        }

        // STORAGE
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 200
            Layout.fillHeight: true
            radius: centerWing.dash.rad16
            color: centerWing.dash.cCard85
            border.width: 1
            border.color: centerWing.dash.cBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 11
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "STORAGE"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs9
                        font.bold: true
                        font.letterSpacing: 0.7
                        color: centerWing.dash.cSubtext
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: SystemState.diskPercent + "%"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs16
                        font.bold: true
                        color: SystemState.diskPercent >= 90 ? "#F43F5E" : centerWing.dash.cText
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: centerWing.dash.rad3
                    color: centerWing.dash.cElev90

                    Rectangle {
                        width: Math.max(6, parent.width * Math.min(1.0, Math.max(0.0, SystemState.diskPercent * 0.01)))
                        height: parent.height
                        radius: centerWing.dash.rad3
                        color: SystemState.diskPercent >= 90 ? "#F43F5E" : centerWing.dash.cAccent
                        Behavior on width {
                            enabled: !centerWing.dash.perfMode && !centerWing.dash.reduceMotion && centerWing.dash.durMul > 0
                            NumberAnimation { duration: centerWing.dash.dur(240); easing.type: Easing.OutCubic }
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: centerWing.dash.homeFreeSpace + " free"
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs9
                        font.bold: true
                        color: centerWing.dash.cText
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "▲" + centerWing.dash.diskReadRate + " ▼" + centerWing.dash.diskWriteRate
                        textFormat: Text.PlainText
                        font.family: Theme.fontMono
                        font.pixelSize: centerWing.dash.fs8
                        color: "#38BDF8"
                    }
                }
            }
        }
    }
}
