// =========================================================================
// [UI] DEVX FILE MANAGER — LEFT BOOKMARKS & CLIPBOARD DOCK
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

Rectangle {
    id: placesPane
    required property var host
    readonly property var root: host
                        Layout.preferredWidth: 210
                        Layout.fillHeight: true
                        radius: root.r(18)
                        color: root.glass(root.cSurface, 0.52)
                        border.width: 2
                        border.color: root.cMangaBorder
                        clip: true

                        // Манга-скринтон (растровые точки на фоне левого фрейма)
                        Canvas {
                            id: sidebarHalftone
                            anchors.fill: parent
                            visible: !root.perfMode
                            opacity: 0.045
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                const tc = root.cText
                                ctx.fillStyle = Qt.rgba(tc.r, tc.g, tc.b, 1.0).toString()
                                for (let y = 6; y < height; y += 9) {
                                    const shift = ((y / 9) % 2) * 4
                                    for (let x = 6 + shift; x < width; x += 9) {
                                        ctx.beginPath()
                                        ctx.arc(x, y, 1.15, 0, Math.PI * 2)
                                        ctx.fill()
                                    }
                                }
                            }
                            Connections {
                                target: root
                                function onCTextChanged() { sidebarHalftone.requestPaint() }
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 10
                                Layout.rightMargin: 8
                                Layout.topMargin: 4
                                Layout.bottomMargin: 4

                                Text {
                                    text: "PLACES"
                                    color: root.cTextDim
                                    font.family: root.fontUi
                                    font.pixelSize: root.fs(10)
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    visible: root.selectedPaths.length > 0
                                    text: "MARKED: " + root.selectedPaths.length
                                    color: root.accent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: root.fs(9)
                                    font.bold: true
                                }
                            }

                            Repeater {
                                model: root.bookmarks
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: Math.round(35 * root.densK)
                                    radius: root.r(15)
                                    readonly property bool active: root.currentPath === modelData.path
                                    color: active ? (root.selKind === "fill" ? root.accent : root.glass(root.accent, 0.16))
                                                  : (bmMouse.containsMouse ? root.glass(root.cText, 0.06) : "transparent")
                                    border.width: (active && root.selKind === "outline") ? 1 : 0
                                    border.color: root.accent
                                    scale: bmMouse.pressed ? 0.96 : ((root.hoverFx && bmMouse.containsMouse && !active) ? 1.02 : 1.0)
                                    Behavior on color { ColorAnimation { duration: root.dur(140) } }
                                    Behavior on scale { NumberAnimation { duration: root.dur(140); easing.type: root.easeEmph; easing.overshoot: root.overshoot } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        spacing: 10
                                        Text {
                                            text: modelData.icon
                                            color: active ? (root.selKind === "fill" ? root.onAccent : root.accent) : root.cTextDim
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(13)
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            elide: Text.ElideRight
                                            color: active ? (root.selKind === "fill" ? root.onAccent : root.accent) : root.cText
                                            font.family: root.fontUi
                                            font.pixelSize: root.fs(12)
                                            font.bold: active
                                        }
                                    }
                                    MouseArea {
                                        id: bmMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.searchQuery = ""
                                            root.loadDirectory(modelData.path, true, 1)
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Интерактивный док буфера обмена (Copy/Cut + Paste Here)
                            Rectangle {
                                visible: root.clipboardPaths.length > 0
                                Layout.fillWidth: true
                                height: 82
                                radius: root.r(15)
                                color: root.clipboardMode === "cut" ? root.glass(root.cGold, 0.15) : root.glass(root.accent, 0.15)
                                border.width: 1
                                border.color: root.clipboardMode === "cut" ? root.glass(root.cGold, 0.55) : root.glass(root.accent, 0.55)

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 9
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: root.clipboardMode === "cut" ? "ゴゴゴ CUT (" + root.clipboardPaths.length + ")" : "COPY (" + root.clipboardPaths.length + ")"
                                            color: root.clipboardMode === "cut" ? root.cGold : root.accent
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: "\uf00d"
                                            color: root.cTextDim
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(10)
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.clipboardPaths = []
                                                    root.clipboardMode = ""
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: root.clipboardPaths.length === 1
                                              ? root.clipboardPaths[0].split("/").pop()
                                              : (root.clipboardPaths[0].split("/").pop() + " +" + (root.clipboardPaths.length - 1))
                                        elide: Text.ElideRight
                                        color: root.cText
                                        font.family: root.fontUi
                                        font.pixelSize: root.fs(11)
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 24
                                        radius: root.r(8)
                                        color: pasteDockM.containsMouse ? root.accent : root.glass(root.accent, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: "PASTE HERE (Ctrl+V)"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: root.fs(9)
                                            font.bold: true
                                            color: pasteDockM.containsMouse ? root.onAccent : root.accent
                                        }
                                        MouseArea {
                                            id: pasteDockM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.pasteClipboard(false)
                                        }
                                    }
                                }
                            }
                        }
                    }

