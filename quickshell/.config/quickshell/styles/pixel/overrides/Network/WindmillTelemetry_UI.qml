pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: telRoot

    required property var host

    radius: 6
    color: "#F5E9CE"
    border.width: 2
    border.color: "#4A2E17"

    // Внутренняя декоративная рамка пергамента
    Rectangle {
        anchors.fill: parent
        anchors.margins: 4
        radius: 4
        color: "transparent"
        border.width: 1
        border.color: "#C9B38B"
    }

    readonly property string channelText: {
        const aw = host.activeWifi;
        if (!aw) return "—";
        const band = aw.band ? String(aw.band) : "";
        const ch = aw.channel ? ("CH " + aw.channel) : (aw.freq ? String(aw.freq) : "");
        if (band && ch) return band + " · " + ch;
        return band || ch || "AUTO";
    }

    readonly property string vpnTunnelText: {
        const list = host.vpns;
        if (Array.isArray(list)) {
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].active) {
                    return String(list[i].name || "VPN").toUpperCase() + " (UP)";
                }
            }
        }
        return "NONE (DOWN)";
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // 1. Заголовок + зелёный бейдж LIVE
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: "WINDMILL TELEMETRY"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: host.fDisplay
                font.pixelSize: 12
                font.bold: true
                font.letterSpacing: 0.4
                color: "#3A2311"
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.preferredHeight: 19
                Layout.preferredWidth: Math.ceil(liveTxt.implicitWidth) + 12
                radius: 4
                color: host.activeIface !== "" ? "#6D9C48" : "#9E8B6C"
                border.width: 1
                border.color: host.activeIface !== "" ? "#3B5E22" : "#6E5D43"

                Text {
                    id: liveTxt
                    anchors.centerIn: parent
                    text: host.activeIface !== "" ? "LIVE" : "IDLE"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: host.fMono
                    font.pixelSize: 10
                    font.bold: true
                    color: "#FFFDF5"
                }
            }
        }

        // Разделитель
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#D3BE97"
        }

        // 2. Карточка RX / TX скоростей
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            radius: 5
            color: "#EFE0BE"
            border.width: 1
            border.color: "#C4AC82"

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
                        text: "RX ↓"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 12
                        font.bold: true
                        color: "#578C38"
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: host.fmtRate(host.rxBps)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 12
                        font.bold: true
                        color: "#4B7F2E"
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "TX ↑"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 12
                        font.bold: true
                        color: "#C76D24"
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: host.fmtRate(host.txBps)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 12
                        font.bold: true
                        color: "#C76D24"
                    }
                }
            }
        }

        // 3. Тёмный график-сетка RX / TX
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 112
            radius: 5
            color: "#26221C"
            border.width: 2
            border.color: "#4E3A26"

            Canvas {
                id: telSpark
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                anchors.topMargin: 6
                anchors.bottomMargin: 22
                antialiasing: true
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                Connections {
                    target: telRoot.host
                    function onSparkUpdated(): void {
                        if (telSpark.visible) telSpark.requestPaint();
                    }
                }

                onPaint: {
                    if (width <= 0 || height <= 0) return;
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    // Сетка
                    ctx.strokeStyle = "#3A332A";
                    ctx.lineWidth = 1;
                    for (let r = 1; r <= 3; r++) {
                        const gy = Math.round((height / 4) * r) + 0.5;
                        ctx.beginPath();
                        ctx.moveTo(0, gy);
                        ctx.lineTo(width, gy);
                        ctx.stroke();
                    }
                    for (let c = 1; c <= 5; c++) {
                        const gx = Math.round((width / 6) * c) + 0.5;
                        ctx.beginPath();
                        ctx.moveTo(gx, 0);
                        ctx.lineTo(gx, height);
                        ctx.stroke();
                    }

                    const rH = telRoot.host.rxHist;
                    const tH = telRoot.host.txHist;
                    if (!Array.isArray(rH) || rH.length < 2) return;

                    const maxV = Math.max(1024, telRoot.host._histMaxV);
                    const stepX = width / Math.max(1, rH.length - 1);
                    const usableH = height - 6;

                    function drawSeries(arr, strokeCol, fillCol) {
                        ctx.beginPath();
                        for (let i = 0; i < arr.length; i++) {
                            const x = i * stepX;
                            const y = height - 3 - (arr[i] / maxV) * usableH;
                            if (i === 0) ctx.moveTo(x, y);
                            else ctx.lineTo(x, y);
                        }
                        ctx.strokeStyle = strokeCol;
                        ctx.lineWidth = 2;
                        ctx.stroke();

                        ctx.lineTo(width, height);
                        ctx.lineTo(0, height);
                        ctx.closePath();
                        ctx.fillStyle = fillCol;
                        ctx.fill();
                    }

                    drawSeries(rH, "#72B84C", "rgba(114, 184, 76, 0.16)");
                    drawSeries(tH, "#E39138", "rgba(227, 145, 56, 0.14)");
                }
            }

            // Легенда внизу графика
            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                anchors.bottomMargin: 4

                Row {
                    spacing: 4
                    Rectangle { width: 6; height: 6; anchors.verticalCenter: parent.verticalCenter; color: "#72B84C" }
                    Text {
                        text: "RX DOWN"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 9
                        font.bold: true
                        color: "#72B84C"
                    }
                }
                Item { Layout.fillWidth: true }
                Row {
                    spacing: 4
                    Rectangle { width: 6; height: 6; anchors.verticalCenter: parent.verticalCenter; color: "#E39138" }
                    Text {
                        text: "TX UP"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 9
                        font.bold: true
                        color: "#E39138"
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // 4. Нижняя таблица IFACE / CHANNEL / VPN TUNNEL
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 88
            radius: 5
            color: "#EFE0BE"
            border.width: 1
            border.color: "#C4AC82"

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                Repeater {
                    model: [
                        { k: "IFACE",      v: host.activeIface !== "" ? host.activeIface.toUpperCase() : "OFFLINE" },
                        { k: "CHANNEL",    v: telRoot.channelText },
                        { k: "VPN TUNNEL", v: telRoot.vpnTunnelText }
                    ]
                    delegate: Item {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            visible: index > 0
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: "#D3BE97"
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            spacing: 6

                            Text {
                                text: modelData.k
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: host.fMono
                                font.pixelSize: 10
                                color: "#6F5739"
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: modelData.v
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: host.fMono
                                font.pixelSize: 10
                                font.bold: true
                                color: "#2F1C0E"
                                elide: Text.ElideRight
                                Layout.maximumWidth: 135
                            }
                        }
                    }
                }
            }
        }
    }
}