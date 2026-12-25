// =========================================================================
// [UX] DEVX SCREENSHOT — SELECTION FRAME, HANDLES & DIMENSION BADGE
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

Item {
    id: selectionBox
    required property var host

    readonly property var handleCoords: [
        { "rx": 0,   "ry": 0   },
        { "rx": 0.5, "ry": 0   },
        { "rx": 1,   "ry": 0   },
        { "rx": 1,   "ry": 0.5 },
        { "rx": 1,   "ry": 1   },
        { "rx": 0.5, "ry": 1   },
        { "rx": 0,   "ry": 1   },
        { "rx": 0,   "ry": 0.5 }
    ]

    readonly property bool winAnimOn: host.mode === "window" && !host.windowLocked && host.dur(70) > 0

    visible: !host.actionRunning && host.hasSelection && host.selW > 1 && host.selH > 1
    x: host.selX
    y: host.selY
    width: host.selW
    height: host.selH

    Behavior on x { enabled: selectionBox.winAnimOn; NumberAnimation { duration: selectionBox.host.dur(75); easing.type: Easing.OutCubic } }
    Behavior on y { enabled: selectionBox.winAnimOn; NumberAnimation { duration: selectionBox.host.dur(75); easing.type: Easing.OutCubic } }
    Behavior on width { enabled: selectionBox.winAnimOn; NumberAnimation { duration: selectionBox.host.dur(75); easing.type: Easing.OutCubic } }
    Behavior on height { enabled: selectionBox.winAnimOn; NumberAnimation { duration: selectionBox.host.dur(75); easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        color: "transparent"
        radius: selectionBox.host.mode === "window" ? selectionBox.host.pillRadius + 2 : 3
        border.width: 3
        border.color: selectionBox.host.cSelGlow
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        radius: selectionBox.host.mode === "window" ? selectionBox.host.pillRadius : 0
        border.width: 2
        border.color: selectionBox.host.accent
    }

    // Static 8 resize handles (never destroyed/recreated while dragging)
    Item {
        anchors.fill: parent
        visible: selectionBox.host.mode === "region" && selectionBox.host.selW > 16 && selectionBox.host.selH > 16

        Repeater {
            model: selectionBox.handleCoords
            delegate: Rectangle {
                required property var modelData
                width: 10
                height: 10
                radius: 5
                x: selectionBox.width * modelData.rx - 5
                y: selectionBox.height * modelData.ry - 5
                color: "#FFFFFF"
                border.width: 2
                border.color: selectionBox.host.accent
            }
        }
    }

    Rectangle {
        id: dimBadge
        readonly property int imgW: Math.max(1, Math.round(selectionBox.host.selW * selectionBox.host.scaleX))
        readonly property int imgH: Math.max(1, Math.round(selectionBox.host.selH * selectionBox.host.scaleY))
        height: 28
        width: dimRow.implicitWidth + 18
        radius: Math.min(10, selectionBox.host.pillRadius)
        color: selectionBox.host.bgCard
        border.width: 1
        border.color: selectionBox.host.borderCard
        x: Math.max(4, Math.min(selectionBox.host.width - width - 4 - selectionBox.x, 0))
        y: selectionBox.y > 38 ? -34 : 10
        visible: selectionBox.host.showDimensionBadge && selectionBox.host.mode !== "screen"

        Row {
            id: dimRow
            anchors.centerIn: parent
            spacing: 6

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                radius: 3.5
                color: selectionBox.host.accent
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.bold: true
                color: selectionBox.host.fg
                text: (selectionBox.host.mode === "window" && selectionBox.host.activeWinName !== ""
                       ? (selectionBox.host.activeWinName + " · ") : "")
                      + dimBadge.imgW + " × " + dimBadge.imgH
            }
        }
    }
}
