pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: telRoot

    required property var host

    property bool mirrorMode: true
    property var rxPeaks: []
    property var txPeaks: []
    property int _prevHistLen: 0
    property real _lastSampleMs: 0

    radius: 0
    color: "#F5E9CE"
    border.width: 2
    border.color: "#4A2E17"

    // Внутренняя декоративная пиксельная рамка пергамента
    Rectangle {
        anchors.fill: parent
        anchors.margins: 4
        radius: 0
        color: "transparent"
        border.width: 1
        border.color: "#C9B38B"
    }

    // Угловые пиксельные точки-заклёпки
    Rectangle { x: 4; y: 4; width: 2; height: 2; color: "#8B5A2B" }
    Rectangle { x: parent.width - 6; y: 4; width: 2; height: 2; color: "#8B5A2B" }
    Rectangle { x: 4; y: parent.height - 6; width: 2; height: 2; color: "#8B5A2B" }
    Rectangle { x: parent.width - 6; y: parent.height - 6; width: 2; height: 2; color: "#8B5A2B" }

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

    function syncPeaks(): void {
        const rH = telRoot.host.rxHist;
        const tH = telRoot.host.txHist;
        if (!Array.isArray(rH) || !Array.isArray(tH)) return;
        const n = rH.length;
        const sampleMs = Number(telRoot.host.prevSampleMs || 0);

        // Сброс пиков при смене интерфейса или очистке истории
        if (n < telRoot._prevHistLen || n === 0) {
            telRoot.rxPeaks = [];
            telRoot.txPeaks = [];
            telRoot._prevHistLen = n;
            telRoot._lastSampleMs = sampleMs;
            return;
        }

        let rp = telRoot.rxPeaks.slice();
        let tp = telRoot.txPeaks.slice();

        // Когда история заполнена (24 точки), новый сэмпл сдвигает массив влево
        if (n === telRoot._prevHistLen && sampleMs !== telRoot._lastSampleMs && n > 0) {
            if (rp.length >= n) rp.shift();
            if (tp.length >= n) tp.shift();
        }

        while (rp.length < n) rp.push(0);
        while (tp.length < n) tp.push(0);

        for (let i = 0; i < n; i++) {
            const rv = Number(rH[i]) || 0;
            const tv = Number(tH[i]) || 0;
            if (rv > rp[i]) rp[i] = rv;
            if (tv > tp[i]) tp[i] = tv;
        }

        telRoot.rxPeaks = rp;
        telRoot.txPeaks = tp;
        telRoot._prevHistLen = n;
        telRoot._lastSampleMs = sampleMs;
    }

    Timer {
        id: peakDecayTimer
        interval: 140
        repeat: true
        running: telRoot.visible && Boolean(telRoot.host && telRoot.host.overlayVisible) && telRoot.rxPeaks.length > 0
        onTriggered: {
            const rH = telRoot.host.rxHist;
            const tH = telRoot.host.txHist;
            if (!Array.isArray(rH) || !Array.isArray(tH)) return;

            const maxV = Math.max(1024, Number(telRoot.host._histMaxV || 1024));
            const snapZero = maxV * 0.015;
            let rp = telRoot.rxPeaks.slice();
            let tp = telRoot.txPeaks.slice();
            let changed = false;

            for (let i = 0; i < rp.length; i++) {
                const rv = (i < rH.length) ? (Number(rH[i]) || 0) : 0;
                if (rp[i] > rv) {
                    let nv = Math.max(rv, rp[i] * 0.90);
                    if (rv === 0 && nv < snapZero) nv = 0;
                    if (nv !== rp[i]) { rp[i] = nv; changed = true; }
                }
            }
            for (let i = 0; i < tp.length; i++) {
                const tv = (i < tH.length) ? (Number(tH[i]) || 0) : 0;
                if (tp[i] > tv) {
                    let nv = Math.max(tv, tp[i] * 0.90);
                    if (tv === 0 && nv < snapZero) nv = 0;
                    if (nv !== tp[i]) { tp[i] = nv; changed = true; }
                }
            }

            if (changed) {
                telRoot.rxPeaks = rp;
                telRoot.txPeaks = tp;
                if (telSpark.visible) telSpark.requestPaint();
            }
        }
    }

    Component.onCompleted: {
        syncPeaks();
        if (telSpark.visible) telSpark.requestPaint();
    }

    Component.onDestruction: {
        peakDecayTimer.stop();
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // 1. Заголовок + пиксельный бейдж LIVE
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: "WINDMILL TELEMETRY"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: host.fDisplay
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 0.4
                color: "#3A2311"
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.preferredHeight: 21
                Layout.preferredWidth: Math.ceil(liveTxt.implicitWidth) + 14
                radius: 0
                color: host.activeIface !== "" ? "#6D9C48" : "#9E8B6C"
                border.width: 2
                border.color: host.activeIface !== "" ? "#32521C" : "#5A4B35"

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 2; height: 2
                    color: host.activeIface !== "" ? "#9CD06E" : "#BFB095"
                }

                Text {
                    id: liveTxt
                    anchors.centerIn: parent
                    text: host.activeIface !== "" ? "LIVE" : "IDLE"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: host.fMono
                    font.pixelSize: 9
                    font.bold: true
                    color: "#FFFDF5"
                }
            }
        }

        // Пиксельный желобок-разделитель
        Column {
            Layout.fillWidth: true
            spacing: 0
            Rectangle { width: parent.width; height: 1; color: "#BFA67B" }
            Rectangle { width: parent.width; height: 1; color: "#FFF8E6" }
        }

        // 2. Карточка RX / TX скоростей с мини пиксель-индикатором
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            radius: 0
            color: "#EFE0BE"
            border.width: 2
            border.color: "#4A2E17"

            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 2; height: 2; color: "#FBF2DE"
            }
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.margins: 2; height: 2; color: "#C9B38B"
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                anchors.topMargin: 7
                anchors.bottomMargin: 7
                spacing: 5

                // RX row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle { width: 6; height: 6; color: "#6D9C48"; border.width: 1; border.color: "#2E4A1B" }
                    Text {
                        text: "RX"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 11
                        font.bold: true
                        color: "#4B7F2E"
                    }

                    Row {
                        id: rxBarsRow
                        spacing: 2
                        readonly property real mx: Math.max(1024, Number(host._histMaxV || 1024))
                        readonly property int lit: host.rxBps > 0 ? Math.max(1, Math.min(8, Math.round((host.rxBps / mx) * 8))) : 0
                        Repeater {
                            model: 8
                            delegate: Rectangle {
                                required property int index
                                width: 4
                                height: 8
                                color: index < rxBarsRow.lit
                                       ? (index >= 6 ? "#D8C84A" : (index >= 3 ? "#72B84C" : "#4E8232"))
                                       : "#D5C39F"
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                    Text {
                        text: host.fmtRate(host.rxBps)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 11
                        font.bold: true
                        color: "#3F6E24"
                    }
                }

                // TX row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle { width: 6; height: 6; color: "#DC822C"; border.width: 1; border.color: "#693510" }
                    Text {
                        text: "TX"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 11
                        font.bold: true
                        color: "#B85E1B"
                    }

                    Row {
                        id: txBarsRow
                        spacing: 2
                        readonly property real mx: Math.max(1024, Number(host._histMaxV || 1024))
                        readonly property int lit: host.txBps > 0 ? Math.max(1, Math.min(8, Math.round((host.txBps / mx) * 8))) : 0
                        Repeater {
                            model: 8
                            delegate: Rectangle {
                                required property int index
                                width: 4
                                height: 8
                                color: index < txBarsRow.lit
                                       ? (index >= 6 ? "#F5D06A" : (index >= 3 ? "#DC822C" : "#A34E1D"))
                                       : "#D5C39F"
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                    Text {
                        text: host.fmtRate(host.txBps)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 11
                        font.bold: true
                        color: "#B85E1B"
                    }
                }
            }
        }

        // 3. Пиксельный cava-визуалайзер RX / TX (клик переключает MIRR / BARS)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 164
            radius: 0
            color: "#1E1A15"
            border.width: 2
            border.color: "#3A2210"

            // Вдавленная пиксельная рамка экрана
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 2; height: 2; color: "#120F0C"
            }
            Rectangle {
                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                anchors.margins: 2; width: 2; color: "#120F0C"
            }
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.margins: 2; height: 2; color: "#3A3227"
            }

            Canvas {
                id: telSpark
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                anchors.topMargin: 8
                anchors.bottomMargin: 26
                antialiasing: false
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                Connections {
                    target: telRoot.host
                    function onSparkUpdated(): void {
                        telRoot.syncPeaks();
                        if (telSpark.visible) telSpark.requestPaint();
                    }
                }

                onPaint: {
                    if (width <= 0 || height <= 0) return;
                    const ctx = getContext("2d");
                    const w = Math.floor(width);
                    const h = Math.floor(height);
                    ctx.clearRect(0, 0, w, h);

                    const cols = 24;
                    const segH = 4;
                    const gapY = 2;
                    const stepY = segH + gapY;

                    const rH = Array.isArray(telRoot.host.rxHist) ? telRoot.host.rxHist : [];
                    const tH = Array.isArray(telRoot.host.txHist) ? telRoot.host.txHist : [];
                    const rp = Array.isArray(telRoot.rxPeaks) ? telRoot.rxPeaks : [];
                    const tp = Array.isArray(telRoot.txPeaks) ? telRoot.txPeaks : [];
                    const n = rH.length;
                    const offset = cols - n;
                    const maxV = Math.max(1024, Number(telRoot.host._histMaxV || 1024));

                    function rxColor(r: int, maxR: int): string {
                        const t = maxR > 1 ? (r / (maxR - 1)) : 0;
                        if (t >= 0.85) return "#ECD860";
                        if (t >= 0.62) return "#A5DC5A";
                        if (t >= 0.32) return "#72B84C";
                        return "#4E8232";
                    }

                    function txColor(r: int, maxR: int): string {
                        const t = maxR > 1 ? (r / (maxR - 1)) : 0;
                        if (t >= 0.85) return "#FBE082";
                        if (t >= 0.62) return "#F0AD42";
                        if (t >= 0.32) return "#DC822C";
                        return "#A34E1D";
                    }

                    function drawBrick(x: int, y: int, bw: int, col: string): void {
                        ctx.fillStyle = col;
                        ctx.fillRect(x, y, bw, segH);
                        ctx.fillStyle = "rgba(255, 255, 255, 0.22)";
                        ctx.fillRect(x, y, bw, 1);
                    }

                    function valToRows(val: real, maxRows: int): int {
                        if (val <= 0) return 0;
                        return Math.max(1, Math.min(maxRows, Math.round((val / maxV) * maxRows)));
                    }

                    if (telRoot.mirrorMode) {
                        // РЕЖИМ 1: Зеркальный пиксельный cava (RX вверх ↑ / TX вниз ↓)
                        let gapX = 2;
                        let barW = Math.floor((w - (cols - 1) * gapX) / cols);
                        if (barW < 2) {
                            gapX = 1;
                            barW = Math.max(2, Math.floor((w - (cols - 1) * gapX) / cols));
                        }
                        const totalW = cols * barW + (cols - 1) * gapX;
                        const ox = Math.floor((w - totalW) / 2);

                        const axisY = Math.floor(h / 2) - 1;
                        const halfAvail = Math.min(axisY - 2, h - (axisY + 4));
                        const rowsHalf = Math.max(4, Math.floor((halfAvail + gapY) / stepY));

                        // Центральная пиксельная ось
                        ctx.fillStyle = "#3E352A";
                        ctx.fillRect(ox, axisY, totalW, 2);

                        for (let c = 0; c < cols; c++) {
                            const bx = ox + c * (barW + gapX);
                            const si = c - offset;

                            const rv = (si >= 0 && si < n) ? (Number(rH[si]) || 0) : 0;
                            const tv = (si >= 0 && si < n) ? (Number(tH[si]) || 0) : 0;
                            const rpk = (si >= 0 && si < rp.length) ? (Number(rp[si]) || 0) : 0;
                            const tpk = (si >= 0 && si < tp.length) ? (Number(tp[si]) || 0) : 0;

                            const rLit = valToRows(rv, rowsHalf);
                            const tLit = valToRows(tv, rowsHalf);
                            const rCap = valToRows(rpk, rowsHalf);
                            const tCap = valToRows(tpk, rowsHalf);

                            // Точка-маркер на оси под каждый столбик
                            ctx.fillStyle = (rLit > 0 || tLit > 0) ? "#6F5F4A" : "#4A3F32";
                            ctx.fillRect(bx, axisY, barW, 2);

                            // Верхняя половина: RX ↑
                            for (let r = 0; r < rowsHalf; r++) {
                                const ry = (axisY - 2) - (r + 1) * segH - r * gapY;
                                if (r < rLit) {
                                    drawBrick(bx, ry, barW, rxColor(r, rowsHalf));
                                } else {
                                    ctx.fillStyle = "#29231C";
                                    ctx.fillRect(bx, ry, barW, segH);
                                }
                            }
                            if (rCap > rLit && rCap >= 1) {
                                const r = rCap - 1;
                                const ry = (axisY - 2) - (r + 1) * segH - r * gapY;
                                ctx.fillStyle = "#E8FFD0";
                                ctx.fillRect(bx, ry + segH - 2, barW, 2);
                            }

                            // Нижняя половина: TX ↓
                            for (let r = 0; r < rowsHalf; r++) {
                                const ry = (axisY + 4) + r * stepY;
                                if (r < tLit) {
                                    drawBrick(bx, ry, barW, txColor(r, rowsHalf));
                                } else {
                                    ctx.fillStyle = "#29231C";
                                    ctx.fillRect(bx, ry, barW, segH);
                                }
                            }
                            if (tCap > tLit && tCap >= 1) {
                                const r = tCap - 1;
                                const ry = (axisY + 4) + r * stepY;
                                ctx.fillStyle = "#FFF2BF";
                                ctx.fillRect(bx, ry, barW, 2);
                            }
                        }
                    } else {
                        // РЕЖИМ 2: Классический нижний cava с парными столбцами [RX][TX]
                        const slotGap = w >= 248 ? 2 : 1;
                        const slotW = Math.floor((w - (cols - 1) * slotGap) / cols);
                        const innerGap = slotW >= 8 ? 1 : 0;
                        const subW = Math.max(2, Math.floor((slotW - innerGap) / 2));
                        const actualSlotW = subW * 2 + innerGap;
                        const totalW = cols * actualSlotW + (cols - 1) * slotGap;
                        const ox = Math.floor((w - totalW) / 2);

                        const rowsFull = Math.max(6, Math.floor((h - 2 + gapY) / stepY));

                        for (let c = 0; c < cols; c++) {
                            const sx = ox + c * (actualSlotW + slotGap);
                            const txX = sx + subW + innerGap;
                            const si = c - offset;

                            const rv = (si >= 0 && si < n) ? (Number(rH[si]) || 0) : 0;
                            const tv = (si >= 0 && si < n) ? (Number(tH[si]) || 0) : 0;
                            const rpk = (si >= 0 && si < rp.length) ? (Number(rp[si]) || 0) : 0;
                            const tpk = (si >= 0 && si < tp.length) ? (Number(tp[si]) || 0) : 0;

                            const rLit = valToRows(rv, rowsFull);
                            const tLit = valToRows(tv, rowsFull);
                            const rCap = valToRows(rpk, rowsFull);
                            const tCap = valToRows(tpk, rowsFull);

                            for (let r = 0; r < rowsFull; r++) {
                                const ry = (h - 2) - (r + 1) * segH - r * gapY;

                                if (r < rLit) {
                                    drawBrick(sx, ry, subW, rxColor(r, rowsFull));
                                } else {
                                    ctx.fillStyle = "#29231C";
                                    ctx.fillRect(sx, ry, subW, segH);
                                }

                                if (r < tLit) {
                                    drawBrick(txX, ry, subW, txColor(r, rowsFull));
                                } else {
                                    ctx.fillStyle = "#29231C";
                                    ctx.fillRect(txX, ry, subW, segH);
                                }
                            }

                            if (rCap > rLit && rCap >= 1) {
                                const ry = (h - 2) - rCap * segH - (rCap - 1) * gapY;
                                ctx.fillStyle = "#E8FFD0";
                                ctx.fillRect(sx, ry + segH - 2, subW, 2);
                            }
                            if (tCap > tLit && tCap >= 1) {
                                const ry = (h - 2) - tCap * segH - (tCap - 1) * gapY;
                                ctx.fillStyle = "#FFF2BF";
                                ctx.fillRect(txX, ry + segH - 2, subW, 2);
                            }
                        }

                        // Пиксельная линия основания
                        ctx.fillStyle = "#3E352A";
                        ctx.fillRect(ox, h - 1, totalW, 1);
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                anchors.bottomMargin: 24
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    telRoot.mirrorMode = !telRoot.mirrorMode;
                    telSpark.requestPaint();
                }
            }

            // Разделитель над легендой
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.leftMargin: 4; anchors.rightMargin: 4; anchors.bottomMargin: 22
                height: 1; color: "#322B22"
            }

            // Легенда + переключатель режима MIRR / BARS
            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 8
                anchors.rightMargin: 6
                anchors.bottomMargin: 4
                spacing: 8

                Row {
                    spacing: 4
                    Rectangle { width: 6; height: 6; anchors.verticalCenter: parent.verticalCenter; color: "#72B84C" }
                    Text {
                        text: telRoot.mirrorMode ? "RX ↑" : "RX"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 9
                        font.bold: true
                        color: "#72B84C"
                    }
                }

                Row {
                    spacing: 4
                    Rectangle { width: 6; height: 6; anchors.verticalCenter: parent.verticalCenter; color: "#E39138" }
                    Text {
                        text: telRoot.mirrorMode ? "TX ↓" : "TX"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 9
                        font.bold: true
                        color: "#E39138"
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredHeight: 15
                    Layout.preferredWidth: Math.ceil(modeLbl.implicitWidth) + 8
                    radius: 0
                    color: modeMa.containsMouse ? "#3E352A" : "#2D2720"
                    border.width: 1
                    border.color: "#574939"

                    Text {
                        id: modeLbl
                        anchors.centerIn: parent
                        text: telRoot.mirrorMode ? "MIRR" : "BARS"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: host.fMono
                        font.pixelSize: 8
                        font.bold: true
                        color: "#E6CFA0"
                    }

                    MouseArea {
                        id: modeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            telRoot.mirrorMode = !telRoot.mirrorMode;
                            telSpark.requestPaint();
                        }
                    }
                }
            }
        }

        // 4. Нижняя таблица IFACE / CHANNEL / VPN TUNNEL
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 90
            radius: 0
            color: "#EFE0BE"
            border.width: 2
            border.color: "#4A2E17"

            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 2; height: 2; color: "#FBF2DE"
            }
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.margins: 2; height: 2; color: "#C9B38B"
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 2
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

                        Column {
                            visible: index > 0
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            spacing: 0
                            Rectangle { width: parent.width; height: 1; color: "#C4AC82" }
                            Rectangle { width: parent.width; height: 1; color: "#FBF2DE" }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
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
                                Layout.maximumWidth: Math.max(120, telRoot.width - 115)
                            }
                        }
                    }
                }
            }
        }
    }
}