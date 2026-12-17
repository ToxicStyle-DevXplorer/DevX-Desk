import QtQuick
import QtQuick.Layouts

Rectangle {
    id: track

    required property var power
    required property var items      // [{ value: ..., label: "..." }]
    property var currentValue: null
    property bool active: true
    property color pillColor: power.cAccent
    property color pillTextColor: power.onAccent
    property color baseColor: power.cCard
    property int trackHeight: 30
    property int trackRadius: power.r(10)
    property int pillRadius: power.r(8)
    property int fontSize: power.fs(10)
    property string fontFamily: power.fontUi
    property int pad: 3

    signal selected(var value)

    readonly property int selIdx: {
        for (let i = 0; i < items.length; i++) {
            if (items[i].value === currentValue) return i;
        }
        return -1;
    }

    Layout.fillWidth: true
    implicitHeight: trackHeight
    height: trackHeight
    radius: trackRadius
    color: baseColor
    border.width: 1
    border.color: power.cBorder

    // Скользящая цветная плашка (повторяет физику выбранного стиля ОС из Settings)
    Rectangle {
        id: slider
        readonly property Item targetBtn: (track.selIdx >= 0 && rep.count > track.selIdx) ? rep.itemAt(track.selIdx) : null
        readonly property bool shown: track.active && targetBtn !== null

        x: targetBtn ? (track.pad + targetBtn.x) : track.pad
        y: track.pad
        width: targetBtn ? targetBtn.width : 0
        height: Math.max(4, track.height - track.pad * 2)
        radius: track.pillRadius
        color: track.pillColor
        opacity: shown ? 1.0 : 0.0
        scale: shown ? 1.0 : 0.90
        transformOrigin: Item.Center

        Behavior on x {
            enabled: track.power.animTabs && track.power.dur(220) > 0 && slider.opacity > 0.05
            NumberAnimation {
                duration: track.power.dur(250)
                easing.type: track.power.easeEmph
                easing.overshoot: track.power.overshoot * 0.8
            }
        }
        Behavior on width {
            enabled: track.power.animTabs && track.power.dur(220) > 0 && slider.opacity > 0.05
            NumberAnimation {
                duration: track.power.dur(210)
                easing.type: track.power.easeStd
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: track.power.dur(160); easing.type: track.power.easeStd }
        }
        Behavior on scale {
            NumberAnimation { duration: track.power.dur(180); easing.type: track.power.easeEmph; easing.overshoot: track.power.overshoot }
        }
        Behavior on color {
            ColorAnimation { duration: track.power.dur(160) }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: track.pad
        spacing: 3

        Repeater {
            id: rep
            model: track.items

            delegate: Item {
                id: slot
                required property var modelData
                required property int index
                readonly property bool isSel: track.active && track.selIdx === index

                Layout.fillWidth: true
                Layout.fillHeight: true

                scale: ma.pressed ? 0.93 : ((track.power.hoverFx && ma.containsMouse && !isSel) ? 1.03 : 1.0)
                Behavior on scale {
                    NumberAnimation {
                        duration: track.power.dur(150)
                        easing.type: track.power.easeEmph
                        easing.overshoot: track.power.overshoot
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: track.pillRadius
                    color: (!slot.isSel && ma.containsMouse) ? Qt.alpha(track.power.cText, 0.06) : "transparent"
                    Behavior on color { ColorAnimation { duration: track.power.dur(120) } }
                }

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 6
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: slot.modelData.label
                    font.family: track.fontFamily
                    font.pixelSize: track.fontSize
                    font.bold: slot.isSel
                    color: slot.isSel ? track.pillTextColor : (ma.containsMouse ? track.power.cText : track.power.cTextDim)
                    Behavior on color { ColorAnimation { duration: track.power.dur(140) } }
                }

                MouseArea {
                    id: ma
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: track.selected(slot.modelData.value)
                }
            }
        }
    }
}
