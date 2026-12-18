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
                        Layout.preferredWidth: 210
                        Layout.fillHeight: true
                        radius: host.r(18)
                        color: host.glass(host.cSurface, 0.52)
                        border.width: 2
                        border.color: host.cMangaBorder
                        clip: true

                        // Манга-скринтон (растровые точки на фоне левого фрейма)
                        Canvas {
                            id: sidebarHalftone
                            anchors.fill: parent
                            visible: !host.perfMode
                            opacity: 0.045
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                const tc = host.cText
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
                                target: host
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
                                    color: host.cTextDim
                                    font.family: host.fontUi
                                    font.pixelSize: host.fs(10)
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    visible: host.selectedPaths.length > 0
                                    text: "MARKED: " + host.selectedPaths.length
                                    color: host.accent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: host.fs(9)
                                    font.bold: true
                                }
                            }

                            Repeater {
                                model: host.bookmarks
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: Math.round(35 * host.densK)
                                    radius: host.r(15)
                                    readonly property bool active: host.currentPath === modelData.path
                                    color: active ? (host.selKind === "fill" ? host.accent : host.glass(host.accent, 0.16))
                                                  : (bmMouse.containsMouse ? host.glass(host.cText, 0.06) : "transparent")
                                    border.width: (active && host.selKind === "outline") ? 1 : 0
                                    border.color: host.accent
                                    scale: bmMouse.pressed ? 0.96 : ((host.hoverFx && bmMouse.containsMouse && !active) ? 1.02 : 1.0)
                                    Behavior on color { ColorAnimation { duration: host.dur(140) } }
                                    Behavior on scale { NumberAnimation { duration: host.dur(140); easing.type: host.easeEmph; easing.overshoot: host.overshoot } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        spacing: 10
                                        Text {
                                            text: modelData.icon
                                            color: active ? (host.selKind === "fill" ? host.onAccent : host.accent) : host.cTextDim
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(13)
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            elide: Text.ElideRight
                                            color: active ? (host.selKind === "fill" ? host.onAccent : host.accent) : host.cText
                                            font.family: host.fontUi
                                            font.pixelSize: host.fs(12)
                                            font.bold: active
                                        }
                                    }
                                    MouseArea {
                                        id: bmMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            host.searchQuery = ""
                                            host.loadDirectory(modelData.path, true, 1)
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Интерактивный док буфера обмена (Copy/Cut + Paste Here)
                            Rectangle {
                                visible: host.clipboardPaths.length > 0
                                Layout.fillWidth: true
                                height: 82
                                radius: host.r(15)
                                color: host.clipboardMode === "cut" ? host.glass(host.cGold, 0.15) : host.glass(host.accent, 0.15)
                                border.width: 1
                                border.color: host.clipboardMode === "cut" ? host.glass(host.cGold, 0.55) : host.glass(host.accent, 0.55)

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 9
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: host.clipboardMode === "cut" ? "ゴゴゴ CUT (" + host.clipboardPaths.length + ")" : "COPY (" + host.clipboardPaths.length + ")"
                                            color: host.clipboardMode === "cut" ? host.cGold : host.accent
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(9)
                                            font.bold: true
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: "\uf00d"
                                            color: host.cTextDim
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(10)
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    host.clipboardPaths = []
                                                    host.clipboardMode = ""
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: host.clipboardPaths.length === 0
                                              ? ""
                                              : (host.clipboardPaths.length === 1
                                                 ? String(host.clipboardPaths[0] || "").split("/").pop()
                                                 : (String(host.clipboardPaths[0] || "").split("/").pop() + " +" + (host.clipboardPaths.length - 1)))
                                        elide: Text.ElideRight
                                        color: host.cText
                                        font.family: host.fontUi
                                        font.pixelSize: host.fs(11)
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 24
                                        radius: host.r(8)
                                        color: pasteDockM.containsMouse ? host.accent : host.glass(host.accent, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: "PASTE HERE (Ctrl+V)"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: host.fs(9)
                                            font.bold: true
                                            color: pasteDockM.containsMouse ? host.onAccent : host.accent
                                        }
                                        MouseArea {
                                            id: pasteDockM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: host.pasteClipboard(false)
                                        }
                                    }
                                }
                            }
                        }
                    }

