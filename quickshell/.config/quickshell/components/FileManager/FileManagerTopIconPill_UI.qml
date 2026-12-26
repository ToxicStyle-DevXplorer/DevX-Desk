pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: pill
    required property var host
    property string iconText: ""
    property bool activeState: false
    property bool enabledState: true
    property bool isAccentHover: true
    signal clicked()

    Layout.preferredWidth: 38
    Layout.preferredHeight: 38
    radius: pill.host.r19
    opacity: enabledState ? 1.0 : 0.42
    color: activeState ? pill.host.accent
         : ((enabledState && pillM.containsMouse) ? pill.host.cAccent16 : pill.host.cSurf65)
    border.width: 1
    border.color: (activeState || (enabledState && pillM.containsMouse)) ? pill.host.accent : pill.host.cText08
    scale: (enabledState && pillM.pressed) ? 0.92 : ((pill.host.hoverFx && enabledState && pillM.containsMouse) ? 1.05 : 1.0)
    Behavior on color { enabled: !pill.host.perfMode; ColorAnimation { duration: pill.host.dur(140) } }
    Behavior on border.color { enabled: !pill.host.perfMode; ColorAnimation { duration: pill.host.dur(140) } }
    Behavior on scale { enabled: !pill.host.perfMode; NumberAnimation { duration: pill.host.dur(140); easing.type: pill.host.easeEmph; easing.overshoot: pill.host.overshoot } }

    Text {
        anchors.centerIn: parent
        text: pill.iconText
        textFormat: Text.PlainText
        renderType: Text.QtRendering
        color: pill.activeState ? pill.host.cOnAccent
             : ((pill.enabledState && pillM.containsMouse) ? pill.host.accent : pill.host.cText)
        font.family: pill.host.fontMono
        font.pixelSize: pill.host.fs13
    }

    MouseArea {
        id: pillM
        anchors.fill: parent
        enabled: pill.enabledState
        hoverEnabled: true
        cursorShape: pill.enabledState ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: pill.clicked()
    }
}
