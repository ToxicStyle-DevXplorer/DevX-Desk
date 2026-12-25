pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: chip
    required property var rootRef
    required property string label
    property color paint: rootRef.cFg075
    property bool strong: false
    signal clicked

    activeFocusOnTab: true
    implicitHeight: 32
    implicitWidth: caption.implicitWidth + 20
    radius: rootRef.modeIndex === 2 ? 11 : rootRef.modeIndex === 3 ? 1 : 5
    color: tap.pressed ? rootRef.cPop60 : paint
    opacity: enabled ? 1 : 0.45
    border.width: activeFocus ? 2 : 1
    border.color: (activeFocus || hover.hovered) ? rootRef.pop : rootRef.cFg10
    Behavior on color { enabled: chip.rootRef.motion; ColorAnimation { duration: 130 } }
    Behavior on border.color { enabled: chip.rootRef.motion; ColorAnimation { duration: 130 } }
    Keys.onReturnPressed: chip.clicked()
    Keys.onSpacePressed: chip.clicked()

    Rectangle {
        id: chipShadow
        visible: chip.strong && !chip.rootRef.isAnime && !chip.rootRef.perfMode
        property real shift: hover.hovered ? 7 : 4
        Behavior on shift {
            enabled: chip.rootRef.motion
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutBack
            }
        }
        transform: Translate {
            x: chipShadow.shift
            y: chipShadow.shift
        }
        radius: chip.radius
        width: chip.width
        height: chip.height
        color: "#0b0b11"
        z: -1
    }

    DenpaTxt {
        id: caption
        rootRef: chip.rootRef
        anchors.centerIn: parent
        width: parent.width - 8
        text: chip.label
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Math.min(14, chip.rootRef.fs(12))
        font.bold: true
        color: chip.strong ? chip.rootRef.onColor(chip.paint) : chip.rootRef.fg
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: tap
        onTapped: chip.clicked()
    }
}
