import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

ColumnLayout {
    property alias tabTrack: tabTrack
    property alias expandedRepeater: expandedRepeater
    required property var islandRoot
    id: expandedCol
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.top: parent.top
    anchors.leftMargin: 12
    anchors.rightMargin: 12
    anchors.bottomMargin: 10
    spacing: 8
    z: 5

    readonly property bool showExpanded: islandRoot.expanded && !islandRoot.liveToastActive
    enabled: showExpanded
    visible: opacity > 0.01 && !islandRoot.liveToastActive
    opacity: showExpanded ? 1.0 : 0.0
    scale: showExpanded ? 1.0 : 0.94
    anchors.topMargin: islandRoot.islandCard.cornerRadius + (showExpanded ? 10 : 0)
    transformOrigin: Item.Top

    Behavior on opacity { NumberAnimation { duration: expandedCol.showExpanded ? 210 : 90; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: islandRoot.animDuration; easing.type: islandRoot.animEasing } }
    Behavior on anchors.topMargin { NumberAnimation { duration: islandRoot.animDuration; easing.type: islandRoot.animEasing } }

    // Единый сегментированный переключатель со скользящим бегунком
    Rectangle {
        id: tabTrack
        Layout.fillWidth: true
        Layout.preferredHeight: 26
        radius: 8
        color: Theme.bgElevated
        border.width: 1
        border.color: Theme.borderDefault

        readonly property int tabCount: islandRoot.filterItems.length
        readonly property real innerWidth: width - 4
        readonly property real tabWidth: tabCount > 0 ? (innerWidth / tabCount) : 0

        WheelHandler {
            onWheel: (event) => {
                if (event.angleDelta.y > 0) islandRoot.prevMode();
                else islandRoot.nextMode();
            }
        }

        // Скользящий индикатор активной вкладки
        Rectangle {
            x: 2 + islandRoot.currentModeIndex * tabTrack.tabWidth
            y: 2
            width: tabTrack.tabWidth
            height: parent.height - 4
            radius: 6
            color: Theme.accentPrimary

            Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
        }

        Row {
            anchors.fill: parent
            anchors.margins: 2

            Repeater {
                model: islandRoot.filterItems
                delegate: Item {
                    width: tabTrack.tabWidth
                    height: parent.height

                    readonly property bool isCurrent: index === islandRoot.currentModeIndex
                    readonly property color statusDotColor: islandRoot.tabStatusColor(index)

                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: (!parent.isCurrent && parent.statusDotColor !== "transparent") ? -1 : 0
                        text: modelData.icon
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        color: parent.isCurrent ? Theme.bgBase : Theme.textSecondary
                        opacity: parent.isCurrent ? 1.0 : (tabHover.hovered ? 0.95 : 0.72)
                        scale: tabMouse.pressed ? 0.88 : 1.0
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                        Behavior on scale { NumberAnimation { duration: islandRoot.animFastDuration; easing.type: islandRoot.animEasing } }
                    }

                    // Точка-индикатор поглощённой боковой капли на неактивной вкладке
                    Rectangle {
                        visible: !parent.isCurrent && parent.statusDotColor !== "transparent"
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 4
                        height: 4
                        radius: 2
                        color: parent.statusDotColor
                    }

                    HoverHandler { id: tabHover }
                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: islandRoot.selectMode(index)
                    }
                }
            }
        }
    }

    // Контейнер активного фильтра
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true

        Repeater {
            id: expandedRepeater
            model: islandRoot.filterItems
            delegate: Loader {
                id: filterLoader
                readonly property bool isCurrent: index === islandRoot.currentModeIndex
                anchors.fill: parent
                active: false
                function ensureLoaded() {
                    if (!active && islandRoot.expanded && isCurrent) active = true;
                }
                onIsCurrentChanged: ensureLoaded()
                Component.onCompleted: ensureLoaded()
                Connections {
                    target: islandRoot
                    function onExpandedChanged() { filterLoader.ensureLoaded(); }
                }
                enabled: islandRoot.expanded && !islandRoot.liveToastActive && isCurrent
                z: isCurrent ? 2 : 1
                visible: opacity > 0.01
                opacity: isCurrent ? 1.0 : 0.0
                x: isCurrent ? 0 : (index < islandRoot.currentModeIndex ? -12 : 12)
                sourceComponent: modelData.expandedView

                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
            }
        }
    }
}
