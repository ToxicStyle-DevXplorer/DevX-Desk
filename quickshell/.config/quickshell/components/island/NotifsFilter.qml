import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "notifs"
    property string icon: "󰂚"
    property string label: "ALERTS"
    property bool expanded: false
    signal requestCollapse()

    function onMiddleAction() {
        NotifService.toggleDnd();
    }

    property Component compactView: Text {
        text: NotifService.dndEnabled ? "DND ACTIVE" : ("ALERTS: " + NotifService.history.count)
        font.family: Theme.fontMono
        font.pixelSize: 10
        font.bold: true
        color: NotifService.history.count > 0 ? Theme.accentPrimary : Theme.textSecondary
    }

    property Component expandedView: RowLayout {
        anchors.fill: parent
        spacing: 8

        Column {
            Layout.fillWidth: true
            spacing: 2
            Text {
                text: "NOTIFICATIONS (" + NotifService.history.count + ")"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: Theme.accentPrimary
            }
            Text {
                width: 200
                elide: Text.ElideRight
                text: NotifService.history.count > 0
                      ? NotifService.history.get(0).summary
                      : "No recent notifications"
                font.family: Theme.fontDisplay
                font.pixelSize: 10
                color: Theme.textSecondary
            }
        }

        Rectangle {
            Layout.preferredHeight: 28
            Layout.preferredWidth: 56
            radius: 8
            color: NotifService.dndEnabled ? Theme.accentPrimary : Theme.bgElevated
            Text {
                anchors.centerIn: parent
                text: "DND"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: NotifService.dndEnabled ? Theme.bgBase : Theme.textPrimary
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: NotifService.toggleDnd() }
        }

        Rectangle {
            Layout.preferredHeight: 28
            Layout.preferredWidth: 56
            radius: 8
            color: Theme.bgElevated
            Text {
                anchors.centerIn: parent
                text: "OPEN"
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
                    SystemState.openControlCenterTab("notifs");
                }
            }
        }
    }
}
