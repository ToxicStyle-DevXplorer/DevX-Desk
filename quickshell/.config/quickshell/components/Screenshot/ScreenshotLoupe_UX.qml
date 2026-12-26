// =========================================================================
// [UX] DEVX SCREENSHOT — 9x9 GPU PIXEL MAGNIFIER LOUPE
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

Rectangle {
    id: loupeCard
    required property var host

    readonly property int clipX: Math.max(0, Math.min(host.imgWidth - 9, host.samplePx - 4))
    readonly property int clipY: Math.max(0, Math.min(host.imgHeight - 9, host.samplePy - 4))
    readonly property real posX: (host.curX + 150 > host.width) ? (host.curX - 134) : (host.curX + 20)
    readonly property real posY: (host.curY + 170 > host.height) ? (host.curY - 154) : (host.curY + 20)

    visible: !host.actionRunning && host.showLoupe && host.pointerInside && host.dragAction === "none"
             && (host.mode === "color" || (host.mode === "region" && !host.hasSelection))

    x: 0
    y: 0
    transform: Translate {
        x: Math.round(loupeCard.posX)
        y: Math.round(loupeCard.posY)
    }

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
            radius: Math.max(6, loupeCard.host.pillRadius - 4)
            clip: true
            color: loupeCard.host.bgSubtle
            border.width: 1
            border.color: loupeCard.host.borderCard

            // Pure GPU 9x9 pixel zoom via Qt 6 sourceClipRect (0 CPU, 1 texture)
            Image {
                anchors.fill: parent
                source: loupeCard.visible ? "file:///tmp/devx-shot-freeze.png" : ""
                smooth: false
                cache: false
                asynchronous: true
                fillMode: Image.Stretch
                sourceClipRect: Qt.rect(loupeCard.clipX, loupeCard.clipY, 9, 9)
            }

            // Center 11x11 pixel reticle
            Rectangle {
                x: (loupeCard.host.samplePx - loupeCard.clipX) * 11
                y: (loupeCard.host.samplePy - loupeCard.clipY) * 11
                width: 11
                height: 11
                color: "transparent"
                border.width: 1.5
                border.color: loupeCard.host.accent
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
                color: loupeCard.host.pickedColor
                border.width: 1
                border.color: loupeCard.host.borderCard
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: loupeCard.host.pickedHex
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.bold: true
                color: loupeCard.host.fg
            }
        }
    }
}
