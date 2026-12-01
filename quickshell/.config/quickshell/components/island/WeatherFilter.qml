import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "weather"
    property string icon: "󰖕"
    property string label: "WEATHER"
    property bool expanded: false
    property real expandedHeight: 108
    signal requestCollapse()

    function onMiddleAction() {
        SystemState.refreshWeather();
    }

    property Component compactView: Text {
        text: SystemState.weatherTemp + " · " + SystemState.weatherCond + " · " + SystemState.rainChance + "%"
        font.family: Theme.fontMono
        font.pixelSize: 10
        font.bold: true
        color: Theme.textPrimary
    }

    property Component expandedView: RowLayout {
        anchors.fill: parent
        Column {
            spacing: 2
            Text {
                text: SystemState.weatherCity + " · " + SystemState.weatherTemp
                font.family: Theme.fontMono
                font.pixelSize: 15
                font.bold: true
                color: Theme.textPrimary
            }
            Text {
                text: SystemState.weatherCond + " (" + SystemState.weatherHighLow + ") · Rain " + SystemState.rainChance + "%"
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: Theme.textSecondary
            }
        }
        Item { Layout.fillWidth: true }
        Rectangle {
            Layout.preferredHeight: 30
            Layout.preferredWidth: 72
            radius: 8
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault
            Text {
                anchors.centerIn: parent
                text: "REFRESH"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: Theme.accentPrimary
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemState.refreshWeather()
            }
        }
    }
}