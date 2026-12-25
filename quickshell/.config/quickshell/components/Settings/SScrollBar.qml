pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

ScrollBar {
    id: sbRoot
    property var ui
    readonly property bool animOn: !(ui && ui.perfMode)
    policy: ScrollBar.AsNeeded
    interactive: true
    hoverEnabled: true
    width: 20
    padding: 3

    background: Rectangle {
        radius: 7
        color: (sbRoot.hovered || sbRoot.pressed) ? Qt.alpha(sbRoot.ui.cText, 0.06) : "transparent"
        Behavior on color { enabled: sbRoot.animOn; ColorAnimation { duration: 120 } }
    }

    contentItem: Rectangle {
        implicitWidth: (sbRoot.hovered || sbRoot.pressed) ? 10 : 6
        implicitHeight: 40
        radius: implicitWidth / 2
        color: sbRoot.pressed
               ? sbRoot.ui.accent
               : (sbRoot.hovered ? Qt.alpha(sbRoot.ui.accent, 0.78) : Qt.alpha(sbRoot.ui.cText, 0.28))
        Behavior on implicitWidth { enabled: sbRoot.animOn; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        Behavior on color { enabled: sbRoot.animOn; ColorAnimation { duration: 120 } }
    }
}
