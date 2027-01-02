pragma ComponentBehavior: Bound

import QtQuick
import "../../theme"

Item {
    id: sbRoot
    property string badgeText: ""
    property color fillColor: "#f4f4f5"
    property color textColor: "#09090b"
    property real skewDeg: -10
    property int fontPx: 10
    property real shadowOffset: 3
    property real padX: 11
    property real padY: 4

    readonly property real skewTan: Math.tan(skewDeg * Math.PI / 180.0)
    implicitWidth: Math.round(sbText.implicitWidth + padX * 2)
    implicitHeight: Math.round(sbText.implicitHeight + padY * 2)
    width: implicitWidth
    height: implicitHeight

    Rectangle {
        width: parent.width
        height: parent.height
        x: sbRoot.shadowOffset
        y: sbRoot.shadowOffset
        color: "#09090b"
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(1, sbRoot.skewTan, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
        }
    }

    Rectangle {
        anchors.fill: parent
        color: sbRoot.fillColor
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(1, sbRoot.skewTan, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
        }
    }

    Text {
        id: sbText
        anchors.centerIn: parent
        text: sbRoot.badgeText
        textFormat: Text.PlainText
        renderType: Text.QtRendering
        font.family: Theme.fontMono
        font.pixelSize: sbRoot.fontPx
        font.weight: Font.Bold
        font.letterSpacing: 1.0
        color: sbRoot.textColor
    }
}
