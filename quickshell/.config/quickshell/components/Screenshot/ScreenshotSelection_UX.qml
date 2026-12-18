// =========================================================================
// [UX] DEVX SCREENSHOT — SELECTION FRAME, HANDLES & DIMENSION BADGE
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

    Item {
    required property var host
        id: selectionBox
        visible: !host.actionRunning && host.hasSelection && host.selW > 1 && host.selH > 1
        x: host.selX
        y: host.selY
        width: host.selW
        height: host.selH

        Behavior on x { enabled: host.mode === "window" && !host.windowLocked && host.dur(70) > 0; NumberAnimation { duration: host.dur(75); easing.type: Easing.OutCubic } }
        Behavior on y { enabled: host.mode === "window" && !host.windowLocked && host.dur(70) > 0; NumberAnimation { duration: host.dur(75); easing.type: Easing.OutCubic } }
        Behavior on width { enabled: host.mode === "window" && !host.windowLocked && host.dur(70) > 0; NumberAnimation { duration: host.dur(75); easing.type: Easing.OutCubic } }
        Behavior on height { enabled: host.mode === "window" && !host.windowLocked && host.dur(70) > 0; NumberAnimation { duration: host.dur(75); easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            color: "transparent"
            radius: host.mode === "window" ? host.pillRadius + 2 : 3
            border.width: 3
            border.color: Qt.rgba(host.accent.r, host.accent.g, host.accent.b, 0.30)
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            radius: host.mode === "window" ? host.pillRadius : 0
            border.width: 2
            border.color: host.accent
        }

        Repeater {
            model: (host.mode === "region" && host.selW > 16 && host.selH > 16) ? [
                { rx: 0,   ry: 0   },
                { rx: 0.5, ry: 0   },
                { rx: 1,   ry: 0   },
                { rx: 1,   ry: 0.5 },
                { rx: 1,   ry: 1   },
                { rx: 0.5, ry: 1   },
                { rx: 0,   ry: 1   },
                { rx: 0,   ry: 0.5 }
            ] : []
            delegate: Rectangle {
                required property var modelData
                width: 10
                height: 10
                radius: 5
                x: selectionBox.width * modelData.rx - width / 2
                y: selectionBox.height * modelData.ry - height / 2
                color: "#FFFFFF"
                border.width: 2
                border.color: host.accent
            }
        }

        Rectangle {
            id: dimBadge
            readonly property var imgRect: host.scaleRectToImage(host.selX, host.selY, host.selW, host.selH)
            height: 28
            width: dimRow.implicitWidth + 18
            radius: Math.min(10, host.pillRadius)
            color: host.bgCard
            border.width: 1
            border.color: host.borderCard
            x: Math.max(4, Math.min(host.width - width - 4 - selectionBox.x, 0))
            y: selectionBox.y > 38 ? -34 : 10
            visible: host.showDimensionBadge && host.mode !== "screen"

            Row {
                id: dimRow
                anchors.centerIn: parent
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7
                    height: 7
                    radius: 3.5
                    color: host.accent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    font { family: Theme.fontMono; pixelSize: 11; bold: true }
                    color: host.fg
                    text: (host.mode === "window" && host.activeWinName !== "" ? (host.activeWinName + " · ") : "")
                          + dimBadge.imgRect.w + " × " + dimBadge.imgRect.h
                }
            }
        }
    }

