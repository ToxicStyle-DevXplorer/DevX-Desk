pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

Button {
    id: k
    required property color fgColor
    property bool allowAnim: true
    flat: true
    font.pixelSize: 12
    contentItem: Text {
        text: k.text
        color: k.fgColor
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
    background: Rectangle {
        radius: 5
        color: Qt.alpha(k.fgColor, k.pressed ? 0.24 : (k.hovered ? 0.17 : 0.07))
        border.width: k.activeFocus ? 2 : 1
        border.color: k.activeFocus ? k.fgColor : Qt.alpha(k.fgColor, k.hovered ? 0.32 : 0.12)
        Behavior on color { enabled: k.allowAnim; ColorAnimation { duration: 120 } }
        Behavior on border.color { enabled: k.allowAnim; ColorAnimation { duration: 120 } }
    }
}
