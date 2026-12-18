// =========================================================================
// [UX] DEVX SCREENSHOT — 9x9 PIXEL MAGNIFIER LOUPE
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
    required property var host
        id: loupeCard
        visible: !host.actionRunning && host.showLoupe && host.pointerInside && host.dragAction === "none"
                 && (host.mode === "color" || (host.mode === "region" && !host.hasSelection))
                 && host.loupePixels.length === 81
        x: (host.curX + 150 > host.width) ? (host.curX - 134) : (host.curX + 20)
        y: (host.curY + 170 > host.height) ? (host.curY - 154) : (host.curY + 20)
        width: 114
        height: 140
        radius: host.pillRadius
        color: host.bgCard
        border.width: 1
        border.color: host.borderCard

        Column {
            anchors.centerIn: parent
            spacing: 7

            Rectangle {
                width: 99
                height: 99
                radius: Math.max(6, host.pillRadius - 4)
                clip: true
                border.width: 1
                border.color: host.borderCard

                Grid {
                    anchors.fill: parent
                    columns: 9
                    rows: 9
                    Repeater {
                        model: host.loupePixels
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            width: 11
                            height: 11
                            color: modelData
                            border.width: index === 40 ? 1.5 : 0
                            border.color: index === 40 ? host.accent : "transparent"
                        }
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 13
                    height: 13
                    radius: 4
                    color: host.pickedColor
                    border.width: 1
                    border.color: host.borderCard
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: host.pickedHex
                    font { family: Theme.fontMono; pixelSize: 11; bold: true }
                    color: host.fg
                }
            }
        }
    }

