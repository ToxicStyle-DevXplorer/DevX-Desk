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
        spacing: 12

        Repeater {
            model: [
                { "k": "CPU",  "v": SystemState.cpuUsage + "%",       "s": SystemState.cpuTemp + "°C" },
                { "k": "RAM",  "v": SystemState.ramPercent + "%",     "s": SystemState.ramUsedGb + " GB" },
                { "k": "DISK", "v": SystemState.diskPercent + "%",    "s": "ROOT" },
                { "k": "BAT",  "v": SystemState.batteryPercent + "%", "s": SystemState.batteryStatus }
            ]
            delegate: Column {
                Layout.fillWidth: true
                spacing: 1
                Text { text: modelData.k; font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textSecondary }
                Text { text: modelData.v; font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true; color: Theme.accentPrimary }
                Text { text: modelData.s; font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textPrimary }
            }
        }

        Rectangle {
            Layout.preferredHeight: 30
            Layout.preferredWidth: 54
            radius: 8
            color: Theme.bgElevated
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
