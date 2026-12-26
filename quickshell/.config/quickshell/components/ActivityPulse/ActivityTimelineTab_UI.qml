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
