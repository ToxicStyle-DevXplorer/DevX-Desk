import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "system"
    property string icon: "󰍛"
    property string label: "SYSTEM"
    property bool expanded: false
    property real expandedHeight: 112
    signal requestCollapse()

    function onMiddleAction() {
        SystemState.openTaskManager();
    }

    property Component compactView: Text {
        text: "CPU " + SystemState.cpuUsage + "% · " + SystemState.cpuTemp + "°C · RAM " + SystemState.ramPercent + "%"
        font.family: Theme.fontMono
        font.pixelSize: 10
        font.bold: true
        color: SystemState.cpuTemp >= 85 ? "#ff5555" : Theme.textPrimary
    }

    property Component expandedView: RowLayout {
        anchors.fill: parent
        spacing: 8

        Repeater {
            model: [
                { "k": "CPU",  "v": SystemState.cpuUsage + "%",       "s": SystemState.cpuTemp + "°C" },
                { "k": "RAM",  "v": SystemState.ramPercent + "%",     "s": SystemState.ramUsedGb + " GB" },
                { "k": "DISK", "v": SystemState.diskPercent + "%",    "s": "ROOT" },
                { "k": "BAT",  "v": SystemState.batteryPercent + "%", "s": SystemState.batteryStatus }
            ]
            delegate: Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.borderDefault

                Column {
                    anchors.centerIn: parent
                    spacing: 1
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.k; font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textSecondary }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.v; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true; color: Theme.accentPrimary }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.s; font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textPrimary }
                }
            }
        }

        Rectangle {
            Layout.preferredHeight: 46
            Layout.preferredWidth: 50
            radius: 7
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.accentPrimary
            Text {
                anchors.centerIn: parent
                text: "BTOP"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: Theme.accentPrimary
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.requestCollapse();
                    SystemState.openTaskManager();
                }
            }
        }
    }
}