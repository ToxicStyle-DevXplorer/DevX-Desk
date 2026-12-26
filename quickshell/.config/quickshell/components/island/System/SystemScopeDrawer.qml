pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../services"

Rectangle {
    id: scopeRoot
    required property var sysRoot
    readonly property var sty: sysRoot.sty
    readonly property var scopeTabs: ["WAVE", "PROCS", "DISKS", "POWER"]

    radius: scopeRoot.sty.rad(4)
    color: scopeRoot.sty.card
    border.width: 1
    border.color: scopeRoot.sty.border
    clip: true

    WheelHandler {
        onWheel: (event) => {
            let dir = event.angleDelta.y > 0 ? -1 : 1;
            scopeRoot.sysRoot.scopeTab = (scopeRoot.sysRoot.scopeTab + dir + 4) % 4;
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
                model: scopeRoot.scopeTabs
                delegate: Rectangle {
                    id: tabChip
                    required property string modelData
                    required property int index
                    readonly property bool selected: scopeRoot.sysRoot.scopeTab === tabChip.index

                    radius: 2
                    Layout.preferredWidth: tabTxt.implicitWidth + 8
                    Layout.preferredHeight: 14
                    color: tabChip.selected ? Qt.alpha(scopeRoot.sty.accent, 0.22) : "transparent"
                    border.width: tabChip.selected ? 1 : 0
                    border.color: Qt.alpha(scopeRoot.sty.accent, 0.45)

                    Text {
                        id: tabTxt
                        anchors.centerIn: parent
                        text: tabChip.modelData
                        textFormat: Text.PlainText
                        font.family: scopeRoot.sty.fontMono
                        font.pixelSize: 8
                        font.bold: tabChip.selected
                        color: tabChip.selected ? scopeRoot.sty.accent : scopeRoot.sty.textDim
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: scopeRoot.sysRoot.scopeTab = tabChip.index
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: scopeRoot.sysRoot.scopeTab === 0
                text: scopeRoot.sysRoot.cpuFreqGhz + " · ZRAM " + scopeRoot.sysRoot.zramText
                textFormat: Text.PlainText
                font.family: scopeRoot.sty.fontMono
                font.pixelSize: 8
                color: scopeRoot.sty.textDim
            }

            Text {
                visible: scopeRoot.sysRoot.scopeTab === 1
                text: "TOP-3 RAM"
                textFormat: Text.PlainText
                font.family: scopeRoot.sty.fontMono
                font.pixelSize: 8
                color: scopeRoot.sty.info
            }

            Text {
                visible: scopeRoot.sysRoot.scopeTab === 2
                text: "R:" + scopeRoot.sysRoot.diskReadRate + " W:" + scopeRoot.sysRoot.diskWriteRate + (scopeRoot.sysRoot.nvmeTemp >= 0 ? (" · NVMe " + scopeRoot.sysRoot.nvmeTemp + "°") : "")
                textFormat: Text.PlainText
                font.family: scopeRoot.sty.fontMono
                font.pixelSize: 8
                color: scopeRoot.sty.textDim
            }

            Text {
                visible: scopeRoot.sysRoot.scopeTab === 3
                text: "HEALTH " + (scopeRoot.sysRoot.batHealthPct >= 0 ? (scopeRoot.sysRoot.batHealthPct + "%") : "N/A") + (scopeRoot.sysRoot.batCycles >= 0 ? (" · " + scopeRoot.sysRoot.batCycles + " CYC") : "")
                textFormat: Text.PlainText
                font.family: scopeRoot.sty.fontMono
                font.pixelSize: 8
                color: scopeRoot.sysRoot.batHealthPct >= 80 ? scopeRoot.sty.successSolid : scopeRoot.sty.textDim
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
                visible: scopeRoot.sysRoot.scopeTab === 0
                renderStrategy: Canvas.Cooperative
                antialiasing: true

                readonly property color cpuCol: scopeRoot.sysRoot.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
                readonly property color ramCol: scopeRoot.sty.info

                function _repaintIfVisible() {
                    if (visible && width > 4 && height > 4 && scopeRoot.sysRoot.isCurrentTab && scopeRoot.sysRoot.activeDrawer === "scope") {
                        requestPaint();
                    }
                }

                onWidthChanged: _repaintIfVisible()
                onHeightChanged: _repaintIfVisible()
                onVisibleChanged: _repaintIfVisible()

                Connections {
                    target: scopeRoot.sysRoot
                    function onCpuHistoryChanged() { dualScopeCanvas._repaintIfVisible(); }
                    function onRamHistoryChanged() { dualScopeCanvas._repaintIfVisible(); }
                    function onScopeTabChanged() { dualScopeCanvas._repaintIfVisible(); }
                    function onActiveDrawerChanged() { dualScopeCanvas._repaintIfVisible(); }
                    function onIsCurrentTabChanged() { dualScopeCanvas._repaintIfVisible(); }
                }

                onPaint: {
                    var w = width;
                    var h = height;
                    if (w <= 4 || h <= 4) return;
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, w, h);

                    ctx.strokeStyle = scopeRoot.sty.borderSubtle;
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
                        for (let i = 0; i < count; i++) {
                            let val = Math.max(0, Math.min(100, pts[i] || 0));
                            ctx.lineTo(i * stepX, h - (val / 100.0) * (h - 4) - 2);
                        }
                        ctx.lineTo(w, h);
                        ctx.closePath();
                        ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, fillAlpha);
                        ctx.fill();

                        ctx.beginPath();
                        let lastX = 0;
                        let lastY = h;
                        for (let j = 0; j < count; j++) {
                            let v = Math.max(0, Math.min(100, pts[j] || 0));
                            let x = j * stepX;
                            let y = h - (v / 100.0) * (h - 4) - 2;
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

                    drawTrace(scopeRoot.sysRoot.ramHistory, ramCol, 1.3, 0.10);
                    drawTrace(scopeRoot.sysRoot.cpuHistory, cpuCol, 1.7, 0.16);
                }
            }

            // Вкладка 1: Top-3 процесса по RAM
            RowLayout {
                anchors.fill: parent
                visible: scopeRoot.sysRoot.scopeTab === 1
                spacing: 6

                Repeater {
                    model: scopeRoot.sysRoot.topRamProcs
                    delegate: Rectangle {
                        id: procCard
                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 3
                        color: scopeRoot.sty.trackBg

                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            width: parent.width - 8
                            Text {
                                text: procCard.modelData.name || ""
                                textFormat: Text.PlainText
                                font.family: scopeRoot.sty.fontMono
                                font.pixelSize: 9
                                font.bold: procCard.index === 0
                                color: scopeRoot.sty.text
                                elide: Text.ElideRight
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                            }
                            Text {
                                text: procCard.modelData.mem || ""
                                textFormat: Text.PlainText
                                font.family: scopeRoot.sty.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: procCard.index === 0 ? scopeRoot.sty.info : scopeRoot.sty.accent
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }
                }

                Text {
                    visible: scopeRoot.sysRoot.topRamProcs.length === 0
                    text: "SCANNING PROCESSES..."
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    color: scopeRoot.sty.textDim
                    Layout.alignment: Qt.AlignCenter
                }
            }

            // Вкладка 2: Диски / и /home
            RowLayout {
                anchors.fill: parent
                visible: scopeRoot.sysRoot.scopeTab === 2
                spacing: 8

                Text {
                    text: "DISK USED " + SystemState.diskPercent + "%"
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: SystemState.diskPercent >= 90 ? scopeRoot.sty.dangerSolid : scopeRoot.sty.text
                }
                Text {
                    text: "·"
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    color: scopeRoot.sty.textDim
                }
                Text {
                    text: "/ FREE " + scopeRoot.sysRoot.rootSpace
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    color: scopeRoot.sty.accent
                }
                Text {
                    text: "·"
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    color: scopeRoot.sty.textDim
                }
                Text {
                    text: "/home FREE " + scopeRoot.sysRoot.homeSpace
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    color: scopeRoot.sty.info
                }
                Item { Layout.fillWidth: true }
            }

            // Вкладка 3: Здоровье АКБ и циклы
            RowLayout {
                anchors.fill: parent
                visible: scopeRoot.sysRoot.scopeTab === 3
                spacing: 8

                Text {
                    text: "CAPACITY " + (scopeRoot.sysRoot.batHealthPct >= 0 ? (scopeRoot.sysRoot.batHealthPct + "%") : "N/A")
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    font.bold: true
                    color: scopeRoot.sysRoot.batHealthPct >= 80 ? scopeRoot.sty.successSolid : scopeRoot.sty.warningSolid
                }
                Text {
                    text: "·"
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    color: scopeRoot.sty.textDim
                }
                Text {
                    text: (scopeRoot.sysRoot.isCharging ? "CHG ETA " : "LEFT ") + scopeRoot.sysRoot.batTimeLeft
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    color: scopeRoot.sty.text
                }
                Text {
                    text: "·"
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    color: scopeRoot.sty.textDim
                }
                Text {
                    text: "DRAW " + scopeRoot.sysRoot.powerWattsText
                    textFormat: Text.PlainText
                    font.family: scopeRoot.sty.fontMono
                    font.pixelSize: 9
                    color: scopeRoot.sysRoot.isCharging ? scopeRoot.sty.successSolid : scopeRoot.sty.info
                }
                Item { Layout.fillWidth: true }
            }
        }
    }
}
