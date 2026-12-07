import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

Rectangle {
    required property var devxRoot
    id: portsDrawer
    Layout.fillWidth: true
    Layout.preferredHeight: devxRoot.activeDrawer === "ports" ? 38 : 0
    visible: opacity > 0.01
    enabled: devxRoot.activeDrawer === "ports"
    opacity: devxRoot.activeDrawer === "ports" ? 1.0 : 0.0
    radius: 8
    color: Theme.bgElevated
    border.width: 1
    border.color: Theme.accentPrimary
    clip: true

    Behavior on opacity { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutCubic } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8; anchors.rightMargin: 8
        spacing: devxRoot.gridGap
        opacity: devxRoot.activeDrawer === "ports" ? 1.0 : 0.0
        transform: Translate {
            y: devxRoot.activeDrawer === "ports" ? 0 : -4
            Behavior on y { NumberAnimation { duration: devxRoot.animSmooth; easing.type: Easing.OutQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: devxRoot.animFast } }

        Text {
            text: "LISTEN:"
            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.accentPrimary
        }

        Text {
            visible: devxRoot.activeDevPortsModel.count === 0
            text: "NO DEV SERVERS ON 3000 / 5173 / 8000 / 8080"
            font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textSecondary
        }

        Repeater {
            model: devxRoot.activeDevPortsModel
            delegate: Rectangle {
                height: 24; width: portLbl.implicitWidth + 12; radius: 6
                color: portHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgCard
                border.width: 1; border.color: Theme.accentPrimary
                scale: portMa.pressed ? 0.92 : 1.0

                Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
                Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

                Text {
                    id: portLbl
                    anchors.centerIn: parent
                    text: ":" + model.portStr
                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textPrimary
                }

                HoverHandler { id: portHover }
                MouseArea {
                    id: portMa
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.RightButton) devxRoot.killDevPort(model.portStr);
                        else Quickshell.execDetached(["xdg-open", "http://localhost:" + model.portStr]);
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }
    }
}
