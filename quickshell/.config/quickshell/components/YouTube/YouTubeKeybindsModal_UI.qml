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
                    width: 420
                    height: 440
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
                                color: isCap ? Qt.alpha(host.cAccent, 0.22) : Qt.alpha(host.cBgBase, 0.45)
                                border.width: 1
                                border.color: isCap ? host.cAccent : Qt.alpha(host.cBorder, 0.35)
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
                    }
                }
            }

