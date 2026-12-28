// =========================================================================
// [UI] DEVX ACTIVITYPULSE — TAB 3: DAY TIMELINE (00:00-23:59) & HISTORY
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: tlTab
    required property var host
    spacing: 10

    property string searchQuery: ""
    property bool zoom2x: false
    property var selectedBlock: null
    property int hoveredHeatIdx: -1

    readonly property int heatCols: Math.max(52, Math.floor((host.dailyHeatmap ? host.dailyHeatmap.length : 371) / 7))
    readonly property var hoveredHeatCell: (hoveredHeatIdx >= 0 && host.dailyHeatmap && hoveredHeatIdx < host.dailyHeatmap.length)
        ? host.dailyHeatmap[hoveredHeatIdx] : null

    // Compute distinct month labels (Jan..Dec) anchored to the first week column where each month begins
    readonly property var heatmapMonths: {
        const hm = host.dailyHeatmap || [];
        const cols = heatCols;
        const out = [];
        let lastM = "";
        for (let col = 0; col < cols; col++) {
            // Find the first inYear day in this column to assign its month accurately
            let m = "";
            for (let r = 0; r < 7; r++) {
                const idx = col * 7 + r;
                if (idx >= hm.length) break;
                if (hm[idx].inYear !== false) {
                    m = String(hm[idx].month || "");
                    if (hm[idx].dom === 1) break;
                }
            }
            if (m !== "" && m !== lastM) {
                out.push({ col: col, label: m });
                lastM = m;
            }
        }
        return out;
    }

    Connections {
        target: tlTab.host
        function onDailyHeatmapChanged(): void { heatCanvas.requestPaint(); }
        function onStyChanged(): void { heatCanvas.requestPaint(); }
    }

    readonly property var filteredTimeline: {
        const src = host.timeline || [];
        const q = searchQuery.trim().toLowerCase();
        if (q === "") return src;
        const out = [];
        for (let i = 0; i < src.length; i++) {
            const b = src[i];
            if ((b.app || "").toLowerCase().indexOf(q) !== -1 ||
                (b.title || "").toLowerCase().indexOf(q) !== -1 ||
                (b.category || "").toLowerCase().indexOf(q) !== -1) {
                out.push(b);
            }
        }
        return out;
    }

    function fmtClock(secOfDay: int): string {
        const s = Math.max(0, Math.min(86399, secOfDay));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        return String(h).padStart(2, "0") + ":" + String(m).padStart(2, "0");
    }

    // 0. FULL-YEAR GITHUB-STYLE SQUARE ATTENDANCE HEATMAP (53 weeks x 7 days, true squares!)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 196
        radius: tlTab.host.rad12
        color: tlTab.host.cCard
        border.width: 1
        border.color: tlTab.host.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "YEARLY ATTENDANCE · " + (tlTab.host.heatmapStats.activeDays || 0) + " ACTIVE DAYS"
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: tlTab.host.fMono; font.pixelSize: 10; font.bold: true
                    color: tlTab.host.cAccentFg
                }

                Text {
                    text: "STREAK " + (tlTab.host.heatmapStats.currentStreakDays || 0) + "d · BEST " + (tlTab.host.heatmapStats.longestStreakDays || 0) + "d"
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: tlTab.host.fMono; font.pixelSize: 9
                    color: tlTab.host.cTextDim
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: {
                        if (!tlTab.hoveredHeatCell) {
                            return (tlTab.host.heatmapStats.totalHours || 0) + "h this year · 2h tint → 10h+ full";
                        }
                        const c = tlTab.hoveredHeatCell;
                        if (c.inYear === false) return c.day;
                        if (c.future) return c.day + " · Upcoming";
                        return c.day + " · " + tlTab.host.fmtDur(Number(c.sec) || 0) + (c.level === 4 ? " (10h+ MAX)" : "");
                    }
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: tlTab.host.fMono; font.pixelSize: 9; font.bold: tlTab.hoveredHeatCell !== null
                    color: tlTab.hoveredHeatCell !== null ? tlTab.host.cText : tlTab.host.cTextDim
                }
            }

            // Tightly packed true-square matrix geometry
            Item {
                id: heatArea
                Layout.fillWidth: true
                Layout.fillHeight: true

                readonly property int cols: tlTab.heatCols
                readonly property int dayLblW: 26
                readonly property int monthH: 14
                readonly property int gap: 3
                readonly property int availW: Math.max(100, width - dayLblW)
                readonly property int availH: Math.max(40, height - monthH)
                readonly property int cellSize: Math.max(6, Math.min(
                    Math.floor((availW - gap * (cols - 1)) / cols),
                    Math.floor((availH - gap * 6) / 7)
                ))
                readonly property int step: cellSize + gap
                readonly property int gridW: cols * cellSize + (cols - 1) * gap
                readonly property int gridH: 7 * cellSize + 6 * gap
                readonly property int originX: dayLblW + Math.max(0, Math.floor((availW - gridW) / 2))
                readonly property int originY: monthH + Math.max(0, Math.floor((availH - gridH) / 2))

                // Month headers aligned cleanly to each column
                Repeater {
                    model: tlTab.heatmapMonths
                    delegate: Text {
                        id: mLbl
                        required property var modelData
                        x: heatArea.originX + modelData.col * heatArea.step
                        y: 0
                        text: mLbl.modelData.label
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: tlTab.host.fMono; font.pixelSize: 9; font.bold: true
                        color: tlTab.host.cTextDim
                    }
                }

                // Mon / Wed / Fri row labels on the left (like GitHub)
                Repeater {
                    model: [
                        { r: 0, t: "Mon" },
                        { r: 2, t: "Wed" },
                        { r: 4, t: "Fri" }
                    ]
                    delegate: Text {
                        id: dLbl
                        required property var modelData
                        x: Math.max(0, heatArea.originX - heatArea.dayLblW)
                        y: heatArea.originY + modelData.r * heatArea.step + Math.round((heatArea.cellSize - 10) / 2)
                        text: dLbl.modelData.t
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: tlTab.host.fMono; font.pixelSize: 8
                        color: tlTab.host.cTextDim
                    }
                }

                Canvas {
                    id: heatCanvas
                    x: heatArea.originX
                    y: heatArea.originY
                    width: Math.max(1, heatArea.gridW)
                    height: Math.max(1, heatArea.gridH)
                    renderStrategy: Canvas.Cooperative
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    function roundRectPath(ctx, x, y, s, r) {
                        const rad = Math.min(r, s * 0.5);
                        ctx.beginPath();
                        ctx.moveTo(x + rad, y);
                        ctx.lineTo(x + s - rad, y);
                        ctx.quadraticCurveTo(x + s, y, x + s, y + rad);
                        ctx.lineTo(x + s, y + s - rad);
                        ctx.quadraticCurveTo(x + s, y + s, x + s - rad, y + s);
                        ctx.lineTo(x + rad, y + s);
                        ctx.quadraticCurveTo(x, y + s, x, y + s - rad);
                        ctx.lineTo(x, y + rad);
                        ctx.quadraticCurveTo(x, y, x + rad, y);
                        ctx.closePath();
                    }

                    function fillRoundRect(ctx, x, y, s, r) {
                        roundRectPath(ctx, x, y, s, r);
                        ctx.fill();
                    }

                    function strokeRoundRect(ctx, x, y, s, r) {
                        roundRectPath(ctx, x, y, s, r);
                        ctx.stroke();
                    }

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const hm = tlTab.host.dailyHeatmap || [];
                        const cols = heatArea.cols;
                        const s = heatArea.cellSize;
                        const step = heatArea.step;
                        const rad = Math.max(2, Math.round(s * 0.24));

                        const acc = tlTab.host.cAccent;
                        const emptyCol = tlTab.host.isDark ? "rgba(255,255,255,0.08)" : "rgba(0,0,0,0.085)";
                        const lvCols = [
                            emptyCol,
                            Qt.rgba(acc.r, acc.g, acc.b, tlTab.host.isDark ? 0.28 : 0.26).toString(),
                            Qt.rgba(acc.r, acc.g, acc.b, tlTab.host.isDark ? 0.52 : 0.50).toString(),
                            Qt.rgba(acc.r, acc.g, acc.b, tlTab.host.isDark ? 0.78 : 0.76).toString(),
                            Qt.rgba(acc.r, acc.g, acc.b, 1.0).toString()
                        ];

                        for (let i = 0; i < cols * 7; i++) {
                            const item = i < hm.length ? hm[i] : null;
                            if (item && item.inYear === false) continue;
                            const c = Math.floor(i / 7);
                            const r = i % 7;
                            const px = c * step;
                            const py = r * step;
                            const lvl = (item && !item.future) ? Math.max(0, Math.min(4, Number(item.level) || 0)) : 0;

                            ctx.globalAlpha = (item && item.future) ? 0.40 : 1.0;
                            ctx.fillStyle = lvCols[lvl];
                            fillRoundRect(ctx, px, py, s, rad);

                            if (item && item.today) {
                                ctx.globalAlpha = 1.0;
                                ctx.strokeStyle = acc.toString();
                                ctx.lineWidth = 1.5;
                                strokeRoundRect(ctx, px + 0.75, py + 0.75, s - 1.5, Math.max(1.5, rad - 0.5));
                            } else if (i === tlTab.hoveredHeatIdx) {
                                ctx.globalAlpha = 1.0;
                                ctx.strokeStyle = tlTab.host.cText.toString();
                                ctx.lineWidth = 1.5;
                                strokeRoundRect(ctx, px + 0.75, py + 0.75, s - 1.5, Math.max(1.5, rad - 0.5));
                            }
                        }
                        ctx.globalAlpha = 1.0;
                    }
                }

                MouseArea {
                    x: heatArea.originX
                    y: heatArea.originY
                    width: heatArea.gridW
                    height: heatArea.gridH
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: function(m) {
                        const c = Math.max(0, Math.min(heatArea.cols - 1, Math.floor(m.x / Math.max(1, heatArea.step))));
                        const r = Math.max(0, Math.min(6, Math.floor(m.y / Math.max(1, heatArea.step))));
                        const idx = c * 7 + r;
                        if (tlTab.hoveredHeatIdx !== idx) {
                            tlTab.hoveredHeatIdx = idx;
                            heatCanvas.requestPaint();
                        }
                    }
                    onExited: {
                        tlTab.hoveredHeatIdx = -1;
                        heatCanvas.requestPaint();
                    }
                }
            }

            // Legend (0h · 2h · 5h · 8h · 10h+)
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Text { text: "Scale: <30m · ~2h · 2.5h+ · 5.5h+ · 10h+"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: tlTab.host.fMono; font.pixelSize: 8; color: tlTab.host.cTextDim }
                Item { Layout.fillWidth: true }
                Text { text: "Less"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: tlTab.host.fMono; font.pixelSize: 8; color: tlTab.host.cTextDim }
                Repeater {
                    model: [0, 1, 2, 3, 4]
                    delegate: Rectangle {
                        id: lgSq
                        required property int modelData
                        width: 11; height: 11; radius: 2.5
                        color: modelData === 0
                               ? (tlTab.host.isDark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.09))
                               : Qt.rgba(tlTab.host.cAccent.r, tlTab.host.cAccent.g, tlTab.host.cAccent.b, modelData === 1 ? 0.26 : (modelData === 2 ? 0.50 : (modelData === 3 ? 0.76 : 1.0)))
                    }
                }
                Text { text: "10h+"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: tlTab.host.fMono; font.pixelSize: 8; color: tlTab.host.cTextDim }
            }
        }
    }

    // 1. VISUAL DAY TIMELINE RIBBON (00:00 - 23:59)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 112
        radius: tlTab.host.rad12
        color: tlTab.host.cCard
        border.width: 1
        border.color: tlTab.host.cBorder

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 10; spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "TODAY TIMELINE (00:00 — 23:59)"
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: tlTab.host.fMono; font.pixelSize: 10; font.bold: true
                    color: tlTab.host.cAccentFg
                }
                Item { Layout.fillWidth: true }
                Text {
                    visible: tlTab.selectedBlock !== null
                    text: tlTab.selectedBlock
                          ? (tlTab.fmtClock(tlTab.selectedBlock.startSec) + "–" + tlTab.fmtClock(tlTab.selectedBlock.endSec) + " · " + tlTab.selectedBlock.app + " (" + tlTab.host.fmtDur(tlTab.selectedBlock.durSec) + ")")
                          : ""
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: tlTab.host.fMono; font.pixelSize: 9; font.bold: true; color: tlTab.host.cText
                }
                Rectangle {
                    Layout.preferredHeight: 22; Layout.preferredWidth: 48
                    radius: tlTab.host.rad6
                    color: tlTab.zoom2x ? tlTab.host.cAccent : tlTab.host.cElevated
                    Text {
                        anchors.centerIn: parent
                        text: tlTab.zoom2x ? "2×" : "1×"
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: tlTab.host.fMono; font.pixelSize: 9; font.bold: true
                        color: tlTab.zoom2x ? tlTab.host.cOnAccent : tlTab.host.cText
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tlTab.zoom2x = !tlTab.zoom2x }
                }
            }

            Flickable {
                id: ribbonFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: tlTab.zoom2x ? width * 2 : width
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Rectangle {
                    id: trackBg
                    y: 4
                    width: ribbonFlick.contentWidth
                    height: 36
                    radius: 8
                    color: tlTab.host.cElevated
                    clip: true

                    Repeater {
                        model: tlTab.filteredTimeline
                        delegate: Rectangle {
                            id: segBlk
                            required property var modelData
                            x: Math.round((Number(modelData.startSec) / 86400.0) * trackBg.width)
                            y: 2
                            height: trackBg.height - 4
                            width: Math.max(3, Math.round((Number(modelData.durSec) / 86400.0) * trackBg.width))
                            radius: 3
                            color: tlTab.host.catColor(String(modelData.category || "System"))
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: tlTab.selectedBlock = segBlk.modelData
                                onClicked: tlTab.selectedBlock = segBlk.modelData
                            }
                        }
                    }
                }

                Row {
                    y: 44
                    width: ribbonFlick.contentWidth
                    Repeater {
                        model: ["00:00", "03:00", "06:00", "09:00", "12:00", "15:00", "18:00", "21:00"]
                        delegate: Text {
                            id: tMark
                            required property string modelData
                            width: parent.width / 8
                            text: tMark.modelData
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: tlTab.host.fMono; font.pixelSize: 8; color: tlTab.host.cTextDim
                        }
                    }
                }
            }
        }
    }

    // 2. SEARCH BAR
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 34
        radius: tlTab.host.rad10
        color: tlTab.host.cCard
        border.width: 1
        border.color: tlSearch.activeFocus ? tlTab.host.cAccent : tlTab.host.cBorder

        RowLayout {
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            spacing: 6
            Text { text: "󰍉"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: tlTab.host.fMono; font.pixelSize: 13; color: tlTab.host.cTextDim }
            TextInput {
                id: tlSearch
                Layout.fillWidth: true
                verticalAlignment: TextInput.AlignVCenter
                text: tlTab.searchQuery
                color: tlTab.host.cText
                font.family: tlTab.host.fDisplay
                font.pixelSize: tlTab.host.fs12
                clip: true
                onTextEdited: tlTab.searchQuery = text
                onActiveFocusChanged: tlTab.host.setInputFocus(this, activeFocus)
                Text {
                    anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                    visible: tlSearch.text === ""
                    text: "Filter sessions by app, window title, or category…"
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: tlTab.host.fDisplay; font.pixelSize: tlTab.host.fs11; color: tlTab.host.cTextDim
                }
            }
        }
    }

    // 3. SESSION HISTORY LISTVIEW
    ListView {
        id: sessList
        Layout.fillWidth: true
        Layout.fillHeight: true
        model: tlTab.filteredTimeline.slice().reverse()
        spacing: 6
        clip: true
        reuseItems: true
        pixelAligned: true
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: sRow
            required property var modelData
            width: sessList.width
            height: 44
            radius: tlTab.host.rad10
            color: tlTab.host.cCard
            border.width: 1
            border.color: modelData.deepWork ? tlTab.host.cInfo : tlTab.host.cBorder

            RowLayout {
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                spacing: 8

                Text {
                    text: tlTab.fmtClock(Number(sRow.modelData.startSec) || 0)
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: tlTab.host.fMono; font.pixelSize: 10; color: tlTab.host.cTextDim
                }

                Rectangle {
                    Layout.preferredWidth: 7; Layout.preferredHeight: 22; radius: 4
                    color: tlTab.host.catColor(String(sRow.modelData.category || "System"))
                }

                ColumnLayout {
                    Layout.fillWidth: true; spacing: 1
                    Text {
                        text: String(sRow.modelData.app || "Unknown") + (sRow.modelData.deepWork ? " · DEEP" : "")
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: tlTab.host.fDisplay; font.pixelSize: tlTab.host.fs11; font.bold: true
                        color: tlTab.host.cText; elide: Text.ElideRight; Layout.fillWidth: true
                    }
                    Text {
                        text: String(sRow.modelData.title || sRow.modelData.category || "")
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: tlTab.host.fMono; font.pixelSize: 9; color: tlTab.host.cTextDim
                        elide: Text.ElideRight; Layout.fillWidth: true
                    }
                }

                Text {
                    text: tlTab.host.fmtDur(Number(sRow.modelData.durSec) || 0)
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: tlTab.host.fMono; font.pixelSize: 10; font.bold: true; color: tlTab.host.cText
                }
            }
        }

        Text {
            visible: tlTab.filteredTimeline.length === 0
            anchors.centerIn: parent
            text: "No timeline sessions recorded for today yet."
            textFormat: Text.PlainText; renderType: Text.QtRendering
            font.family: tlTab.host.fMono; font.pixelSize: 11; color: tlTab.host.cTextDim
        }
    }
}
