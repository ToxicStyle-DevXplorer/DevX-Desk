pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: pillRoot
    required property var host
    property string iconText: ""
    property bool activeState: false
    property bool enabledState: true
    signal clicked()

    Layout.preferredWidth: 34
    Layout.preferredHeight: 34
    color: activeState ? "#DEC18A" : (pillMa.containsMouse && enabledState ? "#F8EED8" : "#EFE0BE")
    border.width: 2
    border.color: activeState ? "#9E723C" : "#6E4920"
    opacity: enabledState ? 1.0 : 0.6

    Text {
        anchors.centerIn: parent
        text: pillRoot.iconText
        textFormat: Text.PlainText
        renderType: Text.QtRendering
        color: "#26160B"
        font.family: pillRoot.host.fontMono
        font.pixelSize: 12
        font.bold: true
    }

    MouseArea {
        id: pillMa
        anchors.fill: parent
        hoverEnabled: true
        enabled: pillRoot.enabledState
        cursorShape: pillRoot.enabledState ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: pillRoot.clicked()
    }
}
