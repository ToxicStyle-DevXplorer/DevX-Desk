pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: modeSwitchBar
    required property var pomoRoot
    readonly property var sty: pomoRoot.sty
    Layout.fillWidth: true
    Layout.preferredHeight: 20
    property int hoveredIdx: -1

    // Фоновые слоты кнопок
    RowLayout {
        anchors.fill: parent
        spacing: 4

        Repeater {
            model: modeSwitchBar.pomoRoot.modesList
            delegate: Rectangle {
                required property string modelData
                required property int index
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: modeSwitchBar.sty.rad(6)
                readonly property bool isSelected: modeSwitchBar.pomoRoot.activeMode === modelData
                readonly property bool isHovered: modeSwitchBar.hoveredIdx === index
                color: (!isSelected && isHovered) ? Qt.alpha(modeSwitchBar.sty.accent, 0.12) : modeSwitchBar.sty.card
                border.width: 1
                border.color: (isSelected || isHovered) ? modeSwitchBar.sty.accent : modeSwitchBar.sty.border
                Behavior on color { enabled: modeSwitchBar.sty.allowAnims; ColorAnimation { duration: modeSwitchBar.pomoRoot.animFast } }
                Behavior on border.color { enabled: modeSwitchBar.sty.allowAnims; ColorAnimation { duration: modeSwitchBar.pomoRoot.animFast } }
            }
        }
    }

    // Сплошная плашка цвета modeSwitchBar.sty.accent на GPU Translate + Scale
    Rectangle {
        id: liquidIndicator
        readonly property real gapW: 4
        readonly property real itemW: Math.max(0, (modeSwitchBar.width - gapW * 2) / 3)
        x: 0
        y: 0
        width: itemW
        height: modeSwitchBar.height
        radius: modeSwitchBar.sty.rad(6)
        color: modeSwitchBar.sty.accent
        border.width: 1
        border.color: modeSwitchBar.sty.accent

        property real stretchX: 1.0
        property real stretchY: 1.0
        transform: [
            Scale {
                origin.x: liquidIndicator.width * 0.5
                origin.y: liquidIndicator.height * 0.5
                xScale: liquidIndicator.stretchX
                yScale: liquidIndicator.stretchY
            },
            Translate {
                x: modeSwitchBar.pomoRoot.activeModeIdx * (liquidIndicator.itemW + liquidIndicator.gapW)
                Behavior on x {
                    enabled: modeSwitchBar.sty.allowAnims
                    NumberAnimation { duration: 360; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
                }
            }
        ]

        Connections {
            target: modeSwitchBar.pomoRoot
            function onActiveModeChanged(): void {
                if (modeSwitchBar.sty.allowAnims) {
                    liquidFlowAnim.restart();
                } else {
                    liquidIndicator.stretchX = 1.0;
                    liquidIndicator.stretchY = 1.0;
                }
            }
        }

        SequentialAnimation {
            id: liquidFlowAnim
            ParallelAnimation {
                NumberAnimation { target: liquidIndicator; property: "stretchX"; to: 1.16; duration: 115; easing.type: Easing.OutQuad }
                NumberAnimation { target: liquidIndicator; property: "stretchY"; to: 0.85; duration: 115; easing.type: Easing.OutQuad }
            }
            ParallelAnimation {
                NumberAnimation { target: liquidIndicator; property: "stretchX"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                NumberAnimation { target: liquidIndicator; property: "stretchY"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
            }
        }
    }

    // Интерактивный слой текста и кликов поверх перетекающей плашки
    RowLayout {
        anchors.fill: parent
        spacing: 4

        Repeater {
            model: modeSwitchBar.pomoRoot.modesList
            delegate: Item {
                id: modeBtn
                required property string modelData
                required property int index
                Layout.fillWidth: true
                Layout.fillHeight: true
                readonly property bool isSelected: modeSwitchBar.pomoRoot.activeMode === modelData

                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: modeBtn.modelData
                    textFormat: Text.PlainText
                    font.family: modeSwitchBar.sty.fontMono
                    font.pixelSize: 7
                    font.bold: true
                    color: modeBtn.isSelected ? modeSwitchBar.sty.onAccent : modeSwitchBar.sty.text
                    scale: modeMa.pressed ? 0.92 : (modeBtn.isSelected ? 1.03 : 1.0)
                    Behavior on color { enabled: modeSwitchBar.sty.allowAnims; ColorAnimation { duration: modeSwitchBar.pomoRoot.animFast } }
                    Behavior on scale { enabled: modeSwitchBar.sty.allowAnims; NumberAnimation { duration: modeSwitchBar.pomoRoot.animSmooth; easing.type: Easing.OutBack } }
                }

                HoverHandler {
                    enabled: modeSwitchBar.pomoRoot.isCurrentTab
                    onHoveredChanged: {
                        if (hovered) modeSwitchBar.hoveredIdx = modeBtn.index;
                        else if (modeSwitchBar.hoveredIdx === modeBtn.index) modeSwitchBar.hoveredIdx = -1;
                    }
                }
                MouseArea {
                    id: modeMa
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: modeSwitchBar.pomoRoot.activeMode = modeBtn.modelData
                }
            }
        }
    }
}
