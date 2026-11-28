import QtQuick
import "../theme"
import "../services"

Rectangle {
    id: card
    required property string instanceId
    required property string widgetType
    required property int posX
    required property int posY
    required property int cardW
    required property int cardH

    x: posX; y: posY; width: cardW; height: cardH
    color: Theme.bgCard
    radius: Theme.radiusOuter
    border.width: 1
    border.color: LayoutManager.editMode ? Theme.accentPrimary : Theme.borderDefault

    Behavior on color { ColorAnimation { duration: Theme.animNormal } }
    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

    Loader {
        anchors.fill: parent
        anchors.margins: 16
        source: {
            let file = LayoutManager.templateFileFor(card.widgetType);
            return file !== "" ? "../widgets/templates/" + file : "";
        }
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        enabled: LayoutManager.editMode
        cursorShape: enabled ? Qt.SizeAllCursor : Qt.ArrowCursor
        drag.target: card
        drag.axis: Drag.XAndYAxis
        drag.minimumX: 12
        drag.minimumY: 52
        onReleased: {
            let sx = Math.round(card.x / 16) * 16;
            let sy = Math.round(card.y / 16) * 16;
            card.x = sx; card.y = sy;
            LayoutManager.updatePosition(card.instanceId, sx, sy);
        }
    }

    Rectangle {
        visible: LayoutManager.editMode
        width: 22; height: 22; radius: 11
        anchors.top: parent.top; anchors.right: parent.right
        anchors.margins: -6
        color: Theme.accentPrimary

        Text { anchors.centerIn: parent; text: "×"; color: Theme.textPrimary; font.pixelSize: 14; font.bold: true }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: LayoutManager.removeWidget(card.instanceId)
        }
    }
}
