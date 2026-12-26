pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../Shared"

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
    anchors.topMargin: islandRoot.islandCard.cornerRadius + 10
    spacing: 8
    z: 5

    readonly property var sty: islandRoot.sty
    readonly property bool showExpanded: islandRoot.expanded && !islandRoot.liveToastActive
    enabled: showExpanded
    visible: opacity > 0.01 && !islandRoot.liveToastActive
    opacity: showExpanded ? 1.0 : 0.0
    scale: showExpanded ? 1.0 : 0.95
    transformOrigin: Item.Top
    transform: Translate {
        y: expandedCol.showExpanded ? 0 : -10
        Behavior on y { enabled: expandedCol.sty.allowAnims; NumberAnimation { duration: expandedCol.islandRoot.animDuration; easing.type: expandedCol.islandRoot.animEasing } }
    }

    Behavior on opacity { enabled: expandedCol.sty.allowAnims; NumberAnimation { duration: expandedCol.sty.dur(expandedCol.showExpanded ? 200 : 90); easing.type: Easing.OutCubic } }
    Behavior on scale { enabled: expandedCol.sty.allowAnims; NumberAnimation { duration: expandedCol.islandRoot.animDuration; easing.type: expandedCol.islandRoot.animEasing } }

    // =========================================================================
    // ЮВЕЛИРНЫЙ СЕГМЕНТИРОВАННЫЙ ДОК ВКЛАДОК + КИСТОЧКА СТИЛЯ (ТОЛЬКО В РАСКРЫТОМ ВИДЕ)
    // =========================================================================
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        spacing: 6

        Rectangle {
            id: tabTrack
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: expandedCol.sty.rad(11)
            color: expandedCol.sty.trackBg
            border.width: 1
            border.color: expandedCol.sty.borderSubtle
            clip: true

        readonly property int tabCount: expandedCol.islandRoot.filterItems.length
        readonly property real innerWidth: Math.max(0, width - 6)
        readonly property real tabWidth: tabCount > 0 ? (innerWidth / tabCount) : 0
        readonly property bool isFilledThumb: expandedCol.sty.selStyle === "fill" || expandedCol.sty.selStyle === "manga"

        WheelHandler {
            enabled: expandedCol.showExpanded
            onWheel: (event) => {
                if (event.angleDelta.y > 0) expandedCol.islandRoot.prevMode();
                else expandedCol.islandRoot.nextMode();
            }
        }

        // Плавающий активный бегунок (GPU Translate вместо Behavior on x)
        Rectangle {
            id: activeThumb
            x: 3
            y: 3
            width: tabTrack.tabWidth
            height: parent.height - 6
            radius: Math.max(4, tabTrack.radius - 2)

            transform: Translate {
                x: expandedCol.islandRoot.currentModeIndex * tabTrack.tabWidth
                Behavior on x { enabled: expandedCol.sty.allowAnims; NumberAnimation { duration: expandedCol.sty.dur(230); easing.type: expandedCol.sty.easeStd } }
            }

            color: tabTrack.isFilledThumb
                   ? expandedCol.sty.accent
                   : (expandedCol.sty.selStyle === "tint"
                      ? Qt.alpha(expandedCol.sty.accent, expandedCol.sty.isDark ? 0.22 : 0.16)
                      : (expandedCol.sty.selStyle === "indicator" ? expandedCol.sty.card : "transparent"))
            border.width: (expandedCol.sty.selStyle === "outline")
                          ? 1.5
                          : ((expandedCol.sty.selStyle === "tint" || expandedCol.sty.selStyle === "indicator") ? 1 : 0)
            border.color: expandedCol.sty.selStyle === "indicator"
                          ? expandedCol.sty.border
                          : Qt.alpha(expandedCol.sty.accent, expandedCol.sty.selStyle === "outline" ? 0.90 : 0.45)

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
                opacity: expandedCol.sty.isDark ? 0.28 : 0.45
            }

            // Фирменная нижняя полоска для Fluent (indicator) и DevX System (manga)
            Rectangle {
                visible: expandedCol.sty.selStyle === "indicator" || expandedCol.sty.selStyle === "manga"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: expandedCol.sty.selStyle === "indicator" ? 2 : 1.5
                width: Math.max(12, parent.width * 0.42)
                height: 2
                radius: 1
                color: expandedCol.sty.selStyle === "manga" ? expandedCol.sty.onAccent : expandedCol.sty.accent
                opacity: expandedCol.sty.selStyle === "manga" ? 0.72 : 0.95
            }

            Behavior on color { enabled: expandedCol.sty.allowAnims; ColorAnimation { duration: expandedCol.islandRoot.animFastDuration } }
        }

        Row {
            anchors.fill: parent
            anchors.margins: 3

            Repeater {
                model: expandedCol.islandRoot.filterItems
                delegate: Item {
                    id: tabDelegate
                    required property var modelData
                    required property int index
                    width: tabTrack.tabWidth
                    height: parent.height

                    readonly property bool isCurrent: index === expandedCol.islandRoot.currentModeIndex
                    readonly property color statusDotColor: expandedCol.islandRoot.tabStatusColor(index)

                    // Деликатная ховер-подложка на неактивной вкладке
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: Math.max(3, tabTrack.radius - 3)
                        color: Qt.alpha(expandedCol.sty.text, expandedCol.sty.isDark ? 0.065 : 0.055)
                        opacity: (!tabDelegate.isCurrent && tabHover.hovered) ? 1.0 : 0.0
                        Behavior on opacity { enabled: expandedCol.sty.allowAnims; NumberAnimation { duration: expandedCol.islandRoot.animFastDuration } }
                    }

                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: (!tabDelegate.isCurrent && tabDelegate.statusDotColor !== "transparent") ? -1.5 : 0
                        text: tabDelegate.modelData.icon
                        textFormat: Text.PlainText
                        font.family: expandedCol.sty.fontMono
                        font.pixelSize: 12
                        color: tabDelegate.isCurrent
                               ? (tabTrack.isFilledThumb ? expandedCol.sty.onAccent : expandedCol.sty.accent)
                               : (tabHover.hovered ? expandedCol.sty.text : expandedCol.sty.textDim)
                        opacity: tabDelegate.isCurrent ? 1.0 : (tabHover.hovered ? 0.96 : 0.76)
                        scale: tabMouse.pressed ? 0.86 : (tabDelegate.isCurrent ? 1.06 : 1.0)
                        Behavior on color { enabled: expandedCol.sty.allowAnims; ColorAnimation { duration: expandedCol.islandRoot.animFastDuration } }
                        Behavior on opacity { enabled: expandedCol.sty.allowAnims; NumberAnimation { duration: expandedCol.sty.dur(120) } }
                        Behavior on scale { enabled: expandedCol.sty.allowAnims; NumberAnimation { duration: expandedCol.islandRoot.animFastDuration; easing.type: expandedCol.sty.easeEmph } }
                    }

                    // Аккуратный статус-индикатор поглощённой боковой капли
                    Rectangle {
                        visible: !tabDelegate.isCurrent && tabDelegate.statusDotColor !== "transparent"
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: expandedCol.sty.iconStyle === "circle" ? 4 : 6
                        height: expandedCol.sty.iconStyle === "circle" ? 4 : 2
                        radius: expandedCol.sty.iconStyle === "circle" ? 2 : 1
                        color: tabDelegate.statusDotColor
                    }

                    HoverHandler {
                        id: tabHover
                        enabled: expandedCol.showExpanded
                    }
                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: expandedCol.islandRoot.selectMode(tabDelegate.index)
                    }
                }
            }
        }
        }

        StyleTriggerBtn_UI {
            Layout.alignment: Qt.AlignVCenter
            moduleId: "island"
            moduleTitle: "Dynamic Island"
            btnSize: 28
        }
    }

    // Контейнер активного фильтра (ленивый Loader с выгрузкой неактивных вкладок)
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true

        Repeater {
            id: expandedRepeater
            model: expandedCol.islandRoot.filterItems
            delegate: Loader {
                id: filterLoader
                required property var modelData
                required property int index
                readonly property bool isCurrent: index === expandedCol.islandRoot.currentModeIndex
                readonly property bool wantLoaded: expandedCol.showExpanded && isCurrent
                anchors.fill: parent
                active: false

                onWantLoadedChanged: {
                    if (wantLoaded) {
                        unloadTimer.stop();
                        active = true;
                    } else if (active) {
                        unloadTimer.restart();
                    }
                }
                Component.onCompleted: {
                    if (wantLoaded) active = true;
                }
                Component.onDestruction: unloadTimer.stop()

                Timer {
                    id: unloadTimer
                    interval: 420
                    onTriggered: {
                        let keepAlive = (filterLoader.modelData.hasActiveDrawer === true)
                                        || (filterLoader.modelData.hasActiveInput === true);
                        if (!filterLoader.wantLoaded && !keepAlive) {
                            filterLoader.active = false;
                        }
                    }
                }

                enabled: expandedCol.showExpanded && isCurrent
                z: isCurrent ? 2 : 1
                visible: opacity > 0.01
                opacity: isCurrent ? 1.0 : 0.0
                transform: Translate {
                    x: filterLoader.isCurrent ? 0 : (filterLoader.index < expandedCol.islandRoot.currentModeIndex ? -14 : 14)
                    Behavior on x { enabled: expandedCol.sty.allowAnims; NumberAnimation { duration: expandedCol.sty.dur(235); easing.type: expandedCol.sty.easeStd } }
                }
                sourceComponent: modelData.expandedView

                Behavior on opacity { enabled: expandedCol.sty.allowAnims; NumberAnimation { duration: expandedCol.sty.dur(165); easing.type: Easing.OutCubic } }
            }
        }
    }
}
