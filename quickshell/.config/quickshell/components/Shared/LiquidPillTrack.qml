import QtQuick
import "../../theme"

Item {
    id: trackRoot

    property var items: []          // [{ id, label, tint, activeDot }]
    property string currentId: ""
    property color defaultTint: Theme.accentPrimary
    property bool equalWidth: true
    property bool showTrackBorder: false
    property bool showSlotBorders: true
    property real trackRadius: 7
    property real padding: showTrackBorder ? 3 : 0
    property real spacing: 5
    property int fontSize: 8
    property int pressedIndex: -1

    property var measuredX: ({})
    property var measuredW: ({})

    signal selected(string itemId)

    readonly property int activeIndex: {
        for (let i = 0; i < items.length; i++) {
            if (items[i].id === currentId) return i;
        }
        return -1;
    }

    readonly property color activeTint: {
        if (activeIndex >= 0 && activeIndex < items.length && items[activeIndex].tint !== undefined)
            return items[activeIndex].tint;
        return defaultTint;
    }

    readonly property real innerW: Math.max(0, width - padding * 2)
    readonly property real innerH: Math.max(0, height - padding * 2)
    readonly property real cellW: items.length > 0
                                  ? (innerW - spacing * (items.length - 1)) / items.length
                                  : innerW

    function slotX(idx) {
        if (equalWidth) return padding + idx * (cellW + spacing);
        if (measuredX[idx] !== undefined) return padding + measuredX[idx];
        return padding + idx * 54;
    }

    function slotW(idx) {
        if (equalWidth) return Math.max(8, cellW);
        if (measuredW[idx] !== undefined) return Math.max(8, measuredW[idx]);
        return 52;
    }

    readonly property real targetX: activeIndex < 0 ? leadX : slotX(activeIndex)
    readonly property real targetW: activeIndex < 0 ? animW : slotW(activeIndex)

    property real leadX: targetX
    property real trailX: targetX
    property real animW: targetW

    Behavior on leadX {
        NumberAnimation {
            duration: 240
            easing.type: Easing.OutBack
            easing.overshoot: 1.12
        }
    }
    Behavior on trailX {
        NumberAnimation {
            duration: 310
            easing.type: Easing.OutCubic
        }
    }
    Behavior on animW {
        NumberAnimation {
            duration: 240
            easing.type: Easing.OutBack
            easing.overshoot: 1.08
        }
    }

    readonly property real stretchDelta: Math.abs(leadX - trailX)
    readonly property real pillX: Math.min(leadX, trailX)
    readonly property real pillW: animW + stretchDelta * 0.28

    implicitWidth: slotRow.implicitWidth + padding * 2
    implicitHeight: 24

    Rectangle {
        visible: trackRoot.showTrackBorder
        anchors.fill: parent
        radius: trackRoot.trackRadius
        color: Theme.bgElevated
        border.width: 1
        border.color: Theme.borderDefault
    }

    Row {
        id: slotRow
        z: 1
        x: trackRoot.padding
        y: trackRoot.padding
        height: trackRoot.innerH
        spacing: trackRoot.spacing

        Repeater {
            model: trackRoot.items

            delegate: Item {
                required property var modelData
                required property int index

                readonly property bool isHovered: slotMouse.containsMouse

                width: trackRoot.equalWidth
                       ? Math.max(8, trackRoot.cellW)
                       : (measureRow.implicitWidth + (modelData.activeDot ? 20 : 14))
                height: trackRoot.innerH

                onXChanged: {
                    let m = Object.assign({}, trackRoot.measuredX);
                    m[index] = x;
                    trackRoot.measuredX = m;
                }
                onWidthChanged: {
                    let m = Object.assign({}, trackRoot.measuredW);
                    m[index] = width;
                    trackRoot.measuredW = m;
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Math.max(4, trackRoot.trackRadius - trackRoot.padding)
                    color: trackRoot.showSlotBorders
                           ? (isHovered ? Theme.bgBase : Theme.bgElevated)
                           : (isHovered ? Qt.rgba(1, 1, 1, 0.04) : "transparent")
                    border.width: trackRoot.showSlotBorders ? 1 : 0
                    border.color: isHovered ? Theme.borderActive : Theme.borderDefault
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }
                }

                Row {
                    id: measureRow
                    anchors.centerIn: parent
                    spacing: 4
                    visible: false
                    Rectangle { visible: !!modelData.activeDot; width: 5; height: 5 }
                    Text {
                        text: modelData.label
                        font.family: Theme.fontMono
                        font.pixelSize: trackRoot.fontSize
                        font.bold: true
                    }
                }

                MouseArea {
                    id: slotMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: trackRoot.pressedIndex = index
                    onReleased: trackRoot.pressedIndex = -1
                    onCanceled: trackRoot.pressedIndex = -1
                    onClicked: trackRoot.selected(modelData.id)
                }
            }
        }
    }

    Rectangle {
        id: activePill
        z: 2
        x: trackRoot.pillX
        y: trackRoot.padding
        width: trackRoot.pillW
        height: trackRoot.innerH
        radius: Math.max(4, trackRoot.trackRadius - trackRoot.padding)
        color: trackRoot.activeTint
        opacity: trackRoot.activeIndex >= 0 ? 1.0 : 0.0
        antialiasing: true

        scale: trackRoot.pressedIndex >= 0 ? 0.96 : 1.0
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Behavior on scale {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutBack
                easing.overshoot: 1.25
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }
    }

    Item {
        z: 3
        anchors.fill: parent

        Repeater {
            model: trackRoot.items

            delegate: Item {
                required property var modelData
                required property int index

                readonly property bool isCurrent: trackRoot.activeIndex === index

                x: trackRoot.slotX(index)
                y: trackRoot.padding
                width: trackRoot.slotW(index)
                height: trackRoot.innerH

                Row {
                    anchors.centerIn: parent
                    spacing: 4

                    Rectangle {
                        visible: !!modelData.activeDot
                        anchors.verticalCenter: parent.verticalCenter
                        width: 5
                        height: 5
                        radius: 2.5
                        color: isCurrent ? "#090D16" : "#38BDF8"
                        Behavior on color { ColorAnimation { duration: 160 } }
                    }

                    Text {
                        text: modelData.label
                        font.family: Theme.fontMono
                        font.pixelSize: trackRoot.fontSize
                        font.bold: true
                        color: isCurrent ? "#090D16" : Theme.textSecondary
                        Behavior on color { ColorAnimation { duration: 160 } }
                    }
                }
            }
        }
    }
}
