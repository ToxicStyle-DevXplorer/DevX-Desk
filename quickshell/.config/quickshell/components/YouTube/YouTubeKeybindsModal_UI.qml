// =========================================================================
// [UI] DEVX YOUTUBE — KEYBINDINGS MODAL OVERLAY
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: kbModal
    required property var host
    anchors.fill: parent
    visible: host.keybindsOpen
    radius: host.r(22)
    color: Qt.alpha(host.cBgBase, 0.72)

    readonly property var kbItems: [
        { key: "play", label: "Watch Inline (Sidebar)" },
        { key: "pip", label: "External MPV (PiP)" },
        { key: "audio", label: "External MPV (Audio)" },
        { key: "download", label: "Download MP4" },
        { key: "browser", label: "Open in Browser" },
        { key: "search", label: "Focus Search" },
        { key: "pin", label: "Pin Overlay" },
        { key: "toggleSidebar", label: "Toggle Left Panel" },
        { key: "togglePreview", label: "Toggle Preview Panel" }
    ]

    readonly property var dupCounts: {
        const counts = {};
        const kb = host.keybinds || {};
        const keys = Object.keys(kb);
        for (let i = 0; i < keys.length; i++) {
            const v = String(kb[keys[i]] || "").toUpperCase();
            if (v)
                counts[v] = (counts[v] || 0) + 1;
        }
        return counts;
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: false
        onClicked: {
            kbModal.host.capturingAction = "";
            kbModal.host.keybindsOpen = false;
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: 440
        height: 540
        radius: kbModal.host.r(18)
        color: Qt.alpha(kbModal.host.cBgCard, 0.85)
        border.width: 1
        border.color: Qt.alpha(kbModal.host.cAccent, 0.38)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "󰌌  KEYBINDS"
                    textFormat: Text.PlainText
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: kbModal.host.fs(13)
                    font.bold: true
                    color: kbModal.host.cText
                }
                Item {
                    Layout.fillWidth: true
                }
                Rectangle {
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: rstTxt.implicitWidth + 14
                    radius: kbModal.host.r(8)
                    color: Qt.alpha(kbModal.host.cBgBase, 0.55)
                    border.width: 1
                    border.color: Qt.alpha(kbModal.host.cBorder, 0.38)
                    Text {
                        id: rstTxt
                        anchors.centerIn: parent
                        text: "Reset"
                        textFormat: Text.PlainText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: kbModal.host.fs(10)
                        color: kbModal.host.cSubtext
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: kbModal.host.saveKeybinds(Object.assign({}, kbModal.host.defaultKeybinds))
                    }
                }
                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: kbModal.host.r(8)
                    color: Qt.alpha("#f38ba8", 0.2)
                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        textFormat: Text.PlainText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: kbModal.host.fs(12)
                        color: "#f38ba8"
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            kbModal.host.capturingAction = "";
                            kbModal.host.keybindsOpen = false;
                        }
                    }
                }
            }

            Rectangle {
                visible: kbModal.host.keybindConflict !== ""
                Layout.fillWidth: true
                Layout.preferredHeight: conflictTxt.implicitHeight + 10
                radius: kbModal.host.r(8)
                color: Qt.alpha("#ef4444", 0.2)
                border.width: 1
                border.color: Qt.alpha("#ef4444", 0.65)
                Text {
                    id: conflictTxt
                    anchors.fill: parent
                    anchors.margins: 5
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: kbModal.host.fs(10)
                    color: "#ff97a1"
                    text: kbModal.host.keybindConflict
                }
            }

            ListView {
                id: kbList
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: kbModal.kbItems
                delegate: Rectangle {
                    id: kbRow
                    required property var modelData
                    width: kbList.width
                    height: 34
                    radius: kbModal.host.r(10)
                    readonly property bool isCap: kbModal.host.capturingAction === kbRow.modelData.key
                    readonly property string curVal: String(kbModal.host.keybinds[kbRow.modelData.key] || "").toUpperCase()
                    readonly property bool isDup: kbRow.curVal !== "" && (kbModal.dupCounts[kbRow.curVal] || 0) > 1
                    color: kbRow.isCap ? Qt.alpha(kbModal.host.cAccent, 0.22) : (kbRow.isDup ? Qt.alpha("#ef4444", 0.16) : Qt.alpha(kbModal.host.cBgBase, 0.45))
                    border.width: 1
                    border.color: kbRow.isCap ? kbModal.host.cAccent : (kbRow.isDup ? "#ef4444" : Qt.alpha(kbModal.host.cBorder, 0.35))
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        Text {
                            Layout.fillWidth: true
                            text: kbRow.modelData.label
                            textFormat: Text.PlainText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: kbModal.host.fs(11)
                            color: kbModal.host.cText
                        }
                        Rectangle {
                            Layout.preferredHeight: 22
                            Layout.preferredWidth: kbVal.implicitWidth + 14
                            radius: kbModal.host.r(6)
                            color: kbRow.isCap ? kbModal.host.cAccent : Qt.alpha(kbModal.host.cBgCard, 0.7)
                            Text {
                                id: kbVal
                                anchors.centerIn: parent
                                text: kbRow.isCap ? "Press key..." : (kbModal.host.keybinds[kbRow.modelData.key] || "")
                                textFormat: Text.PlainText
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: kbModal.host.fs(10)
                                font.bold: true
                                color: kbRow.isCap ? kbModal.host.onAccent : kbModal.host.cAccent
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: kbModal.host.capturingAction = kbRow.modelData.key
                    }
                }
            }

            // Секция хоткеев читалки и переключения вселенных
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: readerKbCol.implicitHeight + 12
                radius: kbModal.host.r(10)
                color: Qt.alpha(kbModal.host.cBgBase, 0.42)
                border.width: 1
                border.color: Qt.alpha(kbModal.host.cBorder, 0.32)
                ColumnLayout {
                    id: readerKbCol
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 3
                    Text {
                        text: "READER & UNIVERSE SHORTCUTS"
                        textFormat: Text.PlainText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: kbModal.host.fs(9)
                        font.bold: true
                        color: kbModal.host.cAccent
                    }
                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: kbModal.host.fs(9)
                        color: kbModal.host.cSubtext
                        text: "1–5 / Ctrl+Tab: Switch universe  •  Space/PgDn/J: Next  •  Shift+Space/PgUp/K: Prev  •  H/L: Page  •  [/]: Chapter  •  F: Zen Fullscreen  •  M: Mark Read  •  0: Reset Zoom"
                    }
                }
            }
        }
    }
}
