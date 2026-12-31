pragma ComponentBehavior: Bound
// =========================================================================
// [UI] CAVERN STAGE — Underground Dungeon Backdrop, 4 Hardware HUD Cards &
// Interactive Top-5 Monster Actors matching Cavern Bestiary HTML/screenshot.
// =========================================================================
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: stageRoot
    required property var host

    Layout.fillWidth: true
    Layout.preferredHeight: 258
    Layout.leftMargin: 10
    Layout.rightMargin: 10
    Layout.topMargin: 8
    color: "#110e17"
    border.width: 2
    border.color: "#0a080d"
    clip: true

    // Inner stone rim
    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        color: "transparent"
        border.width: 2
        border.color: "#362f42"
        z: 10
    }

    // Static pixel-art cavern backdrop (repaints only on resize)
    Canvas {
        id: cavernBgCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            if (!ctx) return;
            ctx.imageSmoothingEnabled = false;
            ctx.clearRect(0, 0, width, height);

            const sx = width / 1180.0;
            const sy = height / 258.0;

            function poly(pts, color) {
                ctx.fillStyle = color;
                ctx.beginPath();
                ctx.moveTo(pts[0][0] * sx, pts[0][1] * sy);
                for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0] * sx, pts[i][1] * sy);
                ctx.closePath();
                ctx.fill();
            }
            function rect(x, y, w, h, color) {
                ctx.fillStyle = color;
                ctx.fillRect(x * sx, y * sy, w * sx, h * sy);
            }

            // Deep cave wall & floor tiers
            rect(0, 0, 1180, 258, "#13101a");
            rect(0, 185, 1180, 73, "#1b1724");
            rect(0, 218, 1180, 40, "#241e2e");

            // Distant cavern ceiling arches / stalactites
            poly([[0,0],[140,0],[90,90],[40,45],[0,120]], "#1d1826");
            poly([[220,0],[310,0],[265,68]], "#1b1624");
            poly([[520,0],[640,0],[595,58],[550,30]], "#1a1623");
            poly([[880,0],[980,0],[930,72]], "#1c1726");
            poly([[1040,0],[1180,0],[1180,130],[1110,60]], "#1e1928");

            // Corner stalagmites
            poly([[0,258],[0,145],[55,190],[95,258]], "#221d2b");
            poly([[1095,258],[1135,175],[1180,140],[1180,258]], "#221d2b");

            // Glowing crystals (blue left, green right)
            poly([[48,225],[58,186],[70,225]], "#4fa4d8");
            poly([[66,225],[76,198],[84,225]], "#82c9f5");
            poly([[1102,228],[1114,184],[1126,228]], "#5ca354");
            poly([[1122,228],[1132,196],[1140,228]], "#8ed984");

            // Wall torches + warm halos
            function drawTorch(tx) {
                const cx = (tx + 3) * sx;
                const cy = 122 * sy;
                const rad = 42 * sx;
                const g = ctx.createRadialGradient(cx, cy, 2, cx, cy, rad);
                g.addColorStop(0.0, "rgba(232, 107, 44, 0.22)");
                g.addColorStop(0.5, "rgba(232, 107, 44, 0.08)");
                g.addColorStop(1.0, "rgba(232, 107, 44, 0.0)");
                ctx.fillStyle = g;
                ctx.fillRect(cx - rad, cy - rad, rad * 2, rad * 2);

                rect(tx, 128, 6, 22, "#634224");
                rect(tx - 2, 116, 10, 12, "#e86b2c");
                rect(tx, 112, 6, 8, "#ffdf70");
            }
            drawTorch(190);
            drawTorch(984);

            // Underground ember & crystal floor cracks
            ctx.fillStyle = "rgba(232, 107, 44, 0.65)";
            ctx.fillRect(260 * sx, 242 * sy, 90 * sx, 4 * sy);
            ctx.fillStyle = "rgba(79, 164, 216, 0.55)";
            ctx.fillRect(740 * sx, 245 * sy, 120 * sx, 3 * sy);
        }
    }

    // Top 4 Overlaid Hardware Telemetry HUD Cards
    GridLayout {
        id: hudStrip
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 10
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        columns: 4
        columnSpacing: 8
        rowSpacing: 8
        z: 6

        HudCard {
            label: "CPU FURNACE"
            valText: stageRoot.host.cpuUsageSafe + "% · " + stageRoot.host.cpuTempSafe + "°C"
            valColor: "#f0b64d"
            barPct: stageRoot.host.cpuUsageSafe
            barColor: "#e86b2c"
            subLeft: stageRoot.host.cpuModelShort + " · " + stageRoot.host.cpuCores + "C"
            subRight: stageRoot.host.cpuFreqGhz
        }

        HudCard {
            label: "GPU CRYSTAL"
            valText: (stageRoot.host.gpuBusyPct >= 0 ? (stageRoot.host.gpuBusyPct + "%") : "--%") + " · " + (stageRoot.host.igpuTemp >= 0 ? stageRoot.host.igpuTemp : "--") + "°C"
            valColor: "#4fa4d8"
            barPct: stageRoot.host.gpuBusyPct >= 0 ? stageRoot.host.gpuBusyPct : 0
            barColor: "#4fa4d8"
            subLeft: "VRAM " + stageRoot.host.vramUsedGb.toFixed(1) + " / " + stageRoot.host.vramTotalGb.toFixed(1) + "G"
            subRight: stageRoot.host.gpuPowerWatts
        }

        HudCard {
            label: "RAM VAULT"
            valText: stageRoot.host.ramUsedGbSafe.toFixed(1) + " / " + stageRoot.host.ramTotalGbSafe.toFixed(0) + "G"
            valColor: "#5ca354"
            barPct: stageRoot.host.ramPercentSafe
            barColor: "#5ca354"
            subLeft: stageRoot.host.ramPercentSafe + "% OCCUPIED"
            subRight: "ZRAM " + stageRoot.host.zramUsed
        }

        HudCard {
            label: "TUNNEL I/O"
            valText: "↓" + stageRoot.host.netRxRate
            valColor: "#f0e3c8"
            barPct: stageRoot.host.ioBarPct
            barColor: "#f0b64d"
            subLeft: "↑ " + stageRoot.host.netTxRate
            subRight: "NVME " + stageRoot.host.diskReadRate
        }
    }

    // Interactive Top-5 Monster Actors standing in the cavern
    Row {
        id: monstersRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        anchors.leftMargin: 44
        anchors.rightMargin: 44
        z: 6

        readonly property var topFive: stageRoot.host.creatures.slice(0, 5)
        readonly property real slotW: topFive.length > 0 ? (width / topFive.length) : width

        Repeater {
            model: monstersRow.topFive
            delegate: Item {
                id: actorSlot
                required property var modelData
                width: monstersRow.slotW
                height: 112

                readonly property bool isSel: modelData.pid === stageRoot.host.selectedPid
                readonly property int threatPct: Math.min(100, Math.max(8, Math.round((modelData.cpu * 2.2) + (modelData.ramPct * 4.5))))

                Rectangle {
                    id: actorCard
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: actorMa.containsMouse ? 4 : 0
                    width: Math.max(108, tagTxt.implicitWidth + 28)
                    height: actorCol.implicitHeight + 12
                    color: actorSlot.isSel ? "#22F0B64D" : "transparent"
                    border.width: actorSlot.isSel ? 2 : 0
                    border.color: "#f0b64d"

                    Behavior on anchors.bottomMargin { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

                    Column {
                        id: actorCol
                        anchors.centerIn: parent
                        spacing: 5

                        // Threat HP bar
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 68
                            height: 6
                            color: "#0a080d"
                            border.width: 1
                            border.color: "#3c344a"
                            Rectangle {
                                x: 1
                                y: 1
                                height: 4
                                width: Math.max(2, Math.round(66 * actorSlot.threatPct / 100.0))
                                color: actorSlot.modelData.color
                            }
                        }

                        // Pixel-art monster sprite
                        CavernSprite_UI {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 48
                            height: 48
                            spriteType: actorSlot.modelData.sprite
                        }

                        // Monster name tag
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: tagTxt.implicitWidth + 12
                            height: 18
                            color: "#EB0E0C12"
                            border.width: 1
                            border.color: actorSlot.isSel ? "#f0b64d" : "#362f42"

                            Text {
                                id: tagTxt
                                anchors.centerIn: parent
                                text: actorSlot.modelData.monster
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                color: actorSlot.isSel ? "#f0b64d" : "#f0e3c8"
                                font.family: stageRoot.host.fontMono
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }
                    }

                    MouseArea {
                        id: actorMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: stageRoot.host.selectPid(actorSlot.modelData.pid)
                    }
                }
            }
        }
    }

    component HudCard: Rectangle {
        id: hc
        property string label: ""
        property string valText: ""
        property color valColor: "#f0e3c8"
        property real barPct: 0
        property color barColor: "#f0b64d"
        property string subLeft: ""
        property string subRight: ""

        Layout.fillWidth: true
        Layout.preferredHeight: 62
        color: "#E0120F18"
        border.width: 2
        border.color: "#362f42"

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: hc.label
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#cbb894"
                    font.family: stageRoot.host.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    text: hc.valText
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: hc.valColor
                    font.family: stageRoot.host.fontMono
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 8
                color: "#0a080d"
                border.width: 1
                border.color: "#3c344a"

                Rectangle {
                    x: 1
                    y: 1
                    height: 6
                    width: Math.max(0, Math.round((parent.width - 2) * Math.max(0, Math.min(100, hc.barPct)) / 100.0))
                    color: hc.barColor
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: hc.subLeft
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#9b8fa8"
                    font.family: stageRoot.host.fontMono
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }
                Text {
                    text: hc.subRight
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#9b8fa8"
                    font.family: stageRoot.host.fontMono
                    font.pixelSize: 9
                }
            }
        }
    }
}
