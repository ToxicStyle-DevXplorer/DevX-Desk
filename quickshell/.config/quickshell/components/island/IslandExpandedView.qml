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
    scale: showExpanded ? 1.0 : 0.95
    anchors.topMargin: islandRoot.islandCard.cornerRadius + (showExpanded ? 10 : 0)
    transformOrigin: Item.Top

    Behavior on opacity { NumberAnimation { duration: Theme.uiDur(expandedCol.showExpanded ? 200 : 90); easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: islandRoot.animDuration; easing.type: islandRoot.animEasing } }
    Behavior on anchors.topMargin { NumberAnimation { duration: islandRoot.animDuration; easing.type: islandRoot.animEasing } }

    // =========================================================================
    // ЮВЕЛИРНЫЙ СЕГМЕНТИРОВАННЫЙ ДОК ВКЛАДОК (АДАПТАЦИЯ ПОД 12 СТИЛЕЙ SETTINGS)
    // =========================================================================
    Rectangle {
        id: tabTrack
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        radius: Theme.uiRad(11)
        color: Theme.uiTrackBg
        border.width: 1
        border.color: Theme.uiBorderSubtle
        clip: true

        readonly property int tabCount: islandRoot.filterItems.length
        readonly property real innerWidth: width - 6
        readonly property real tabWidth: tabCount > 0 ? (innerWidth / tabCount) : 0
        readonly property bool isFilledThumb: Theme.uiSelStyle === "fill" || Theme.uiSelStyle === "manga"

        WheelHandler {
            onWheel: (event) => {
                if (event.angleDelta.y > 0) islandRoot.prevMode();
                else islandRoot.nextMode();
            }
        }

        // Плавающий активный бегунок (меняет характер по uiSelStyle из Settings)
        Rectangle {
            id: activeThumb
            x: 3 + islandRoot.currentModeIndex * tabTrack.tabWidth
            y: 3
            width: tabTrack.tabWidth
            height: parent.height - 6
            radius: Math.max(4, tabTrack.radius - 2)

            color: tabTrack.isFilledThumb
                   ? Theme.uiAccent
                   : (Theme.uiSelStyle === "tint"
                      ? Qt.alpha(Theme.uiAccent, Theme.uiIsDark ? 0.22 : 0.16)
                      : (Theme.uiSelStyle === "indicator" ? Theme.uiCard : "transparent"))
            border.width: (Theme.uiSelStyle === "outline")
                          ? 1.5
                          : ((Theme.uiSelStyle === "tint" || Theme.uiSelStyle === "indicator") ? 1 : 0)
            border.color: Theme.uiSelStyle === "indicator"
                          ? Theme.uiBorder
                          : Qt.alpha(Theme.uiAccent, Theme.uiSelStyle === "outline" ? 0.90 : 0.45)

            // Деликатный верхний хрустальный блик на залитом бегунке
            Rectangle {
                visible: tabTrack.isFilledThumb
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                anchors.topMargin: 1
                height: 1
                radius: 0.5
                color: "#FFFFFF"
                opacity: Theme.uiIsDark ? 0.28 : 0.45
            }

            // Фирменная нижняя полоска для Fluent (indicator) и DevX System (manga)
            Rectangle {
                visible: Theme.uiSelStyle === "indicator" || Theme.uiSelStyle === "manga"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.uiSelStyle === "indicator" ? 2 : 1.5
                width: Math.max(12, parent.width * 0.42)
                height: 2
                radius: 1
                color: Theme.uiSelStyle === "manga" ? Theme.uiOnAccent : Theme.uiAccent
                opacity: Theme.uiSelStyle === "manga" ? 0.72 : 0.95
            }

            Behavior on x { NumberAnimation { duration: Theme.uiDur(230); easing.type: Theme.uiEaseStd } }
            Behavior on color { ColorAnimation { duration: islandRoot.animFastDuration } }
        }

        Row {
            anchors.fill: parent
            anchors.margins: 3

            Repeater {
                model: islandRoot.filterItems
                delegate: Item {
                    width: tabTrack.tabWidth
                    height: parent.height

                    readonly property bool isCurrent: index === islandRoot.currentModeIndex
                    readonly property color statusDotColor: islandRoot.tabStatusColor(index)

                    // Деликатная ховер-подложка на неактивной вкладке
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: Math.max(3, tabTrack.radius - 3)
                        color: Qt.alpha(Theme.uiText, Theme.uiIsDark ? 0.065 : 0.055)
                        opacity: (!parent.isCurrent && tabHover.hovered) ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: islandRoot.animFastDuration } }
                    }

                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: (!parent.isCurrent && parent.statusDotColor !== "transparent") ? -1.5 : 0
                        text: modelData.icon
                        font.family: Theme.uiFontMono
                        font.pixelSize: 12
                        color: parent.isCurrent
                               ? (tabTrack.isFilledThumb ? Theme.uiOnAccent : Theme.uiAccent)
                               : (tabHover.hovered ? Theme.uiText : Theme.uiTextDim)
                        opacity: parent.isCurrent ? 1.0 : (tabHover.hovered ? 0.96 : 0.76)
                        scale: tabMouse.pressed ? 0.86 : (parent.isCurrent ? 1.06 : 1.0)
                        Behavior on color { ColorAnimation { duration: islandRoot.animFastDuration } }
                        Behavior on opacity { NumberAnimation { duration: Theme.uiDur(120) } }
                        Behavior on scale { NumberAnimation { duration: islandRoot.animFastDuration; easing.type: Theme.uiEaseEmph } }
                    }

                    // Аккуратный статус-индикатор поглощённой боковой капли
                    Rectangle {
                        visible: !parent.isCurrent && parent.statusDotColor !== "transparent"
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Theme.uiIconStyle === "circle" ? 4 : 6
                        height: Theme.uiIconStyle === "circle" ? 4 : 2
                        radius: Theme.uiIconStyle === "circle" ? 2 : 1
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

    // Контейнер активного фильтра (ленивый Loader сохранён)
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
                x: isCurrent ? 0 : (index < islandRoot.currentModeIndex ? -14 : 14)
                sourceComponent: modelData.expandedView

                Behavior on opacity { NumberAnimation { duration: Theme.uiDur(165); easing.type: Easing.OutCubic } }
                Behavior on x { NumberAnimation { duration: Theme.uiDur(235); easing.type: Theme.uiEaseStd } }
            }
        }
    }
}
