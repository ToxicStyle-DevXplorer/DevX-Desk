import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

RowLayout {
    required property var devxRoot
    Layout.fillWidth: true
    spacing: 4

    Repeater {
        model: [
            { lbl: "UUID",    act: () => devxRoot.genUuidCopy() },
            { lbl: "PASS24",  act: () => devxRoot.genSecretCopy() },
            { lbl: "EPOCH",   act: () => devxRoot.genTimestampCopy() },
            { lbl: "SSH PUB", act: () => devxRoot.copySshPubKey() }
        ]
        delegate: Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 20
            radius: 5
            color: genHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated
            border.width: 1
            border.color: genHover.hovered ? Theme.accentPrimary : Theme.borderDefault
            scale: genMa.pressed ? 0.92 : 1.0

            Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
            Behavior on border.color { ColorAnimation { duration: devxRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

            Text {
                anchors.centerIn: parent
                text: modelData.lbl
                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                color: genHover.hovered ? Theme.accentPrimary : Theme.textPrimary
                Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
            }

            HoverHandler { id: genHover }
            MouseArea { id: genMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modelData.act() }
        }
    }

    Rectangle {
        Layout.preferredWidth: 60; Layout.preferredHeight: 20; radius: 5
        readonly property bool isOpen: devxRoot.activeDrawer === "ports"
        color: isOpen ? Theme.accentPrimary : (portsHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
        border.width: 1
        border.color: (isOpen || devxRoot.activeDevPortsModel.count > 0 || portsHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
        scale: portsMa.pressed ? 0.92 : 1.0

        Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            text: "PORTS:" + devxRoot.activeDevPortsModel.count
            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
            color: parent.isOpen ? Theme.bgBase : (devxRoot.activeDevPortsModel.count > 0 ? Theme.accentPrimary : Theme.textSecondary)
            Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
        }

        HoverHandler { id: portsHover }
        MouseArea {
            id: portsMa
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: devxRoot.activeDrawer = (devxRoot.activeDrawer === "ports" ? "" : "ports")
        }
    }
}
