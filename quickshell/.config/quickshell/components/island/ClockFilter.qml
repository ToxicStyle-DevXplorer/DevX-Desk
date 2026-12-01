import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "clock"
    property string icon: "󰥔"
    property string label: "CLOCK"
    property bool expanded: false
    property real expandedHeight: 108
    property date now: new Date()
    signal requestCollapse()

    function onMiddleAction() {
        SystemState.toggleControlCenter();
    }

    property Component compactView: Text {
        text: Qt.formatTime(root.now, SystemState.cfgTime24h ? "HH:mm:ss" : "hh:mm AP")
        font.family: Theme.fontMono
        font.pixelSize: 11
        font.bold: true
        color: Theme.textPrimary
    }

    property Component expandedView: RowLayout {
        anchors.fill: parent
        Column {
            spacing: 2
            Text {
                text: Qt.formatTime(root.now, SystemState.cfgTime24h ? "HH:mm:ss" : "hh:mm:ss AP")
                font.family: Theme.fontMono
                font.pixelSize: 22
                font.bold: true
                color: Theme.textPrimary
            }
            Text {
                text: Qt.formatDate(root.now, "dddd, d MMMM yyyy")
                font.family: Theme.fontDisplay
                font.pixelSize: 10
                color: Theme.textSecondary
            }
        }
        Item { Layout.fillWidth: true }
        Rectangle {
            Layout.preferredHeight: 30
            Layout.preferredWidth: 104
            radius: 8
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault
            Text {
                anchors.centerIn: parent
                text: "CONTROL CENTER"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: Theme.accentPrimary
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.requestCollapse();
                    SystemState.toggleControlCenter();
                }
            }
        }
    }
}