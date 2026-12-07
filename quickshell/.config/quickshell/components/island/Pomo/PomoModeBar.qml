import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

Item {
    required property var pomoRoot
    id: modeSwitchBar
    Layout.fillWidth: true
    Layout.preferredHeight: 20
    property int hoveredIdx: -1

    // Фоновые слоты кнопок (исходный тёмный фон Theme.bgElevated)
    RowLayout {
        anchors.fill: parent
        spacing: 4

        Repeater {
            model: pomoRoot.modesList
            delegate: Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 6
                readonly property bool isSelected: pomoRoot.activeMode === modelData
                readonly property bool isHovered: modeSwitchBar.hoveredIdx === index
                color: (!isSelected && isHovered) ? Qt.alpha(Theme.accentPrimary, 0.12) : Theme.bgElevated
                border.width: 1
                border.color: (isSelected || isHovered) ? Theme.accentPrimary : Theme.borderDefault
                Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
                Behavior on border.color { ColorAnimation { duration: pomoRoot.animFast } }
            }
        }
    }

    // Сплошная плашка цвета Theme.accentPrimary с упругой жидкой физикой перетекания
    Rectangle {
        id: liquidIndicator
        readonly property real gapW: 4
        readonly property real itemW: (modeSwitchBar.width - gapW * 2) / 3
        x: pomoRoot.activeModeIdx * (itemW + gapW)
        y: 0
        width: itemW
        height: modeSwitchBar.height
        radius: 6
        color: Theme.accentPrimary
        border.width: 1
        border.color: Theme.accentPrimary

        property real stretchX: 1.0
        property real stretchY: 1.0
        transform: Scale {
            origin.x: liquidIndicator.width / 2
            origin.y: liquidIndicator.height / 2
            xScale: liquidIndicator.stretchX
            yScale: liquidIndicator.stretchY
        }

        Behavior on x {
            NumberAnimation { duration: 360; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
        }

        Connections {
            target: pomoRoot
            function onActiveModeChanged() {
                liquidFlowAnim.restart();
                modeLiquidTransition.restart();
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
            model: pomoRoot.modesList
            delegate: Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                readonly property bool isSelected: pomoRoot.activeMode === modelData

                Text {
                    anchors.centerIn: parent
                    text: modelData
                    font.family: Theme.fontMono
                    font.pixelSize: 7
                    font.bold: true
                    color: parent.isSelected ? Theme.bgBase : Theme.textPrimary
                    scale: modeMa.pressed ? 0.92 : (parent.isSelected ? 1.03 : 1.0)
                    Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
                    Behavior on scale { NumberAnimation { duration: pomoRoot.animSmooth; easing.type: Easing.OutBack } }
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered) modeSwitchBar.hoveredIdx = index;
                        else if (modeSwitchBar.hoveredIdx === index) modeSwitchBar.hoveredIdx = -1;
                    }
                }
                MouseArea {
                    id: modeMa
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pomoRoot.activeMode = modelData
                }
            }
        }
    }
}
