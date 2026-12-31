pragma ComponentBehavior: Bound
// =========================================================================
// [UI] CAVERN LEDGER — Live Process Bestiary Table with Search & Rank Filter
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: ledgerRoot
    required property var host
    readonly property alias searchInput: searchInput

    Layout.fillWidth: true
    Layout.fillHeight: true
    color: "#25202e"
    border.width: 2
    border.color: "#0a080d"
    clip: true

    // Inner stone edge highlight
    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        color: "transparent"
        border.width: 1
        border.color: "#362f42"
        z: 10
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 2
        spacing: 0

        // Panel Header Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            color: "#1d1925"

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 2
                color: "#0a080d"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "BESTIARY LEDGER (" + ledgerRoot.host.filteredCreatures.length + " LURKING)"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#f0b64d"
                    font.family: ledgerRoot.host.fontPixel
                    font.pixelSize: 11
                    font.bold: true
                    elide: Text.ElideRight
                }

                // Search Box
                Rectangle {
                    Layout.preferredWidth: 180
                    Layout.preferredHeight: 24
                    color: "#0e0c12"
                    border.width: 1
                    border.color: searchInput.activeFocus ? "#f0b64d" : "#362f42"

                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 7
                        verticalAlignment: TextInput.AlignVCenter
                        color: "#f0e3c8"
                        selectionColor: "#c8943e"
                        selectedTextColor: "#14101a"
                        font.family: ledgerRoot.host.fontMono
                        font.pixelSize: 10
                        clip: true
                        renderType: Text.QtRendering
                        onTextEdited: ledgerRoot.host.searchQuery = text

                        Connections {
                            target: ledgerRoot.host
                            function onSearchQueryChanged() {
                                if (searchInput.text !== ledgerRoot.host.searchQuery) {
                                    searchInput.text = ledgerRoot.host.searchQuery;
                                }
                            }
                        }

                        Text {
                            visible: searchInput.text === "" && !searchInput.activeFocus
                            anchors.verticalCenter: parent.verticalCenter
                            text: "TRACK MONSTER / PID..."
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: "#7a6f87"
                            font.family: ledgerRoot.host.fontMono
                            font.pixelSize: 10
                        }
                    }
                }

                // Rank Filter Pills
                Row {
                    spacing: 4
                    Repeater {
                        model: ["ALL", "BOSS", "ELITE", "MOB"]
                        delegate: Rectangle {
                            id: rankPill
                            required property string modelData
                            readonly property bool isAct: ledgerRoot.host.rankFilter === modelData

                            height: 24
                            width: Math.round(rpTxt.implicitWidth + 14)
                            color: rankPill.isAct ? "#f0b64d" : (rpMa.containsMouse ? "#312b3d" : "#18151f")
                            border.width: 1
                            border.color: rankPill.isAct ? "#f0e3c8" : "#362f42"

                            Text {
                                id: rpTxt
                                anchors.centerIn: parent
                                text: rankPill.modelData
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                color: rankPill.isAct ? "#14101a" : "#cbb894"
                                font.family: ledgerRoot.host.fontMono
                                font.pixelSize: 10
                                font.bold: true
                            }
                            MouseArea {
                                id: rpMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ledgerRoot.host.rankFilter = rankPill.modelData
                            }
                        }
                    }
                }
            }
        }

        // Table Column Header
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            color: "#15121b"

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: "#362f42"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                HeadCol { text: "CREATURE"; Layout.preferredWidth: 170 }
                HeadCol { text: "PROCESS"; Layout.fillWidth: true }
                HeadCol { text: "RANK"; Layout.preferredWidth: 64 }
                HeadCol { text: "PID"; Layout.preferredWidth: 64 }
                HeadCol { text: "CPU %"; Layout.preferredWidth: 94 }
                HeadCol { text: "THR"; Layout.preferredWidth: 50 }
                HeadCol { text: "RAM"; Layout.preferredWidth: 74; horizontalAlignment: Text.AlignRight }
            }
        }

        // Scrollable Creature Rows
        ListView {
            id: ledgerList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: ledgerRoot.host.filteredCreatures
            reuseItems: true
            pixelAligned: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            ScrollBar.vertical: ScrollBar {
                id: lvBar
                policy: ScrollBar.AsNeeded
                contentItem: Rectangle {
                    implicitWidth: 6
                    color: lvBar.pressed ? "#f0b64d" : "#4b415a"
                }
                background: Rectangle {
                    implicitWidth: 8
                    color: "#120f18"
                }
            }

            delegate: Rectangle {
                id: mobRow
                required property int index
                required property var modelData
                readonly property bool isSel: modelData.pid === ledgerRoot.host.selectedPid
                readonly property bool isStunned: modelData.state === "T" || modelData.state === "t"
                readonly property string rk: String(modelData.rank || "MOB")
                readonly property color rkTextCol: rk === "BOSS" ? "#ff8e7a" : (rk === "ELITE" ? "#f0b64d" : "#9be38f")
                readonly property color rkBorderCol: rk === "BOSS" ? "#b83b32" : (rk === "ELITE" ? "#c8943e" : "#5ca354")
                readonly property color rkBgCol: rk === "BOSS" ? "#38B83B32" : (rk === "ELITE" ? "#2EC8943E" : "#2E5CA354")

                width: ledgerList.width
                height: 32
                color: mobRow.isSel
                       ? "#29F0B64D"
                       : (rowMa.containsMouse ? "#14F0B64D" : (mobRow.index % 2 === 1 ? "#400E0C12" : "transparent"))
                border.width: mobRow.isSel ? 1 : 0
                border.color: "#f0b64d"

                Rectangle {
                    visible: !mobRow.isSel
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: "#2e2838"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 6

                    // CREATURE (sprite + name)
                    Row {
                        Layout.preferredWidth: 170
                        spacing: 7
                        CavernSprite_UI {
                            width: 18
                            height: 18
                            anchors.verticalCenter: parent.verticalCenter
                            spriteType: mobRow.modelData.sprite
                        }
                        Text {
                            width: 142
                            anchors.verticalCenter: parent.verticalCenter
                            text: mobRow.modelData.monster
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: mobRow.isSel ? "#f0b64d" : "#f0e3c8"
                            font.family: ledgerRoot.host.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            elide: Text.ElideRight
                        }
                    }

                    // PROCESS
                    Text {
                        Layout.fillWidth: true
                        text: mobRow.modelData.name
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#a89bb5"
                        font.family: ledgerRoot.host.fontMono
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }

                    // RANK TAG
                    Item {
                        Layout.preferredWidth: 64
                        Layout.fillHeight: true
                        Rectangle {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(rkTxt.implicitWidth + 10)
                            height: 17
                            color: mobRow.rkBgCol
                            border.width: 1
                            border.color: mobRow.rkBorderCol
                            Text {
                                id: rkTxt
                                anchors.centerIn: parent
                                text: mobRow.rk
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                color: mobRow.rkTextCol
                                font.family: ledgerRoot.host.fontMono
                                font.pixelSize: 9
                                font.bold: true
                            }
                        }
                    }

                    // PID
                    Text {
                        Layout.preferredWidth: 64
                        text: String(mobRow.modelData.pid)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#f0e3c8"
                        font.family: ledgerRoot.host.fontMono
                        font.pixelSize: 11
                    }

                    // CPU % + mini bar
                    Row {
                        Layout.preferredWidth: 94
                        spacing: 6
                        Rectangle {
                            width: 40
                            height: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#0a080d"
                            border.width: 1
                            border.color: "#3c344a"
                            Rectangle {
                                x: 1
                                y: 1
                                height: 5
                                width: Math.max(0, Math.min(38, Math.round(mobRow.modelData.cpu * 1.4)))
                                color: mobRow.modelData.color
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: mobRow.modelData.cpu.toFixed(1) + "%"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: "#f0e3c8"
                            font.family: ledgerRoot.host.fontMono
                            font.pixelSize: 10
                        }
                    }

                    // THR (or STUN badge)
                    Text {
                        Layout.preferredWidth: 50
                        text: mobRow.isStunned ? "STUN" : String(mobRow.modelData.threads)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: mobRow.isStunned ? "#f0b64d" : "#cbb894"
                        font.family: ledgerRoot.host.fontMono
                        font.pixelSize: 10
                        font.bold: mobRow.isStunned
                    }

                    // RAM
                    Text {
                        Layout.preferredWidth: 74
                        horizontalAlignment: Text.AlignRight
                        text: mobRow.modelData.ramText
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#f0e3c8"
                        font.family: ledgerRoot.host.fontMono
                        font.pixelSize: 10
                    }
                }

                MouseArea {
                    id: rowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ledgerRoot.host.selectPid(mobRow.modelData.pid)
                }
            }
        }
    }

    component HeadCol: Text {
        textFormat: Text.PlainText
        renderType: Text.QtRendering
        color: "#cbb894"
        font.family: ledgerRoot.host.fontMono
        font.pixelSize: 10
        font.bold: true
    }
}
