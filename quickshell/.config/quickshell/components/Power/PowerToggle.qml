import QtQuick

Item {
    id: ptg
    required property var power
    property bool checked: false
    signal toggled(bool value)

    readonly property string kind: power.switchKind
    readonly property bool manga: kind === "manga"
    implicitWidth: kind === "fluent" ? 42 : (kind === "ios" ? 50 : 52)
    implicitHeight: kind === "fluent" ? 22 : 28

    Rectangle {
        anchors.fill: parent
        radius: ptg.manga ? 6 : height / 2
        color: ptg.checked ? ptg.power.cAccent
             : (ptg.manga ? ptg.power.cBg : Qt.alpha(ptg.power.cText, ptgM.containsMouse ? 0.22 : 0.15))
        border.width: ptg.manga || (!ptg.checked && ptg.kind === "fluent") ? 1 : 0
        border.color: ptg.checked ? Qt.alpha(ptg.power.cAccent, 0.7) : ptg.power.cBorder
        Behavior on color { ColorAnimation { duration: ptg.power.dur(160) } }
    }

    Rectangle {
        readonly property real d: ptg.manga ? (ptg.height - 8)
                                : (ptg.kind === "m3" ? (ptg.checked ? 20 : 14)
                                   : (ptg.kind === "fluent" ? 12 : ptg.height - 6))
        width: d
        height: d
        radius: ptg.manga ? 4 : d / 2
        anchors.verticalCenter: parent.verticalCenter
        x: ptg.checked ? ptg.width - width - (ptg.height - d) / 2 : (ptg.height - d) / 2
        color: ptg.checked ? ptg.power.onAccent : (ptg.power.isDark ? "#e6e8ec" : "#ffffff")
        Behavior on x { NumberAnimation { duration: ptg.power.dur(220); easing.type: Easing.OutCubic } }
    }

    MouseArea {
        id: ptgM
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ptg.toggled(!ptg.checked)
    }
}
