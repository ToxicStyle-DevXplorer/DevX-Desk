pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../theme"

Rectangle {
    id: portsDrawer
    required property var devxRoot
    readonly property var sty: devxRoot.sty
    radius: portsDrawer.sty.rad(8)
    color: portsDrawer.sty.card
    border.width: 1
    border.color: portsDrawer.sty.accent
    clip: true

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8; anchors.rightMargin: 8
        spacing: portsDrawer.devxRoot.gridGap

        Text {
            text: "LISTEN:"
            textFormat: Text.PlainText
            font.family: portsDrawer.sty.fontMono; font.pixelSize: 8; font.bold: true; color: portsDrawer.sty.accent
        }

        Text {
            visible: portsDrawer.devxRoot.activeDevPortsModel.count === 0
            text: "NO DEV SERVERS ON 3000 / 5173 / 8000 / 8080"
            textFormat: Text.PlainText
            font.family: portsDrawer.sty.fontMono; font.pixelSize: 8; color: portsDrawer.sty.textDim
        }

        Repeater {
            model: portsDrawer.devxRoot.activeDevPortsModel
            delegate: Rectangle {
                id: portChip
                required property string portStr
                Layout.preferredHeight: 24
                Layout.preferredWidth: portLbl.implicitWidth + 12
                radius: portsDrawer.sty.rad(6)
                color: portHover.hovered ? Qt.alpha(portsDrawer.sty.accent, 0.16) : portsDrawer.sty.elevated
                border.width: 1; border.color: portsDrawer.sty.accent
                scale: portMa.pressed ? 0.92 : 1.0

                Behavior on color { enabled: portsDrawer.sty.allowAnims; ColorAnimation { duration: portsDrawer.devxRoot.animFast } }
                Behavior on scale { enabled: portsDrawer.sty.allowAnims; NumberAnimation { duration: portsDrawer.devxRoot.animFast; easing.type: Easing.OutQuint } }

                Text {
                    id: portLbl
                    anchors.centerIn: parent
                    text: ":" + portChip.portStr
                    textFormat: Text.PlainText
                    font.family: portsDrawer.sty.fontMono; font.pixelSize: 8; font.bold: true; color: portsDrawer.sty.text
                }

                HoverHandler { id: portHover }
                MouseArea {
                    id: portMa
                    anchors.fill: parent
                    hoverEnabled: false
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.RightButton) portsDrawer.devxRoot.killDevPort(portChip.portStr);
                        else Quickshell.execDetached(["xdg-open", "http://localhost:" + portChip.portStr]);
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }
    }
}
