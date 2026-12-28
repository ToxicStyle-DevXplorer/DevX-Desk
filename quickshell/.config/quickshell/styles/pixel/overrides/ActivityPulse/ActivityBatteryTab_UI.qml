// =========================================================================
// [UI] DEVX ACTIVITYPULSE — TAB 2: BATTERY IMPACT, AUTONOMY & ECO CONSOLE
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../../services"

Flickable {
    id: batTab
    required property var host

    contentWidth: width
    contentHeight: batCol.implicitHeight
    interactive: contentHeight > height
    pixelAligned: true
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    readonly property var drainSortedApps: {
        const src = (host.topApps || []).slice();
        src.sort(function(a, b) {
            return (Number(b.mwhUsed) || 0) - (Number(a.mwhUsed) || 0);
        });
        return src;
    }

    Connections {
        target: batTab.host
        function onBatteryCurveChanged(): void { batCanvas.requestPaint(); }
    }

    ColumnLayout {
        id: batCol
        width: batTab.width
        spacing: 10

        // 1. BATTERY HEALTH & POWER SUMMARY
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 74
                radius: batTab.host.rad12; color: batTab.host.cCard; border.width: 1; border.color: batTab.host.cBorder
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 2
                    Text { text: "BATTERY CHARGE"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 9; font.bold: true; color: batTab.host.cTextDim }
                    Text {
                        text: batTab.host.battery.capacity + "% · " + batTab.host.battery.status
                        textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fDisplay; font.pixelSize: 17; font.bold: true
                        color: batTab.host.battery.capacity <= 20 ? batTab.host.cDanger : batTab.host.cSuccess
                    }
                    Text { text: batTab.host.battery.energyNowWh + " / " + batTab.host.battery.energyFullWh + " Wh"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 9; color: batTab.host.cTextDim }
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 74
                radius: batTab.host.rad12; color: batTab.host.cCard; border.width: 1; border.color: batTab.host.cBorder
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 2
                    Text { text: "LIVE POWER DRAW"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 9; font.bold: true; color: batTab.host.cTextDim }
                    Text {
                        text: batTab.host.battery.wattsNow + " W"
                        textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fDisplay; font.pixelSize: 20; font.bold: true
                        color: batTab.host.battery.wattsNow > 22 ? batTab.host.cDanger : (batTab.host.battery.wattsNow > 13 ? batTab.host.cWarning : batTab.host.cSuccess)
                    }
                    Text { text: "Profile: " + (SystemState.powerProfile || "balanced"); textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 9; color: batTab.host.cTextDim }
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 74
                radius: batTab.host.rad12; color: batTab.host.cCard; border.width: 1; border.color: batTab.host.cBorder
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 2
                    Text { text: "HEALTH & CYCLES"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 9; font.bold: true; color: batTab.host.cTextDim }
                    Text { text: batTab.host.battery.healthPct + "%"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fDisplay; font.pixelSize: 20; font.bold: true; color: batTab.host.cText }
                    Text { text: batTab.host.battery.cycles + " cycles · wear " + Math.max(0, Math.round((100 - batTab.host.battery.healthPct) * 10) / 10) + "%"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 9; color: batTab.host.cTextDim }
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 74
                radius: batTab.host.rad12; color: batTab.host.cCard; border.width: 1; border.color: batTab.host.cBorder
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 2
                    Text { text: "BATTERY VS AC"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 9; font.bold: true; color: batTab.host.cTextDim }
                    Text { text: batTab.host.fmtDur(batTab.host.onBatterySec); textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fDisplay; font.pixelSize: 18; font.bold: true; color: batTab.host.cAccentFg }
                    Text { text: "On AC: " + batTab.host.fmtDur(batTab.host.onAcSec); textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 9; color: batTab.host.cTextDim }
                }
            }
        }

        // 2. QUICK 1-CLICK ECO CONSOLE
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: ecoRow.implicitHeight + 18
            radius: batTab.host.rad12
            color: batTab.host.cCard
            border.width: 1
            border.color: batTab.host.cBorder

            RowLayout {
                id: ecoRow
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 12 }
                spacing: 6

                Text {
                    text: "ECO CONSOLE:"
                    textFormat: Text.PlainText; renderType: Text.QtRendering
                    font.family: batTab.host.fMono; font.pixelSize: 10; font.bold: true
                    color: batTab.host.cAccentFg
                }

                Repeater {
                    model: [
                        { id: "power-saver", label: "󰌪 Eco" },
                        { id: "balanced",    label: "󰾅 Balanced" },
                        { id: "performance", label: "󰓅 Perf" }
                    ]
                    delegate: Rectangle {
                        id: profBtn
                        required property var modelData
                        readonly property bool sel: SystemState.powerProfile === modelData.id
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: pT.implicitWidth + 16
                        radius: batTab.host.rad8
                        color: sel ? batTab.host.cAccent : batTab.host.cElevated
                        border.width: 1; border.color: sel ? batTab.host.cAccent : batTab.host.cBorder
                        scale: (batTab.host.animOn && pMa.pressed) ? 0.94 : 1.0
                        Behavior on scale { enabled: batTab.host.animOn; NumberAnimation { duration: 120; easing.type: Easing.OutBack } }

                        Text {
                            id: pT
                            anchors.centerIn: parent
                            text: profBtn.modelData.label
                            textFormat: Text.PlainText; renderType: Text.QtRendering
                            font.family: batTab.host.fMono; font.pixelSize: 10; font.bold: profBtn.sel
                            color: profBtn.sel ? batTab.host.cOnAccent : batTab.host.cText
                        }
                        MouseArea {
                            id: pMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SystemState.setPowerProfile(profBtn.modelData.id);
                                batTab.host.setStatus("Power profile → " + profBtn.modelData.id, false);
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredHeight: 28; Layout.preferredWidth: 108
                    radius: batTab.host.rad8; color: batTab.host.cElevated; border.width: 1; border.color: batTab.host.cBorder
                    Text { anchors.centerIn: parent; text: "󰃞 Dim 35%"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 10; color: batTab.host.cText }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Quickshell.execDetached(["brightnessctl", "set", "35%"]);
                            batTab.host.setStatus("Display brightness lowered to 35%", false);
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 28; Layout.preferredWidth: 128
                    radius: batTab.host.rad8; color: batTab.host.cElevated; border.width: 1; border.color: batTab.host.cBorder
                    Text { anchors.centerIn: parent; text: "󰏤 Pause Wall"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 10; color: batTab.host.cText }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Quickshell.execDetached(["pkill", "-STOP", "-x", "mpvpaper"]);
                            batTab.host.setStatus("Live video wallpaper paused for battery saving", false);
                        }
                    }
                }
            }
        }

        // 3. 24H CHARGE & WATTS CURVE (Canvas.Cooperative)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 144
            radius: batTab.host.rad12
            color: batTab.host.cCard
            border.width: 1
            border.color: batTab.host.cBorder

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 10; spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "24-HOUR BATTERY % (LINE) & POWER W (BARS)"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 10; font.bold: true; color: batTab.host.cAccentFg }
                    Item { Layout.fillWidth: true }
                    Text { text: "Green: % · Amber: Watts"; textFormat: Text.PlainText; renderType: Text.QtRendering; font.family: batTab.host.fMono; font.pixelSize: 9; color: batTab.host.cTextDim }
                }

                Canvas {
                    id: batCanvas
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    renderStrategy: Canvas.Cooperative
                    layer.enabled: true
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const pts = batTab.host.batteryCurve || [];
                        const slotW = width / 24;
                        const h = height - 4;

                        // Watts bars (0..40W)
                        ctx.fillStyle = batTab.host.isDark ? "rgba(251,191,36,0.35)" : "rgba(217,119,6,0.30)";
                        for (let i = 0; i < pts.length; i++) {
                            if (!pts[i].hasData) continue;
                            const bh = Math.min(h, Math.max(2, Math.round((pts[i].watts / 40.0) * h)));
                            ctx.fillRect(Math.round(i * slotW + 3), h - bh, Math.max(3, Math.round(slotW - 6)), bh);
                        }

                        // Battery % polyline
                        ctx.strokeStyle = batTab.host.isDark ? "#34D399" : "#059669";
                        ctx.lineWidth = 2;
                        ctx.beginPath();
                        let started = false;
                        for (let i = 0; i < pts.length; i++) {
                            if (!pts[i].hasData || pts[i].capacity < 0) continue;
                            const px = i * slotW + slotW * 0.5;
                            const py = h - (pts[i].capacity / 100.0) * (h - 6) - 3;
                            if (!started) { ctx.moveTo(px, py); started = true; }
                            else ctx.lineTo(px, py);
                        }
                        if (started) ctx.stroke();
                    }
                }
            }
        }

        // 4. BATTERY DRAINERS & PER-APP AUTONOMY FORECAST
        Text {
            text: "BATTERY DRAIN & AUTONOMY FORECAST BY APP"
            textFormat: Text.PlainText; renderType: Text.QtRendering
            font.family: batTab.host.fMono; font.pixelSize: 10; font.bold: true
            color: batTab.host.cAccentFg
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 8
            rowSpacing: 6

            Repeater {
                model: batTab.drainSortedApps.slice(0, 10)
                delegate: Rectangle {
                    id: dCard
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    radius: batTab.host.rad10
                    color: batTab.host.cCard
                    border.width: 1
                    border.color: batTab.host.cBorder

                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 8

                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text {
                                text: String(dCard.modelData.app || "Unknown")
                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                font.family: batTab.host.fDisplay; font.pixelSize: batTab.host.fs12; font.bold: true
                                color: batTab.host.cText; elide: Text.ElideRight; Layout.fillWidth: true
                            }
                            Text {
                                text: (dCard.modelData.avgWatts || 0) + " W avg · " + Math.round((Number(dCard.modelData.mwhUsed) || 0) / 10) / 100 + " Wh used"
                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                font.family: batTab.host.fMono; font.pixelSize: 9; color: batTab.host.cTextDim
                            }
                        }

                        ColumnLayout {
                            spacing: 1
                            Text {
                                Layout.alignment: Qt.AlignRight
                                text: "-" + (dCard.modelData.batPctDrain || 0) + "%"
                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                font.family: batTab.host.fMono; font.pixelSize: 11; font.bold: true
                                color: (Number(dCard.modelData.batPctDrain) || 0) > 10 ? batTab.host.cDanger : batTab.host.cWarning
                            }
                            Text {
                                Layout.alignment: Qt.AlignRight
                                text: {
                                    const mins = Number(dCard.modelData.estBatteryLifeMin) || 0;
                                    if (mins <= 0) return "—";
                                    const h = Math.floor(mins / 60);
                                    const m = mins % 60;
                                    return "~" + h + "h " + m + "m full";
                                }
                                textFormat: Text.PlainText; renderType: Text.QtRendering
                                font.family: batTab.host.fMono; font.pixelSize: 9; color: batTab.host.cSuccess
                            }
                        }
                    }
                }
            }
        }
    }
}
