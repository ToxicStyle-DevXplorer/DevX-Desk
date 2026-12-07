import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

Rectangle {
    required property var sysRoot
    visible: sysRoot.activeDrawer === "scope"
    enabled: sysRoot.activeDrawer === "scope"
    Layout.fillWidth: true
    Layout.preferredHeight: 76
    radius: 4
    color: Qt.rgba(0.03, 0.05, 0.08, 0.55)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.10)
    clip: true

    WheelHandler {
        onWheel: (event) => {
            let dir = event.angleDelta.y > 0 ? -1 : 1;
            sysRoot.scopeTab = (sysRoot.scopeTab + dir + 4) % 4;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 4

        // Вкладки дровера SCOPE + контекстные значения
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 15
            spacing: 4

            Repeater {
                model: ["WAVE", "PROCS", "DISKS", "POWER"]
                delegate: Rectangle {
                    radius: 2
                    implicitWidth: tabTxt.implicitWidth + 8
                    implicitHeight: 14
                    color: sysRoot.scopeTab === index ? Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.22) : "transparent"
                    border.width: sysRoot.scopeTab === index ? 1 : 0
                    border.color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.45)

                    Text {
                        id: tabTxt
                        anchors.centerIn: parent
                        text: modelData
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: sysRoot.scopeTab === index
                        color: sysRoot.scopeTab === index ? Theme.accentPrimary : Theme.textSecondary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sysRoot.scopeTab = index
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: sysRoot.scopeTab === 0
                text: sysRoot.cpuFreqGhz + " · ZRAM " + sysRoot.zramText
                font.family: Theme.fontMono
                font.pixelSize: 8
                color: Theme.textSecondary
            }

            Text {
                visible: sysRoot.scopeTab === 1
                text: "TOP-3 RAM"
                font.family: Theme.fontMono
                font.pixelSize: 8
                color: "#38BDF8"
            }

            Text {
                visible: sysRoot.scopeTab === 2
                text: "R:" + sysRoot.diskReadRate + " W:" + sysRoot.diskWriteRate + (sysRoot.nvmeTemp >= 0 ? (" · NVMe " + sysRoot.nvmeTemp + "°") : "")
                font.family: Theme.fontMono
                font.pixelSize: 8
                color: Theme.textSecondary
            }

            Text {
                visible: sysRoot.scopeTab === 3
                text: "HEALTH " + (sysRoot.batHealthPct >= 0 ? (sysRoot.batHealthPct + "%") : "N/A") + (sysRoot.batCycles >= 0 ? (" · " + sysRoot.batCycles + " CYC") : "")
                font.family: Theme.fontMono
                font.pixelSize: 8
                color: sysRoot.batHealthPct >= 80 ? "#22C55E" : Theme.textSecondary
            }
        }

        // Контент выбранной вкладки дровера SCOPE
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Вкладка 0: Осциллограф CPU + RAM
            Canvas {
                id: dualScopeCanvas
                anchors.fill: parent
                visible: sysRoot.scopeTab === 0
                antialiasing: true

                readonly property color cpuCol: sysRoot.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
                readonly property color ramCol: "#38BDF8"

                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                Connections {
                    target: sysRoot
                    function onCpuHistoryChanged() { if (sysRoot.isCurrentTab && sysRoot.activeDrawer === "scope" && sysRoot.scopeTab === 0) dualScopeCanvas.requestPaint(); }
                    function onRamHistoryChanged() { if (sysRoot.isCurrentTab && sysRoot.activeDrawer === "scope" && sysRoot.scopeTab === 0) dualScopeCanvas.requestPaint(); }
                    function onScopeTabChanged() { if (sysRoot.isCurrentTab && sysRoot.activeDrawer === "scope" && sysRoot.scopeTab === 0) dualScopeCanvas.requestPaint(); }
                    function onActiveDrawerChanged() { if (sysRoot.isCurrentTab && sysRoot.activeDrawer === "scope" && sysRoot.scopeTab === 0) dualScopeCanvas.requestPaint(); }
                    function onIsCurrentTabChanged() { if (sysRoot.isCurrentTab && sysRoot.activeDrawer === "scope" && sysRoot.scopeTab === 0) dualScopeCanvas.requestPaint(); }
                }

                onPaint: {
                    var w = width;
                    var h = height;
                    if (w <= 4 || h <= 4) return;
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, w, h);

                    ctx.strokeStyle = "rgba(255, 255, 255, 0.06)";
                    ctx.lineWidth = 1;
                    var midY = Math.round(h * 0.5) + 0.5;
                    ctx.beginPath();
                    ctx.moveTo(0, midY);
                    ctx.lineTo(w, midY);
                    ctx.stroke();

                    function drawTrace(pts, col, lineWidth, fillAlpha) {
                        if (!pts || pts.length < 2) return;
                        var count = pts.length;
                        var stepX = w / (count - 1);

                        ctx.beginPath();
                        ctx.moveTo(0, h);
                        for (var i = 0; i < count; i++) {
                            var val = Math.max(0, Math.min(100, pts[i] || 0));
                            ctx.lineTo(i * stepX, h - (val / 100.0) * (h - 4) - 2);
                        }
                        ctx.lineTo(w, h);
                        ctx.closePath();
                        ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, fillAlpha);
                        ctx.fill();

                        ctx.beginPath();
                        var lastX = 0;
                        var lastY = h;
                        for (var j = 0; j < count; j++) {
                            var v = Math.max(0, Math.min(100, pts[j] || 0));
                            var x = j * stepX;
                            var y = h - (v / 100.0) * (h - 4) - 2;
                            if (j === 0) ctx.moveTo(x, y);
                            else ctx.lineTo(x, y);
                            lastX = x;
                            lastY = y;
                        }
                        ctx.strokeStyle = col;
                        ctx.lineWidth = lineWidth;
                        ctx.lineJoin = "round";
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.arc(lastX - 1.5, lastY, 2, 0, Math.PI * 2);
                        ctx.fillStyle = col;
                        ctx.fill();
                    }

                    drawTrace(sysRoot.ramHistory, ramCol, 1.3, 0.10);
                    drawTrace(sysRoot.cpuHistory, cpuCol, 1.7, 0.16);
                }
            }

            // Вкладка 1: Top-3 процесса по RAM
            RowLayout {
                anchors.fill: parent
                visible: sysRoot.scopeTab === 1
                spacing: 6

                Repeater {
                    model: sysRoot.topRamProcs
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 3
                        color: Qt.rgba(1, 1, 1, 0.04)

                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            width: parent.width - 8
                            Text {
                                text: modelData.name
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: index === 0
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                            }
                            Text {
                                text: modelData.mem
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: index === 0 ? "#38BDF8" : Theme.accentPrimary
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }
                }

                Text {
                    visible: sysRoot.topRamProcs.length === 0
                    text: "SCANNING PROCESSES..."
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textSecondary
                    Layout.alignment: Qt.AlignCenter
                }
            }

            // Вкладка 2: Диски / и /home
            RowLayout {
                anchors.fill: parent
                visible: sysRoot.scopeTab === 2
                spacing: 8

                Text {
                    text: "DISK USED " + SystemState.diskPercent + "%"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: SystemState.diskPercent >= 90 ? "#F43F5E" : Theme.textPrimary
                }
                Text {
                    text: "·"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textSecondary
                }
                Text {
                    text: "/ FREE " + sysRoot.rootSpace
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.accentPrimary
                }
                Text {
                    text: "·"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textSecondary
                }
                Text {
                    text: "/home FREE " + sysRoot.homeSpace
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: "#38BDF8"
                }
                Item { Layout.fillWidth: true }
            }

            // Вкладка 3: Здоровье АКБ и циклы
            RowLayout {
                anchors.fill: parent
                visible: sysRoot.scopeTab === 3
                spacing: 8

                Text {
                    text: "CAPACITY " + (sysRoot.batHealthPct >= 0 ? (sysRoot.batHealthPct + "%") : "N/A")
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: sysRoot.batHealthPct >= 80 ? "#22C55E" : "#F59E0B"
                }
                Text {
                    text: "·"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textSecondary
                }
                Text {
                    text: (sysRoot.isCharging ? "CHG ETA " : "LEFT ") + sysRoot.batTimeLeft
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textPrimary
                }
                Text {
                    text: "·"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textSecondary
                }
                Text {
                    text: "DRAW " + sysRoot.powerWattsText
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: sysRoot.isCharging ? "#22C55E" : "#38BDF8"
                }
                Item { Layout.fillWidth: true }
            }
        }
    }
}
