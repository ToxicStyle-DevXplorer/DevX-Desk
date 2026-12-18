import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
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
            radius: Theme.uiRad(5)
            color: genHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiCard
            border.width: 1
            border.color: genHover.hovered ? Theme.uiAccent : Theme.uiBorder
            scale: genMa.pressed ? 0.92 : 1.0

            Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
            Behavior on border.color { ColorAnimation { duration: devxRoot.animFast } }
            Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

            Text {
                anchors.centerIn: parent
                text: modelData.lbl
                font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                color: genHover.hovered ? Theme.uiAccent : Theme.uiText
                Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
            }

            HoverHandler { id: genHover }
            MouseArea { id: genMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modelData.act() }
        }
    }

    // Opt-in DevX-Desk GitHub Patch / Update drawer toggle
    Rectangle {
        Layout.preferredWidth: devxRoot.riceUpdatesCount > 0 ? 72 : 58
        Layout.preferredHeight: 20
        radius: Theme.uiRad(5)
        readonly property bool isOpen: devxRoot.activeDrawer === "update"
        readonly property bool hasNew: devxRoot.riceUpdatesCount > 0
        color: isOpen
               ? Theme.uiAccent
               : (hasNew
                  ? Qt.alpha("#F59E0B", updHover.hovered ? 0.30 : 0.20)
                  : (updHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiCard))
        border.width: 1
        border.color: isOpen ? Theme.uiAccent : (hasNew ? "#F59E0B" : (updHover.hovered ? Theme.uiAccent : Theme.uiBorder))
        scale: updMa.pressed ? 0.92 : 1.0

        Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            text: devxRoot.riceUpdateStatus === "updating"
                  ? "SYNC..."
                  : (parent.hasNew ? ("󰚰 +" + devxRoot.riceUpdatesCount) : "󰚰 PATCH")
            font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
            color: parent.isOpen ? Theme.uiOnAccent : (parent.hasNew ? "#F59E0B" : (updHover.hovered ? Theme.uiAccent : Theme.uiText))
            Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
        }

        HoverHandler { id: updHover }
        MouseArea {
            id: updMa
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                const opening = devxRoot.activeDrawer !== "update";
                devxRoot.activeDrawer = opening ? "update" : "";
                if (opening) devxRoot.checkRiceUpdates(false);
            }
        }
    }

    Rectangle {
        Layout.preferredWidth: 58; Layout.preferredHeight: 20; radius: Theme.uiRad(5)
        readonly property bool isOpen: devxRoot.activeDrawer === "ports"
        color: isOpen ? Theme.uiAccent : (portsHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiCard)
        border.width: 1
        border.color: (isOpen || devxRoot.activeDevPortsModel.count > 0 || portsHover.hovered) ? Theme.uiAccent : Theme.uiBorder
        scale: portsMa.pressed ? 0.92 : 1.0

        Behavior on color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: devxRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: devxRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            text: "PORTS:" + devxRoot.activeDevPortsModel.count
            font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
            color: parent.isOpen ? Theme.uiOnAccent : (devxRoot.activeDevPortsModel.count > 0 ? Theme.uiAccent : Theme.uiTextDim)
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
