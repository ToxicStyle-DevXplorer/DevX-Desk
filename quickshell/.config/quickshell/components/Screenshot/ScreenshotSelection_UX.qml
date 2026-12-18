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
    readonly property var root: host
        id: selectionBox
        visible: !root.actionRunning && root.hasSelection && root.selW > 1 && root.selH > 1
        x: root.selX
        y: root.selY
        width: root.selW
        height: root.selH

        Behavior on x { enabled: root.mode === "window" && !root.windowLocked && root.dur(70) > 0; NumberAnimation { duration: root.dur(75); easing.type: Easing.OutCubic } }
        Behavior on y { enabled: root.mode === "window" && !root.windowLocked && root.dur(70) > 0; NumberAnimation { duration: root.dur(75); easing.type: Easing.OutCubic } }
        Behavior on width { enabled: root.mode === "window" && !root.windowLocked && root.dur(70) > 0; NumberAnimation { duration: root.dur(75); easing.type: Easing.OutCubic } }
        Behavior on height { enabled: root.mode === "window" && !root.windowLocked && root.dur(70) > 0; NumberAnimation { duration: root.dur(75); easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            color: "transparent"
            radius: root.mode === "window" ? root.pillRadius + 2 : 3
            border.width: 3
            border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.30)
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            radius: root.mode === "window" ? root.pillRadius : 0
            border.width: 2
            border.color: root.accent
        }

        Repeater {
            model: (root.mode === "region" && root.selW > 16 && root.selH > 16) ? [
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
                border.color: root.accent
            }
        }

        Rectangle {
            id: dimBadge
            readonly property var imgRect: root.scaleRectToImage(root.selX, root.selY, root.selW, root.selH)
            height: 28
            width: dimRow.implicitWidth + 18
            radius: Math.min(10, root.pillRadius)
            color: root.bgCard
            border.width: 1
            border.color: root.borderCard
            x: Math.max(4, Math.min(root.width - width - 4 - selectionBox.x, 0))
            y: selectionBox.y > 38 ? -34 : 10
            visible: root.showDimensionBadge && root.mode !== "screen"

            Row {
                id: dimRow
                anchors.centerIn: parent
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7
                    height: 7
                    radius: 3.5
                    color: root.accent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    font { family: Theme.fontMono; pixelSize: 11; bold: true }
                    color: root.fg
                    text: (root.mode === "window" && root.activeWinName !== "" ? (root.activeWinName + " · ") : "")
                          + dimBadge.imgRect.w + " × " + dimBadge.imgRect.h
                }
            }
        }
    }

