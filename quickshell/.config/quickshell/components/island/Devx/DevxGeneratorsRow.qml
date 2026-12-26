pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../theme"

RowLayout {
    id: genRow
    required property var devxRoot
    readonly property var sty: devxRoot.sty
    Layout.fillWidth: true
    spacing: 4

    readonly property var genItems: [
        { lbl: "UUID",    kind: "uuid" },
        { lbl: "PASS24",  kind: "pass" },
        { lbl: "EPOCH",   kind: "epoch" },
        { lbl: "SSH PUB", kind: "ssh" }
    ]

    function triggerGen(kind: string): void {
        if (kind === "uuid") devxRoot.genUuidCopy();
        else if (kind === "pass") devxRoot.genSecretCopy();
        else if (kind === "epoch") devxRoot.genTimestampCopy();
        else if (kind === "ssh") devxRoot.copySshPubKey();
    }

    Repeater {
        model: genRow.genItems
        delegate: Rectangle {
            id: genBtn
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredHeight: 20
            radius: genRow.sty.rad(5)
            color: genHover.hovered ? Qt.alpha(genRow.sty.accent, 0.14) : genRow.sty.card
            border.width: 1
            border.color: genHover.hovered ? genRow.sty.accent : genRow.sty.border
            scale: genMa.pressed ? 0.92 : 1.0

            Behavior on color { enabled: genRow.sty.allowAnims; ColorAnimation { duration: genRow.devxRoot.animFast } }
            Behavior on border.color { enabled: genRow.sty.allowAnims; ColorAnimation { duration: genRow.devxRoot.animFast } }
            Behavior on scale { enabled: genRow.sty.allowAnims; NumberAnimation { duration: genRow.devxRoot.animFast; easing.type: Easing.OutQuint } }

            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: genBtn.modelData.lbl
                textFormat: Text.PlainText
                font.family: genRow.sty.fontMono; font.pixelSize: 7; font.bold: true
                color: genHover.hovered ? genRow.sty.accent : genRow.sty.text
                Behavior on color { enabled: genRow.sty.allowAnims; ColorAnimation { duration: genRow.devxRoot.animFast } }
            }

            HoverHandler { id: genHover; enabled: genRow.devxRoot.isTabVisible }
            MouseArea {
                id: genMa
                anchors.fill: parent
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                onClicked: genRow.triggerGen(genBtn.modelData.kind)
            }
        }
    }

    // Opt-in DevX-Desk GitHub Patch / Update drawer toggle
    Rectangle {
        id: updBtn
        Layout.preferredWidth: genRow.devxRoot.riceUpdatesCount > 0 ? 72 : 58
        Layout.preferredHeight: 20
        radius: genRow.sty.rad(5)
        readonly property bool isOpen: genRow.devxRoot.activeDrawer === "update"
        readonly property bool hasNew: genRow.devxRoot.riceUpdatesCount > 0
        color: isOpen
               ? genRow.sty.accent
               : (hasNew
                  ? Qt.alpha(genRow.sty.warningSolid, updHover.hovered ? 0.30 : 0.20)
                  : (updHover.hovered ? Qt.alpha(genRow.sty.accent, 0.14) : genRow.sty.card))
        border.width: 1
        border.color: isOpen ? genRow.sty.accent : (hasNew ? genRow.sty.warningSolid : (updHover.hovered ? genRow.sty.accent : genRow.sty.border))
        scale: updMa.pressed ? 0.92 : 1.0

        Behavior on color { enabled: genRow.sty.allowAnims; ColorAnimation { duration: genRow.devxRoot.animFast } }
        Behavior on border.color { enabled: genRow.sty.allowAnims; ColorAnimation { duration: genRow.devxRoot.animFast } }
        Behavior on scale { enabled: genRow.sty.allowAnims; NumberAnimation { duration: genRow.devxRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: genRow.devxRoot.riceUpdateStatus === "updating"
                  ? "SYNC..."
                  : (updBtn.hasNew ? ("󰚰 +" + genRow.devxRoot.riceUpdatesCount) : "󰚰 PATCH")
            textFormat: Text.PlainText
            font.family: genRow.sty.fontMono; font.pixelSize: 7; font.bold: true
            color: updBtn.isOpen ? genRow.sty.onAccent : (updBtn.hasNew ? genRow.sty.warning : (updHover.hovered ? genRow.sty.accent : genRow.sty.text))
            Behavior on color { enabled: genRow.sty.allowAnims; ColorAnimation { duration: genRow.devxRoot.animFast } }
        }

        HoverHandler { id: updHover; enabled: genRow.devxRoot.isTabVisible }
        MouseArea {
            id: updMa
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                const opening = genRow.devxRoot.activeDrawer !== "update";
                genRow.devxRoot.activeDrawer = opening ? "update" : "";
                if (opening) genRow.devxRoot.checkRiceUpdates(false);
            }
        }
    }

    Rectangle {
        id: portsBtn
        Layout.preferredWidth: 58; Layout.preferredHeight: 20; radius: genRow.sty.rad(5)
        readonly property bool isOpen: genRow.devxRoot.activeDrawer === "ports"
        color: isOpen ? genRow.sty.accent : (portsHover.hovered ? Qt.alpha(genRow.sty.accent, 0.14) : genRow.sty.card)
        border.width: 1
        border.color: (isOpen || genRow.devxRoot.activeDevPortsModel.count > 0 || portsHover.hovered) ? genRow.sty.accent : genRow.sty.border
        scale: portsMa.pressed ? 0.92 : 1.0

        Behavior on color { enabled: genRow.sty.allowAnims; ColorAnimation { duration: genRow.devxRoot.animFast } }
        Behavior on border.color { enabled: genRow.sty.allowAnims; ColorAnimation { duration: genRow.devxRoot.animFast } }
        Behavior on scale { enabled: genRow.sty.allowAnims; NumberAnimation { duration: genRow.devxRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "PORTS:" + genRow.devxRoot.activeDevPortsModel.count
            textFormat: Text.PlainText
            font.family: genRow.sty.fontMono; font.pixelSize: 7; font.bold: true
            color: portsBtn.isOpen ? genRow.sty.onAccent : (genRow.devxRoot.activeDevPortsModel.count > 0 ? genRow.sty.accent : genRow.sty.textDim)
            Behavior on color { enabled: genRow.sty.allowAnims; ColorAnimation { duration: genRow.devxRoot.animFast } }
        }

        HoverHandler { id: portsHover; enabled: genRow.devxRoot.isTabVisible }
        MouseArea {
            id: portsMa
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            onClicked: genRow.devxRoot.activeDrawer = (genRow.devxRoot.activeDrawer === "ports" ? "" : "ports")
        }
    }
}
