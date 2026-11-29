import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: hwOsdWindow

    visible: SystemState.hwOsdVisible || pill.opacity > 0.01
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
    }

    margins {
        top: 12
    }

    implicitWidth: 270
    implicitHeight: 50
    color: "transparent"

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: SystemState.hwOsdVisible ? 0 : -16
        opacity: SystemState.hwOsdVisible ? 1.0 : 0.0
        width: Math.max(190, Math.min(270, rowContent.implicitWidth + 28))
        height: 44
        radius: 22
        color: Theme.bgBase
        border.width: 1
        border.color: SystemState.hwOsdAlert ? "#ff5555" : Theme.accentPrimary
        antialiasing: true

        Behavior on y {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        RowLayout {
            id: rowContent
            anchors.centerIn: parent
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                radius: 13
                color: SystemState.hwOsdAlert ? "#ff5555" : Theme.accentPrimary

                Text {
                    anchors.centerIn: parent
                    text: SystemState.hwOsdIcon
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.bgBase
                }
            }

            Column {
                spacing: 1

                Text {
                    text: SystemState.hwOsdTitle
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.textPrimary
                }

                Text {
                    text: SystemState.hwOsdSub
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    color: Theme.textSecondary
                }
            }
        }
    }
}
