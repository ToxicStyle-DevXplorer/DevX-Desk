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
    readonly property var root: host
                anchors.fill: parent
                visible: root.keybindsOpen
                radius: root.r(22)
                color: Qt.alpha(root.cBgBase, 0.72)
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        root.capturingAction = "";
                        root.keybindsOpen = false;
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 420
                    height: 440
                    radius: root.r(18)
                    color: Qt.alpha(root.cBgCard, 0.85)
                    border.width: 1
                    border.color: Qt.alpha(root.cAccent, 0.38)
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
                                font.pixelSize: root.fs(13)
                                font.bold: true
                                color: root.cText
                            }
                            Item {
                                Layout.fillWidth: true
                            }
                            Rectangle {
                                height: 26
                                width: rstTxt.implicitWidth + 14
                                radius: root.r(8)
                                color: Qt.alpha(root.cBgBase, 0.55)
                                border.width: 1
                                border.color: Qt.alpha(root.cBorder, 0.38)
                                Text {
                                    id: rstTxt
                                    anchors.centerIn: parent
                                    text: "Reset"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(10)
                                    color: root.cSubtext
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.saveKeybinds(Object.assign({}, root.defaultKeybinds))
                                }
                            }
                            Rectangle {
                                width: 26
                                height: 26
                                radius: root.r(8)
                                color: Qt.alpha("#f38ba8", 0.2)
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(12)
                                    color: "#f38ba8"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.capturingAction = "";
                                        root.keybindsOpen = false;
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
                                radius: root.r(10)
                                required property var modelData
                                property bool isCap: root.capturingAction === modelData.key
                                color: isCap ? Qt.alpha(root.cAccent, 0.22) : Qt.alpha(root.cBgBase, 0.45)
                                border.width: 1
                                border.color: isCap ? root.cAccent : Qt.alpha(root.cBorder, 0.35)
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.fs(11)
                                        color: root.cText
                                    }
                                    Rectangle {
                                        height: 22
                                        width: kbVal.implicitWidth + 14
                                        radius: root.r(6)
                                        color: isCap ? root.cAccent : Qt.alpha(root.cBgCard, 0.7)
                                        Text {
                                            id: kbVal
                                            anchors.centerIn: parent
                                            text: isCap ? "Press key..." : (root.keybinds[modelData.key] || "")
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            font.bold: true
                                            color: isCap ? root.onAccent : root.cAccent
                                        }
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.capturingAction = modelData.key
                                }
                            }
                        }
                    }
                }
            }

