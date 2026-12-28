// =========================================================================
// [UI] DEVX ACTIVITYPULSE — TAB 1: OVERVIEW, FOCUS SCORE, 24H CHART & TOP APPS
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: ovTab
    required property var host
    spacing: 10

    property string selectedCat: "All"
    property int hoveredHour: -1

    readonly property var filteredApps: {
        const src = host.topApps || [];
        if (selectedCat === "All") return src;
        const out = [];
        for (let i = 0; i < src.length; i++) {
            if (src[i].category === selectedCat) out.push(src[i]);
        }
        return out;
    }

    Connections {
        target: ovTab.host
        function onHourlyChanged(): void { hourCanvas.requestPaint(); }
    }

    // 1. 4 KPI CARDS
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        // Screen Time + Delta
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 74
            radius: ovTab.host.rad12; color: ovTab.host.cCard; border.width: 1; border.color: ovTab.host.cBorder
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 10; spacing: 2
                Text { text: "SCREEN TIME"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fMono; font.pixelSize: 9; font.bold: true; color: ovTab.host.cTextDim }
                Text { text: ovTab.host.fmtDur(ovTab.host.totalSec); textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fDisplay; font.pixelSize: 20; font.bold: true; color: ovTab.host.cText }
                Text {
                    text: ovTab.host.prevTotalSec > 60
                          ? ((ovTab.host.deltaPct >= 0 ? "+" : "") + ovTab.host.deltaPct + "% vs prev")
                          : ("BAT " + ovTab.host.fmtDur(ovTab.host.onBatterySec) + " · AC " + ovTab.host.fmtDur(ovTab.host.onAcSec))
                    textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fMono; font.pixelSize: 9
                    color: ovTab.host.cTextDim; elide: Text.ElideRight; Layout.fillWidth: true
                }
            }
        }

        // Focus Score
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 74
            radius: ovTab.host.rad12; color: ovTab.host.cCard; border.width: 1; border.color: ovTab.host.cBorder
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 10; spacing: 2
                Text { text: "FOCUS SCORE"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fMono; font.pixelSize: 9; font.bold: true; color: ovTab.host.cTextDim }
                Text {
                    text: ovTab.host.focusScore + " / 100"
                    textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fDisplay; font.pixelSize: 20; font.bold: true
                    color: ovTab.host.focusScore >= 70 ? ovTab.host.cSuccess : (ovTab.host.focusScore >= 45 ? ovTab.host.cWarning : ovTab.host.cAccentFg)
                }
                Text {
                    text: ovTab.host.focusScore >= 75 ? "Deep flow state" : (ovTab.host.focusScore >= 50 ? "Steady pace" : "High distraction")
                    textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fMono; font.pixelSize: 9; color: ovTab.host.cTextDim
                }
            }
        }

        // Deep Work + Best Streak
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 74
            radius: ovTab.host.rad12; color: ovTab.host.cCard; border.width: 1; border.color: ovTab.host.cBorder
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 10; spacing: 2
                Text { text: "DEEP WORK (≥25m)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fMono; font.pixelSize: 9; font.bold: true; color: ovTab.host.cTextDim }
                Text { text: ovTab.host.fmtDur(ovTab.host.deepWorkSec); textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fDisplay; font.pixelSize: 20; font.bold: true; color: ovTab.host.cInfo }
                Text { text: "Best streak: " + ovTab.host.fmtDur(ovTab.host.bestStreakSec); textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fMono; font.pixelSize: 9; color: ovTab.host.cTextDim }
            }
        }

        // Context Switches / hr
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 74
            radius: ovTab.host.rad12; color: ovTab.host.cCard; border.width: 1; border.color: ovTab.host.cBorder
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 10; spacing: 2
                Text { text: "SWITCHES / HOUR"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fMono; font.pixelSize: 9; font.bold: true; color: ovTab.host.cTextDim }
                Text { text: String(ovTab.host.contextSwitchesPerHour); textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fDisplay; font.pixelSize: 20; font.bold: true; color: ovTab.host.cText }
                Text {
                    text: ovTab.host.contextSwitchesPerHour <= 18 ? "Calm focus" : "Frequent multitasking"
                    textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: ovTab.host.fMono; font.pixelSize: 9; color: ovTab.host.cTextDim
                }
            }
        }
    }

    // 2. 24-HOUR PRODUCTIVITY CHART (Canvas.Cooperative + layer.enabled)
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 146
        radius: ovTab.host.rad12
        color: ovTab.host.cCard
        border.width: 1
        border.color: ovTab.host.cBorder

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "24-HOUR PRODUCTIVITY DISTRIBUTION"
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: ovTab.host.fMono; font.pixelSize: 10; font.bold: true
                    color: ovTab.host.cAccentFg
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: {
                        if (ovTab.hoveredHour >= 0 && ovTab.host.hourly && ovTab.hoveredHour < ovTab.host.hourly.length) {
                            const h = ovTab.host.hourly[ovTab.hoveredHour];
                            return String(h.hour).padStart(2, "0") + ":00 · " + ovTab.host.fmtDur(h.totalSec) + " (" + h.topCategory + ")";
                        }
                        return "Hover bars for hourly details";
                    }
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: ovTab.host.fMono; font.pixelSize: 9; color: ovTab.host.cTextDim
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Canvas {
                    id: hourCanvas
                    anchors.fill: parent
                    renderStrategy: Canvas.Cooperative
                    layer.enabled: true
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const data = ovTab.host.hourly || [];
                        const chartH = Math.max(10, height - 16);
                        const slotW = width / 24;
                        let maxSec = 600;
                        for (let i = 0; i < data.length; i++) {
                            if (data[i].totalSec > maxSec) maxSec = data[i].totalSec;
                        }

                        // Subtle baseline
                        ctx.fillStyle = ovTab.host.isDark ? "rgba(255,255,255,0.08)" : "rgba(0,0,0,0.08)";
                        ctx.fillRect(0, chartH, width, 1);

                        for (let h = 0; h < 24; h++) {
                            const item = h < data.length ? data[h] : { totalSec: 0, devSec: 0, studySec: 0, browserSec: 0, mediaSec: 0, otherSec: 0 };
                            const bx = Math.round(h * slotW + 2);
                            const bw = Math.max(3, Math.round(slotW - 4));

                            if (h === ovTab.hoveredHour) {
                                ctx.fillStyle = ovTab.host.isDark ? "rgba(255,255,255,0.06)" : "rgba(0,0,0,0.05)";
                                ctx.fillRect(bx - 1, 0, bw + 2, chartH);
                            }

                            const segs = [
                                { v: item.devSec,     c: ovTab.host.isDark ? "#60A5FA" : "#2563EB" },
                                { v: item.studySec,   c: ovTab.host.isDark ? "#34D399" : "#059669" },
                                { v: item.browserSec, c: ovTab.host.isDark ? "#FBBF24" : "#D97706" },
                                { v: item.mediaSec,   c: ovTab.host.isDark ? "#F87171" : "#DC2626" },
                                { v: item.otherSec,   c: ovTab.host.isDark ? "#9CA3AF" : "#6B7280" }
                            ];
                            let yCur = chartH;
                            for (let s = 0; s < segs.length; s++) {
                                if (segs[s].v <= 0) continue;
                                const sh = Math.max(2, Math.round((segs[s].v / maxSec) * (chartH - 4)));
                                yCur = Math.max(0, yCur - sh);
                                ctx.fillStyle = segs[s].c;
                                ctx.fillRect(bx, yCur, bw, sh);
                            }
                        }
                    }
                }

                // Hour axis labels (plain QtRendering text)
                Row {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    Repeater {
                        model: ["00", "04", "08", "12", "16", "20"]
                        delegate: Text {
                            id: hrLbl
                            required property string modelData
                            width: parent.width / 6
                            text: hrLbl.modelData + ":00"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: ovTab.host.fMono
                            font.pixelSize: 8
                            color: ovTab.host.cTextDim
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: function(m) {
                        const idx = Math.max(0, Math.min(23, Math.floor((m.x / Math.max(1, width)) * 24)));
                        if (ovTab.hoveredHour !== idx) {
                            ovTab.hoveredHour = idx;
                            hourCanvas.requestPaint();
                        }
                    }
                    onExited: {
                        ovTab.hoveredHour = -1;
                        hourCanvas.requestPaint();
                    }
                }
            }
        }
    }

    // 3. CATEGORY FILTER CHIPS
    Flow {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: ["All", "Dev/Code", "Study/Notes", "Terminal", "Browser", "Media", "Comms", "System"]
            delegate: Rectangle {
                id: catChip
                required property string modelData
                readonly property bool sel: ovTab.selectedCat === modelData
                height: 26
                width: catT.implicitWidth + 16
                radius: ovTab.host.rad8
                color: sel ? ovTab.host.cAccent : ovTab.host.cCard
                border.width: 1
                border.color: sel ? ovTab.host.cAccent : ovTab.host.cBorder
                scale: (ovTab.host.animOn && cMa.pressed) ? 0.94 : 1.0
                Behavior on scale { enabled: ovTab.host.animOn; NumberAnimation { duration: 120; easing.type: Easing.OutBack } }

                Text {
                    id: catT
                    anchors.centerIn: parent
                    text: catChip.modelData
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: ovTab.host.fMono; font.pixelSize: 10; font.bold: catChip.sel
                    color: catChip.sel ? ovTab.host.cOnAccent : ovTab.host.cText
                }
                MouseArea {
                    id: cMa
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ovTab.selectedCat = catChip.modelData
                }
            }
        }
    }

    // 4. TOP APPLICATIONS LISTVIEW
    ListView {
        id: appList
        Layout.fillWidth: true
        Layout.fillHeight: true
        model: ovTab.filteredApps
        spacing: 6
        clip: true
        reuseItems: true
        pixelAligned: true
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: appCard
            required property var modelData
            width: appList.width
            height: 46
            radius: ovTab.host.rad10
            color: ovTab.host.cCard
            border.width: 1
            border.color: ovTab.host.cBorder

            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 8; Layout.preferredHeight: 26; radius: 4
                    color: ovTab.host.catColor(String(appCard.modelData.category || "System"))
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: String(appCard.modelData.app || "Unknown")
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: ovTab.host.fDisplay; font.pixelSize: ovTab.host.fs12; font.bold: true
                            color: ovTab.host.cText; elide: Text.ElideRight; Layout.fillWidth: true
                        }
                        Text {
                            text: String(appCard.modelData.category || "")
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: ovTab.host.fMono; font.pixelSize: 9; color: ovTab.host.cTextDim
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 5; radius: 3; color: ovTab.host.cElevated
                        Rectangle {
                            height: parent.height
                            width: Math.round(parent.width * Math.min(1, Math.max(0.02, (Number(appCard.modelData.pct) || 0) / 100.0)))
                            radius: 3
                            color: ovTab.host.catColor(String(appCard.modelData.category || "System"))
                        }
                    }
                }

                ColumnLayout {
                    spacing: 1
                    Text {
                        Layout.alignment: Qt.AlignRight
                        text: ovTab.host.fmtDur(Number(appCard.modelData.sec) || 0) + " (" + (appCard.modelData.pct || 0) + "%)"
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: ovTab.host.fMono; font.pixelSize: 10; font.bold: true; color: ovTab.host.cText
                    }
                    Text {
                        Layout.alignment: Qt.AlignRight
                        text: (appCard.modelData.avgWatts || 0) + " W · -" + (appCard.modelData.batPctDrain || 0) + "% bat"
                        textFormat: Text.PlainText; renderType: Text.QtRendering
                        font.family: ovTab.host.fMono; font.pixelSize: 9; color: ovTab.host.cTextDim
                    }
                }
            }
        }

        Text {
            visible: ovTab.filteredApps.length === 0
            anchors.centerIn: parent
            text: ovTab.host.daemonRunning
                  ? "Collecting activity data… switch windows to see stats"
                  : "Click 'START DAEMON' in the header to begin tracking"
            textFormat: Text.PlainText; renderType: Text.QtRendering
            font.family: ovTab.host.fMono; font.pixelSize: 11; color: ovTab.host.cTextDim
        }
    }
}
