import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

PanelWindow {
    id: islandWindow

    visible: SystemState.barVisible
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (islandWindow.liveToastActive && islandWindow.toastReplyOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 205
    color: "transparent"

    // Перехватываем курсор и клики строго по области самой капсулы
    mask: Region {
        item: islandCard
    }

    property int currentModeIndex: 0
    property bool expanded: false
    property bool liveToastActive: false
    property bool toastReplyOpen: false
    property real toastProgress: 1.0
    property bool switchPulse: false
    property date now: new Date()

    readonly property var filterItems: [
        clockFilter,
        mediaFilter,
        systemFilter,
        weatherFilter,
        networkFilter,
        pomoFilter,
        notifsFilter,
        devxFilter
    ]

    readonly property var activeFilter: filterItems[currentModeIndex]

    function triggerSwitchPulse() {
        switchPulse = true;
        pulseResetTimer.restart();
    }

    function nextMode() {
        currentModeIndex = (currentModeIndex + 1) % filterItems.length;
        triggerSwitchPulse();
    }

    function prevMode() {
        currentModeIndex = (currentModeIndex - 1 + filterItems.length) % filterItems.length;
        triggerSwitchPulse();
    }

    function selectMode(idx) {
        if (idx >= 0 && idx < filterItems.length && idx !== currentModeIndex) {
            currentModeIndex = idx;
            triggerSwitchPulse();
        }
    }

    function collapse() {
        expanded = false;
    }

    ClockFilter   { id: clockFilter;   now: islandWindow.now; expanded: islandWindow.expanded; onRequestCollapse: islandWindow.collapse() }
    MediaFilter   { id: mediaFilter;   expanded: islandWindow.expanded; onRequestCollapse: islandWindow.collapse() }
    SystemFilter  { id: systemFilter;  expanded: islandWindow.expanded; onRequestCollapse: islandWindow.collapse() }
    WeatherFilter { id: weatherFilter; expanded: islandWindow.expanded; onRequestCollapse: islandWindow.collapse() }
    NetworkFilter { id: networkFilter; expanded: islandWindow.expanded; onRequestCollapse: islandWindow.collapse() }
    PomoFilter    { id: pomoFilter;    expanded: islandWindow.expanded; onRequestCollapse: islandWindow.collapse() }
    NotifsFilter  { id: notifsFilter;  expanded: islandWindow.expanded; onRequestCollapse: islandWindow.collapse() }
    DevxFilter    { id: devxFilter;    expanded: islandWindow.expanded; onRequestCollapse: islandWindow.collapse() }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: islandWindow.now = new Date()
    }

    Timer {
        id: pulseResetTimer
        interval: 260
        onTriggered: islandWindow.switchPulse = false
    }

    Connections {
        target: SystemState
        function onActiveTrackPlayingChanged() {
            if (SystemState.activeTrackPlaying && islandWindow.currentModeIndex === 0) {
                islandWindow.selectMode(1);
            }
        }
    }


    function appGlyph(name) {
        let n = (name || "").toLowerCase();
        if (n.indexOf("telegram") !== -1) return "󰈎";
        if (n.indexOf("discord") !== -1) return "󰙯";
        if (n.indexOf("github") !== -1) return "󰊤";
        if (n.indexOf("spotify") !== -1 || n.indexOf("music") !== -1 || n.indexOf("mpv") !== -1) return "󰎆";
        if (n.indexOf("firefox") !== -1 || n.indexOf("zen") !== -1 || n.indexOf("chrom") !== -1) return "󰖟";
        if (n.indexOf("battery") !== -1 || n.indexOf("power") !== -1) return "󰂄";
        return "󰂚";
    }

    NumberAnimation {
        id: toastProgressAnim
        target: islandWindow
        property: "toastProgress"
        from: 1.0
        to: 0.0
        duration: 5000
        running: islandWindow.liveToastActive && !islandWindow.toastReplyOpen
        onFinished: {
            if (islandWindow.liveToastActive && !islandWindow.toastReplyOpen) {
                islandWindow.liveToastActive = false;
                islandWindow.expanded = false;
            }
        }
    }

    Connections {
        target: NotifService
        function onLastNotifSeqChanged() {
            islandWindow.toastReplyOpen = false;
            islandWindow.liveToastActive = true;
            islandWindow.expanded = true;
            toastProgressAnim.restart();
        }
    }

    Timer {
        id: hoverCloseTimer
        interval: 340
        onTriggered: {
            if (islandWindow.liveToastActive) return;
            if (!islandHover.hovered) {
                islandWindow.expanded = false;
            }
        }
    }

    // =========================================================================
    // COLOROS 17 FLUID CLOUD CONTAINER (ЧИСТАЯ ГЕОМЕТРИЯ + ЖИДКАЯ ПРУЖИНА)
    // =========================================================================
    // Трюк с отрицательным topMargin (-cornerRadius) скрывает верхние скругления
    // за верхним краем экрана, оставляя чистый бесшовный контур только снизу и по бокам.

    Timer {
        id: smartNotifTimer
        interval: 4500
        onTriggered: {
            root.smartNotifPeek = false;
            root.currentModeIndex = root._prevModeIdx;
        }
    }

    Connections {
        target: NotifService
        function onLastNotifSeqChanged() {
            let idx = root.filters.indexOf("notifs");
            if (idx !== -1) {
                if (!root.smartNotifPeek && root.currentModeIndex !== idx) {
                    root._prevModeIdx = root.currentModeIndex;
                }
                root.currentModeIndex = idx;
                root.smartNotifPeek = true;
                smartNotifTimer.restart();
            }
        }
    }
    Rectangle {
        id: islandCard
        property real cornerRadius: islandWindow.expanded ? 18 : 11

        anchors.top: parent.top
        anchors.topMargin: -cornerRadius
        anchors.horizontalCenter: parent.horizontalCenter

        width: islandWindow.expanded ? 424 : Math.max(156, compactRow.implicitWidth + 34)
        height: (islandWindow.expanded ? 162 : 28) + cornerRadius
        radius: cornerRadius

        color: Theme.bgBase
        border.width: 1
        border.color: (islandWindow.expanded || islandWindow.switchPulse)
                      ? Theme.accentPrimary
                      : Theme.borderActive
        clip: true
        antialiasing: true

        // Двухфазная физика ColorOS 17: сначала растекается ширина, затем с мягким overshoot раскрывается высота
        Behavior on width {
            SpringAnimation { spring: 4.3; damping: 0.34; epsilon: 0.2 }
        }
        Behavior on height {
            SpringAnimation { spring: 3.3; damping: 0.31; epsilon: 0.2 }
        }
        Behavior on cornerRadius {
            SpringAnimation { spring: 3.8; damping: 0.38; epsilon: 0.1 }
        }
        Behavior on border.color {
            ColorAnimation { duration: 180 }
        }

        // Мягкое внутреннее свечение ColorOS Luminous Edge при раскрытии или скролле
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, parent.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Theme.accentPrimary
            opacity: islandWindow.switchPulse ? 0.45 : (islandWindow.expanded ? 0.18 : 0.0)
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        }

        HoverHandler {
            id: islandHover
            onHoveredChanged: {
                if (hovered) {
                    hoverCloseTimer.stop();
                    islandWindow.expanded = true;
                } else {
                    hoverCloseTimer.restart();
                }
            }
        }

        WheelHandler {
            target: islandCard
            onWheel: (event) => {
                if (event.angleDelta.y > 0) islandWindow.prevMode();
                else islandWindow.nextMode();
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton | Qt.MiddleButton
            z: 1
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    islandWindow.nextMode();
                } else if (mouse.button === Qt.MiddleButton) {
                    if (islandWindow.activeFilter && islandWindow.activeFilter.onMiddleAction) {
                        islandWindow.activeFilter.onMiddleAction();
                    }
                }
            }
        }

        // =====================================================================
        // ВИД 1: КОМПАКТНАЯ ПОЛОСКА (ВИДИМАЯ ВЫСОТА 28px)
        // =====================================================================
        Row {
            id: compactRow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: islandCard.cornerRadius
            height: 28
            spacing: 8
            z: 5

            visible: opacity > 0.01
            opacity: islandWindow.expanded ? 0.0 : 1.0
            scale: islandWindow.expanded ? 0.92 : (islandWindow.switchPulse ? 1.03 : 1.0)
            transformOrigin: Item.Top

            Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }
            Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.45 } }

            // Иконка с фиксированной шириной слота, чтобы глиф не обрезался слева
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 15
                horizontalAlignment: Text.AlignHCenter
                text: islandWindow.activeFilter ? islandWindow.activeFilter.icon : ""
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: Theme.accentPrimary
            }

            Loader {
                id: compactLoader
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: islandWindow.activeFilter ? islandWindow.activeFilter.compactView : null
            }

            // Индикатор-точки с плавным перетеканием
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Repeater {
                    model: islandWindow.filterItems.length
                    delegate: Rectangle {
                        width: index === islandWindow.currentModeIndex ? 12 : 3
                        height: 3
                        radius: 1.5
                        color: index === islandWindow.currentModeIndex ? Theme.accentPrimary : Theme.matrixOff
                        Behavior on width { SpringAnimation { spring: 5.0; damping: 0.45 } }
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                }
            }
        }

        // =====================================================================
        // ВИД 2: РАСКРЫТАЯ КАРТОЧКА COLOROS 17 (ВИДИМАЯ ВЫСОТА 122px)
        // =====================================================================
        ColumnLayout {
            id: expandedCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.top: parent.top
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.bottomMargin: 11
            spacing: 8
            z: 5

            visible: opacity > 0.01
            opacity: islandWindow.expanded ? 1.0 : 0.0
            scale: islandWindow.expanded ? 1.0 : 0.92
            anchors.topMargin: islandCard.cornerRadius + (islandWindow.expanded ? 12 : 2)
            transformOrigin: Item.Top

            Behavior on opacity { NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
            Behavior on scale { SpringAnimation { spring: 3.6; damping: 0.34 } }
            Behavior on anchors.topMargin { SpringAnimation { spring: 3.6; damping: 0.34 } }

            // Верхний селектор 8 фильтров с плавной подсветкой активной вкладки
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: islandWindow.filterItems
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        radius: 7
                        color: index === islandWindow.currentModeIndex ? Theme.accentPrimary : Theme.bgElevated
                        scale: tabMouse.pressed ? 0.93 : 1.0

                        Behavior on color { ColorAnimation { duration: 160 } }
                        Behavior on scale { SpringAnimation { spring: 6.0; damping: 0.5 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: index === islandWindow.currentModeIndex ? Theme.bgBase : Theme.textSecondary
                        }

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: islandWindow.selectMode(index)
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.bgElevated
            }

            Loader {
                id: expandedLoader
                Layout.fillWidth: true
                Layout.fillHeight: true
                sourceComponent: islandWindow.activeFilter ? islandWindow.activeFilter.expandedView : null
            }
        }
  

        // === LIVE DYNAMIC ISLAND NOTIFICATION TOAST ===
        Item {
            id: liveToastCard
            anchors.fill: parent
            anchors.margins: 8
            z: 90
            opacity: islandWindow.liveToastActive ? 1.0 : 0.0
            visible: opacity > 0.02
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.fill: parent
                radius: 14
                color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.96)
                border.width: 1
                border.color: NotifService.latestUrgency === 2 ? "#F43F5E" : Theme.accentPrimary
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        radius: 19
                        color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.18)
                        border.width: 1.5
                        border.color: NotifService.latestUrgency === 2 ? "#F43F5E" : Theme.accentPrimary

                        Text {
                            anchors.centerIn: parent
                            text: islandWindow.appGlyph(NotifService.latestAppName + " " + NotifService.latestSummary)
                            font.family: Theme.fontMono
                            font.pixelSize: 17
                            color: NotifService.latestUrgency === 2 ? "#F43F5E" : Theme.accentPrimary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: (NotifService.latestAppName || "ALERT").toUpperCase()
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.accentPrimary
                            }

                            Rectangle {
                                height: 13
                                width: liveBadge.implicitWidth + 8
                                radius: 4
                                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.2)
                                Text {
                                    id: liveBadge
                                    anchors.centerIn: parent
                                    text: "NEW"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 7
                                    font.bold: true
                                    color: Theme.accentPrimary
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: NotifService.latestTime
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                color: Theme.textSecondary
                            }
                        }

                        Text {
                            visible: NotifService.latestSummary.length > 0
                            text: NotifService.latestSummary
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: NotifService.latestBody.length > 0
                            text: NotifService.latestBody
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textSecondary
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    ColumnLayout {
                        spacing: 4
                        Layout.alignment: Qt.AlignTop

                        Rectangle {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            radius: 6
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: Theme.borderDefault
                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.textSecondary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    islandWindow.toastReplyOpen = false;
                                    islandWindow.liveToastActive = false;
                                    islandWindow.expanded = false;
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            radius: 6
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: Theme.borderDefault
                            Text {
                                anchors.centerIn: parent
                                text: "󰂚"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.accentPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    islandWindow.selectMode(6);
                                    islandWindow.toastReplyOpen = false;
                                    islandWindow.liveToastActive = false;
                                }
                            }
                        }

                        Rectangle {
                            visible: NotifService.latestHasReply
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            radius: 6
                            color: islandWindow.toastReplyOpen ? Theme.accentPrimary : Theme.bgElevated
                            border.width: 1
                            border.color: Theme.accentPrimary
                            Text {
                                anchors.centerIn: parent
                                text: "󰑚"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: islandWindow.toastReplyOpen ? Theme.bgBase : Theme.accentPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: islandWindow.toastReplyOpen = !islandWindow.toastReplyOpen
                            }
                        }
                    }
                }

                Rectangle {
                    visible: islandWindow.toastReplyOpen && NotifService.latestHasReply
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    radius: 6
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.accentPrimary

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 6
                        spacing: 6

                        TextInput {
                            id: toastReplyField
                            Layout.fillWidth: true
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textPrimary
                            clip: true
                            focus: visible
                            Keys.onReturnPressed: {
                                NotifService.sendInlineReply(NotifService.latestId, text);
                                text = "";
                                islandWindow.toastReplyOpen = false;
                                islandWindow.liveToastActive = false;
                                islandWindow.expanded = false;
                            }
                            Keys.onEscapePressed: {
                                islandWindow.toastReplyOpen = false;
                                islandWindow.liveToastActive = false;
                                islandWindow.expanded = false;
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: toastReplyField.text.length === 0
                                text: NotifService.latestReplyPlaceholder
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: Theme.textSecondary
                            }
                        }

                        Text {
                            text: "↵"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.accentPrimary
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    NotifService.sendInlineReply(NotifService.latestId, toastReplyField.text);
                                    toastReplyField.text = "";
                                    islandWindow.toastReplyOpen = false;
                                    islandWindow.liveToastActive = false;
                                    islandWindow.expanded = false;
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 2
                    radius: 1
                    color: Qt.rgba(1, 1, 1, 0.08)

                    Rectangle {
                        width: parent.width * islandWindow.toastProgress
                        height: parent.height
                        radius: 1
                        color: NotifService.latestUrgency === 2 ? "#F43F5E" : Theme.accentPrimary
                    }
                }
            }
        }
    }
}
