import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "media"
    property string icon: "󰎆"
    property string label: "MEDIA"
    property bool expanded: false
    property real expandedHeight: 114
    signal requestCollapse()

    function onMiddleAction() {
        SystemState.togglePlayPause();
    }

    property Component compactView: Row {
        spacing: 6
        Text {
            width: Math.min(150, implicitWidth)
            elide: Text.ElideRight
            text: SystemState.activeTrackPlaying ? SystemState.activeTrackTitle : "NO MEDIA"
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: SystemState.activeTrackPlaying ? Theme.textPrimary : Theme.textSecondary
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: SystemState.activeTrackPlaying
            width: 24
            height: 3
            radius: 1.5
            color: Theme.bgElevated
            Rectangle {
                width: parent.width * SystemState.activeTrackRatio
                height: parent.height
                radius: 1.5
                color: Theme.accentPrimary
            }
        }
    }

    property Component expandedView: RowLayout {
        anchors.fill: parent
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48
            radius: 8
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault
            clip: true
            Image {
                anchors.fill: parent
                source: SystemState.activeTrackArt
                fillMode: Image.PreserveAspectCrop
            }
            Text {
                anchors.centerIn: parent
                visible: SystemState.activeTrackArt === ""
                text: "󰎆"
                font.family: Theme.fontMono
                font.pixelSize: 18
                color: Theme.accentPrimary
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            Text {
                Layout.fillWidth: true
                text: SystemState.activeTrackTitle || "No Active Track"
                font.family: Theme.fontDisplay
                font.pixelSize: 11
                font.bold: true
                color: Theme.textPrimary
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                text: SystemState.activeTrackArtist || "Idle"
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: Theme.textSecondary
                elide: Text.ElideRight
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 3
                radius: 1.5
                color: Theme.bgElevated
                Rectangle {
                    width: parent.width * SystemState.activeTrackRatio
                    height: parent.height
                    radius: 1.5
                    color: Theme.accentPrimary
                }
            }
        }

        Row {
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "⏮"
                font.pixelSize: 12
                color: Theme.textPrimary
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemState.prevTrack() }
            }
            Rectangle {
                width: 28; height: 28; radius: 14
                color: Theme.accentPrimary
                Text {
                    anchors.centerIn: parent
                    text: SystemState.activeTrackPlaying ? "⏸" : "▶"
                    font.pixelSize: 10
                    color: Theme.bgBase
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemState.togglePlayPause() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "⏭"
                font.pixelSize: 12
                color: Theme.textPrimary
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: SystemState.nextTrack() }
            }
        }
    }
}