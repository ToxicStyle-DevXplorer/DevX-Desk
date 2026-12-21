// =========================================================================
// [UI] DEVX YOUTUBE — KEYBINDINGS MODAL OVERLAY
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

            Rectangle {
    required property var host
                anchors.fill: parent
                visible: host.keybindsOpen
                radius: host.r(22)
                color: Qt.alpha(host.cBgBase, 0.72)
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        host.capturingAction = "";
                        host.keybindsOpen = false;
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 440
                    height: 540
                    radius: host.r(18)
                    color: Qt.alpha(host.cBgCard, 0.85)
                    border.width: 1
                    border.color: Qt.alpha(host.cAccent, 0.38)
                    MouseArea {
                        anchors.fill: parent
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "󰌌  KEYBINDS"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(13)
                                font.bold: true
                                color: host.cText
                            }
                            Item {
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                height: 26
                                width: rstTxt.implicitWidth + 14
                                radius: host.r(8)
                                color: Qt.alpha(host.cBgBase, 0.55)
                                border.width: 1
                                border.color: Qt.alpha(host.cBorder, 0.38)
                                Text {
                                    id: rstTxt
                                    anchors.centerIn: parent
                                    text: "Reset"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(10)
                                    color: host.cSubtext
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: host.saveKeybinds(Object.assign({}, host.defaultKeybinds))
                                }
                            }
                            Rectangle {
                                width: 26
                                height: 26
                                radius: host.r(8)
                                color: Qt.alpha("#f38ba8", 0.2)
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(12)
                                    color: "#f38ba8"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        host.capturingAction = "";
                                        host.keybindsOpen = false;
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: host.keybindConflict !== ""
                            Layout.fillWidth: true
                            Layout.preferredHeight: conflictTxt.implicitHeight + 10
                            radius: host.r(8)
                            color: Qt.alpha("#ef4444", 0.2)
                            border.width: 1
                            border.color: Qt.alpha("#ef4444", 0.65)
                            Text {
                                id: conflictTxt
                                anchors.fill: parent
                                anchors.margins: 5
                                wrapMode: Text.Wrap
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: host.fs(10)
                                color: "#ff97a1"
                                text: host.keybindConflict
                            }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6
                            clip: true
                            model: [
                                {
                                    key: "play",
                                    label: "Watch Inline (Sidebar)"
                                },
                                {
                                    key: "pip",
                                    label: "External MPV (PiP)"
                                },
                                {
                                    key: "audio",
                                    label: "External MPV (Audio)"
                                },
                                {
                                    key: "download",
                                    label: "Download MP4"
                                },
                                {
                                    key: "browser",
                                    label: "Open in Browser"
                                },
                                {
                                    key: "search",
                                    label: "Focus Search"
                                },
                                {
                                    key: "pin",
                                    label: "Pin Overlay"
                                },
                                {
                                    key: "toggleSidebar",
                                    label: "Toggle Left Panel"
                                },
                                {
                                    key: "togglePreview",
                                    label: "Toggle Preview Panel"
                                }
                            ]
                            delegate: Rectangle {
                                width: ListView.view.width
                                height: 34
                                radius: host.r(10)
                                required property var modelData
                                property bool isCap: host.capturingAction === modelData.key
                                property bool isDup: {
                                    const cur = String(host.keybinds[modelData.key] || "").toUpperCase();
                                    if (!cur) return false;
                                    let hits = 0;
                                    const keys = Object.keys(host.keybinds || {});
                                    for (let i = 0; i < keys.length; i++) {
                                        if (String(host.keybinds[keys[i]] || "").toUpperCase() === cur) hits++;
                                    }
                                    return hits > 1;
                                }
                                color: isCap ? Qt.alpha(host.cAccent, 0.22) : (isDup ? Qt.alpha("#ef4444", 0.16) : Qt.alpha(host.cBgBase, 0.45))
                                border.width: 1
                                border.color: isCap ? host.cAccent : (isDup ? "#ef4444" : Qt.alpha(host.cBorder, 0.35))
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: host.fs(11)
                                        color: host.cText
                                    }
                                    Rectangle {
                                        height: 22
                                        width: kbVal.implicitWidth + 14
                                        radius: host.r(6)
                                        color: isCap ? host.cAccent : Qt.alpha(host.cBgCard, 0.7)
                                        Text {
                                            id: kbVal
                                            anchors.centerIn: parent
                                            text: isCap ? "Press key..." : (host.keybinds[modelData.key] || "")
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(10)
                                            font.bold: true
                                            color: isCap ? host.onAccent : host.cAccent
                                        }
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: host.capturingAction = modelData.key
                                }
                            }
                        }

                        // Секция хоткеев читалки и переключения вселенных
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: readerKbCol.implicitHeight + 12
                            radius: host.r(10)
                            color: Qt.alpha(host.cBgBase, 0.42)
                            border.width: 1
                            border.color: Qt.alpha(host.cBorder, 0.32)
                            ColumnLayout {
                                id: readerKbCol
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 3
                                Text {
                                    text: "READER & UNIVERSE SHORTCUTS"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(9)
                                    font.bold: true
                                    color: host.cAccent
                                }
                                Text {
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(9)
                                    color: host.cSubtext
                                    text: "1–5 / Ctrl+Tab: Switch universe  •  Space/PgDn/J: Next  •  Shift+Space/PgUp/K: Prev  •  H/L: Page  •  [/]: Chapter  •  F: Zen Fullscreen  •  M: Mark Read  •  0: Reset Zoom"
                                }
                            }
                        }
                    }
                }
            }

