import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "pomo"
    property string icon: "󱎫"
    property string label: "FOCUS"
    property bool expanded: false
    signal requestCollapse()

    property int pomoSeconds: 25 * 60
    property bool pomoRunning: false
    property bool pomoBreak: false

    function onMiddleAction() {
        pomoRunning = !pomoRunning;
    }

    Timer {
        interval: 1000
        running: root.pomoRunning
        repeat: true
        onTriggered: {
            if (root.pomoSeconds > 0) {
                root.pomoSeconds--;
            } else {
                root.pomoBreak = !root.pomoBreak;
                root.pomoSeconds = root.pomoBreak ? (5 * 60) : (25 * 60);
                root.pomoRunning = false;
                SystemState.showHwOsd("󱎫", root.pomoBreak ? "BREAK TIME" : "FOCUS READY", "POMODORO", false);
            }
        }
    }

    property Component compactView: Text {
        text: (root.pomoBreak ? "BREAK " : "FOCUS ") + SystemState.formatTimeSec(root.pomoSeconds)
        font.family: Theme.fontMono
        font.pixelSize: 10
        font.bold: true
        color: root.pomoRunning ? Theme.accentPrimary : Theme.textPrimary
    }

    property Component expandedView: RowLayout {
        anchors.fill: parent
        spacing: 10

        Column {
            spacing: 1
            Text {
                text: root.pomoBreak ? "REST SESSION" : "DEEP FOCUS"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: Theme.accentPrimary
            }
            Text {
                text: SystemState.formatTimeSec(root.pomoSeconds)
                font.family: Theme.fontMono
                font.pixelSize: 20
                font.bold: true
                color: Theme.textPrimary
            }
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            Layout.preferredHeight: 30
            Layout.preferredWidth: 70
            radius: 8
            color: Theme.accentPrimary
            Text {
                anchors.centerIn: parent
                text: root.pomoRunning ? "PAUSE" : "START"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: Theme.bgBase
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pomoRunning = !root.pomoRunning
            }
        }

        Rectangle {
            Layout.preferredHeight: 30
            Layout.preferredWidth: 58
            radius: 8
            color: Theme.bgElevated
            Text {
                anchors.centerIn: parent
                text: "RESET"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: Theme.textPrimary
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.pomoRunning = false;
                    root.pomoBreak = false;
                    root.pomoSeconds = 25 * 60;
                }
            }
        }
    }
}
