import QtQuick
import "../../theme"

Column {
    id: root
    anchors.fill: parent
    spacing: 8
    property int seconds: 1500
    property bool active: false

    Timer {
        interval: 1000; running: root.active && root.seconds > 0; repeat: true
        onTriggered: root.seconds--
    }

    Text {
        text: "FOCUS SESSION"
        color: Theme.accentPrimary
        font.family: Theme.fontMono
        font.pixelSize: 10
        font.bold: true
    }
    Text {
        text: Math.floor(root.seconds / 60) + ":" + String(root.seconds % 60).padStart(2, "0")
        color: Theme.textPrimary
        font.family: Theme.fontDisplay
        font.pixelSize: 28
        font.bold: true
    }
    Rectangle {
        width: 76; height: 22; radius: 6
        color: Theme.bgElevated
        Text {
            anchors.centerIn: parent
            text: root.active ? "PAUSE" : "START"
            color: Theme.textPrimary
            font.family: Theme.fontMono
            font.pixelSize: 10
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.active = !root.active
        }
    }
}
