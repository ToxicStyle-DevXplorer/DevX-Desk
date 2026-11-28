import QtQuick
import "../../theme"

Column {
    anchors.fill: parent
    spacing: 4

    property string timeStr: Qt.formatTime(new Date(), "HH:mm")
    property string dateStr: Qt.formatDate(new Date(), "ddd, dd MMM").toUpperCase()

    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: {
            parent.timeStr = Qt.formatTime(new Date(), "HH:mm");
            parent.dateStr = Qt.formatDate(new Date(), "ddd, dd MMM").toUpperCase();
        }
    }

    Text {
        text: parent.timeStr
        color: Theme.textPrimary
        font.family: Theme.fontDisplay
        font.pixelSize: 34
        font.bold: true
    }
    Text {
        text: parent.dateStr
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: 11
    }
}
