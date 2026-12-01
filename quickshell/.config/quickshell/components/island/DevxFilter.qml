import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "devx"
    property string icon: "󰨞"
    property string label: "DEVX"
    property bool expanded: false
    property real expandedHeight: 108
    signal requestCollapse()

    function onMiddleAction() {
        SystemState.toggleWallpaperPicker();
    }

    property Component compactView: Text {
        text: "DEVX · " + (SystemState.gitDirty ? "UNCOMMITTED" : "SYNCED") +
              (SystemState.micActive ? " · MIC" : "")
        font.family: Theme.fontMono
        font.pixelSize: 10
        font.bold: true
        color: SystemState.gitDirty ? "#e0af68" : Theme.textPrimary
    }

    property Component expandedView: RowLayout {
        anchors.fill: parent
        spacing: 8

        Column {
            Layout.fillWidth: true
            spacing: 2
            Text {
                text: "DEVX-DESK REPO"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: Theme.accentPrimary
            }
            Text {
                text: (SystemState.gitDirty ? "Uncommitted changes" : "Working tree clean") +
                      (SystemState.micActive ? " · MIC LIVE" : "")
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: SystemState.gitDirty ? "#e0af68" : Theme.textSecondary
            }
        }

        Rectangle {
            Layout.preferredHeight: 30
            Layout.preferredWidth: 64
            radius: 8
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault
            Text {
                anchors.centerIn: parent
                text: "WALLS"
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
                    SystemState.toggleWallpaperPicker();
                }
            }
        }

        Rectangle {
            Layout.preferredHeight: 30
            Layout.preferredWidth: 64
            radius: 8
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault
            Text {
                anchors.centerIn: parent
                text: "RELOAD"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: Theme.textPrimary
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemState.runQuickAction("reload")
            }
        }
    }
}