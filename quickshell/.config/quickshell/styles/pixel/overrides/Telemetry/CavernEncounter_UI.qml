pragma ComponentBehavior: Bound
// =========================================================================
// [UI] CAVERN ENCOUNTER — Right Target Inspector & Real Process Actions
// Portrait, stat grid, collapsible proc-inspect loot card, renice/SIGSTOP/
// power-profile buttons, and 2-step armed SIGTERM SLAY button.
// =========================================================================
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: encRoot
    required property var host
    readonly property var sel: host.selectedCreature
    readonly property bool isStunned: sel !== null && (sel.state === "T" || sel.state === "t")
    readonly property bool hasLoot: host.inspectData !== null && sel !== null && host.inspectData.pid === sel.pid

    Layout.preferredWidth: 310
    Layout.fillHeight: true
    color: "#25202e"
    border.width: 2
    border.color: "#0a080d"
    clip: true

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

        // Panel Header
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

                Text {
                    Layout.fillWidth: true
                    text: "TARGET ENCOUNTER"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#f0b64d"
                    font.family: encRoot.host.fontPixel
                    font.pixelSize: 11
                    font.bold: true
                }
                Text {
                    text: encRoot.sel ? ("PID " + encRoot.sel.pid) : "NO TARGET"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    color: "#9b8fa8"
                    font.family: encRoot.host.fontMono
                    font.pixelSize: 10
                }
            }
        }

        // Inspector Body (scrollable upper cards + pinned actions so loot card never clips!)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 10
            spacing: 8

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: upperInspCol.implicitHeight
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: upperInspCol
                    width: parent.width
                    spacing: 8

            // Portrait Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 82
                color: "#120f18"
                border.width: 2
                border.color: "#362f42"

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12

                    CavernSprite_UI {
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 56
                        spriteType: encRoot.sel ? encRoot.sel.sprite : "slime"
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text {
                            Layout.fillWidth: true
                            text: encRoot.sel ? encRoot.sel.monster : "NONE"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: "#f0b64d"
                            font.family: encRoot.host.fontPixel
                            font.pixelSize: 12
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: encRoot.sel ? (encRoot.sel.name + " · " + encRoot.sel.rank) : "Select a creature"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: "#cbb894"
                            font.family: encRoot.host.fontMono
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            // Stat Grid
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: statGrid.implicitHeight + 18
                color: "#1a1622"
                border.width: 1
                border.color: "#362f42"

                GridLayout {
                    id: statGrid
                    anchors.fill: parent
                    anchors.margins: 9
                    columns: 2
                    columnSpacing: 8
                    rowSpacing: 5

                    StatKey { text: "CPU LOAD:" }
                    StatVal { text: encRoot.sel ? (encRoot.sel.cpu.toFixed(1) + "%") : "--" }

                    StatKey { text: "MEMORY:" }
                    StatVal { text: encRoot.sel ? (encRoot.sel.ramText + " RSS") : "--" }

                    StatKey { text: "THREADS:" }
                    StatVal { text: encRoot.sel ? String(encRoot.sel.threads) : "--" }

                    StatKey { text: "STATE / NI:" }
                    StatVal {
                        text: encRoot.sel
                              ? ((encRoot.isStunned ? "STUNNED" : encRoot.sel.stateLabel) + " · NI " + encRoot.sel.nice)
                              : "--"
                        color: encRoot.isStunned ? "#f0b64d" : "#f0e3c8"
                    }

                    StatKey { text: "UPTIME:" }
                    StatVal { text: encRoot.sel ? encRoot.sel.uptime : "--" }
                }
            }

            // Collapsible Loot Inspector Card (real EXE / CMDLINE / CWD / FDs)
            Rectangle {
                visible: encRoot.hasLoot
                Layout.fillWidth: true
                Layout.preferredHeight: lootCol.implicitHeight + 14
                color: "#120f18"
                border.width: 1
                border.color: "#c8943e"
                clip: true

                ColumnLayout {
                    id: lootCol
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 3

                    Text {
                        Layout.fillWidth: true
                        text: "EXE: " + (encRoot.hasLoot ? (encRoot.host.inspectData.exe || "--") : "--")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#f0b64d"
                        font.family: encRoot.host.fontMono
                        font.pixelSize: 9
                        elide: Text.ElideMiddle
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "CWD: " + (encRoot.hasLoot ? (encRoot.host.inspectData.cwd || "--") : "--")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#cbb894"
                        font.family: encRoot.host.fontMono
                        font.pixelSize: 9
                        elide: Text.ElideMiddle
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "CMD: " + (encRoot.hasLoot ? (encRoot.host.inspectData.cmdline || "--") : "--")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#a89bb5"
                        font.family: encRoot.host.fontMono
                        font.pixelSize: 9
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "OPEN FDS: " + (encRoot.hasLoot ? String(encRoot.host.inspectData.fds) : "--")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#9be38f"
                        font.family: encRoot.host.fontMono
                        font.pixelSize: 9
                        font.bold: true
                    }
                }
            }
                }
            }

            // Dungeon Actions 2x2 + Full-Width SLAY Button (pinned at bottom)
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 7
                rowSpacing: 7

                CmdBtn {
                    label: encRoot.hasLoot ? "HIDE LOOT" : "INSPECT LOOT"
                    active: encRoot.hasLoot
                    enabledState: encRoot.sel !== null
                    onTriggered: encRoot.host.inspectSelectedProc()
                }
                CmdBtn {
                    label: "WEAKEN (RENICE)"
                    enabledState: encRoot.sel !== null
                    onTriggered: encRoot.host.reniceSelectedProc()
                }
                CmdBtn {
                    label: encRoot.isStunned ? "WAKE (SIGCONT)" : "STUN (SIGSTOP)"
                    active: encRoot.isStunned
                    enabledState: encRoot.sel !== null
                    onTriggered: encRoot.host.toggleStunSelectedProc()
                }
                CmdBtn {
                    label: "PWR: " + encRoot.host.powerProfileShort
                    onTriggered: encRoot.host.cyclePowerProfile()
                }

                // Full-width Crimson SLAY button (2-step armed confirm!)
                Rectangle {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    color: encRoot.host.slayArmed
                           ? "#7a2322"
                           : (slayMa.containsMouse ? "#5c2223" : "#42191a")
                    border.width: 2
                    border.color: (encRoot.host.slayArmed || slayMa.containsMouse) ? "#f0b64d" : "#b83b32"
                    opacity: encRoot.sel !== null ? 1.0 : 0.45

                    Text {
                        anchors.centerIn: parent
                        text: encRoot.host.slayArmed
                              ? ("⚔ CONFIRM SLAY PID " + (encRoot.sel ? encRoot.sel.pid : "") + "?")
                              : "⚔ SLAY PROCESS (KILL)"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#ffd3ce"
                        font.family: encRoot.host.fontPixel
                        font.pixelSize: 11
                        font.bold: true
                    }

                    MouseArea {
                        id: slayMa
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: encRoot.sel !== null
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: encRoot.host.slaySelectedProc()
                    }
                }
            }
        }
    }

    component StatKey: Text {
        Layout.preferredWidth: 92
        textFormat: Text.PlainText
        renderType: Text.QtRendering
        color: "#9b8fa8"
        font.family: encRoot.host.fontMono
        font.pixelSize: 10
    }

    component StatVal: Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        renderType: Text.QtRendering
        color: "#f0e3c8"
        font.family: encRoot.host.fontMono
        font.pixelSize: 10
        font.bold: true
        elide: Text.ElideRight
    }

    component CmdBtn: Rectangle {
        id: cb
        property string label: ""
        property bool active: false
        property bool enabledState: true
        signal triggered()

        Layout.fillWidth: true
        Layout.preferredHeight: 30
        color: cb.active ? "#31283e" : (cbMa.containsMouse && cb.enabledState ? "#251f30" : "#181420")
        border.width: 1
        border.color: (cb.active || (cbMa.containsMouse && cb.enabledState)) ? "#f0b64d" : "#362f42"
        opacity: cb.enabledState ? 1.0 : 0.45

        Text {
            anchors.centerIn: parent
            text: cb.label
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: (cb.active || (cbMa.containsMouse && cb.enabledState)) ? "#f0b64d" : "#f0e3c8"
            font.family: encRoot.host.fontMono
            font.pixelSize: 9
            font.bold: true
        }

        MouseArea {
            id: cbMa
            anchors.fill: parent
            hoverEnabled: true
            enabled: cb.enabledState
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: cb.triggered()
        }
    }
}
