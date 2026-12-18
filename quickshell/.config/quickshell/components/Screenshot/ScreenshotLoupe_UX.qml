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
    readonly property var root: host
        id: loupeCard
        visible: !root.actionRunning && root.showLoupe && root.pointerInside && root.dragAction === "none"
                 && (root.mode === "color" || (root.mode === "region" && !root.hasSelection))
                 && root.loupePixels.length === 81
        x: (root.curX + 150 > root.width) ? (root.curX - 134) : (root.curX + 20)
        y: (root.curY + 170 > root.height) ? (root.curY - 154) : (root.curY + 20)
        width: 114
        height: 140
        radius: root.pillRadius
        color: root.bgCard
        border.width: 1
        border.color: root.borderCard

        Column {
            anchors.centerIn: parent
            spacing: 7

            Rectangle {
                width: 99
                height: 99
                radius: Math.max(6, root.pillRadius - 4)
                clip: true
                border.width: 1
                border.color: root.borderCard

                Grid {
                    anchors.fill: parent
                    columns: 9
                    rows: 9
                    Repeater {
                        model: root.loupePixels
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            width: 11
                            height: 11
                            color: modelData
                            border.width: index === 40 ? 1.5 : 0
                            border.color: index === 40 ? root.accent : "transparent"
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
                    color: root.pickedColor
                    border.width: 1
                    border.color: root.borderCard
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.pickedHex
                    font { family: Theme.fontMono; pixelSize: 11; bold: true }
                    color: root.fg
                }
            }
        }
    }

