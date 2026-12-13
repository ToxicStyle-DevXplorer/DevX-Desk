pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

Button {
    id: k
    required property color fgColor
    flat: true
    font.pixelSize: 12
    contentItem: Text {
        text: k.text
        color: k.fgColor
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        radius: 5
        color: Qt.alpha(k.fgColor, k.hovered ? 0.17 : 0.07)
    }
}
