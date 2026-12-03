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
    WlrLayershell.keyboardFocus: (islandWindow.hasActiveInput || (islandWindow.liveToastActive && islandWindow.toastReplyOpen))
                                  ? WlrKeyboardFocus.OnDemand
                                  : WlrKeyboardFocus.None

    anchors {
        top: true
        left: true
        right: true
    }

    // Окно Wayland автоматически расширяется под самую высокую карточку без обрезки
    implicitHeight: Math.max(260, Math.ceil(islandCard.height + 24))
    color: "transparent"

    readonly property int animDuration: 340
    readonly property int animFastDuration: 180
    readonly property int animEasing: Easing.OutQuint

    mask: Region {
        item: islandCard
        regions: [
            Region {
                item: detachedPill.visible ? detachedPill : null
            }
        ]
    }

    property int currentModeIndex: 0
    property bool expanded: false
    property bool liveToastActive: false
    property bool toastReplyOpen: false
    property real toastProgress: 1.0
    property bool switchPulse: false
    property date now: new Date()

    readonly property bool hasActiveInput: notifsFilter.hasActiveInput || pomoFilter.hasActiveInput

    property bool transientBurstActive: false
    property string transientIcon: ""
    property string transientText: ""
    property string transientActionCmd: ""
    property color transientColor: Theme.accentPrimary
    property var burstQueue: []
    property string _lastBatteryStatus: SystemState.batteryStatus

    readonly property var filterItems: [
        clockFilter,
        mediaFilter,
        systemFilter,
        weatherFilter,
        networkFilter,
        pomoFilter,
        notifsFilter,
        devxFilter,
        feedsFilter
    ]

    readonly property var activeFilter: filterItems[currentModeIndex]

    // Ссылка на загруженный expandedView активного фильтра
    readonly property Item activeExpandedItem: (expandedRepeater.count > currentModeIndex && expandedRepeater.itemAt(currentModeIndex))
                                               ? expandedRepeater.itemAt(currentModeIndex).item
                                               : null

    // Служебная высота шапки (10 topMargin + 24 tabBar + 8 spacing + 1 divider + 8 spacing + 10 bottomMargin = 61px)
    readonly property real expandedChromeOverhead: 61

    readonly property real activeExpandedHeight: {
        if (islandWindow.liveToastActive) return islandWindow.toastReplyOpen ? 142 : 108;

        // 1. Если фильтр сам отдаёт реальный implicitHeight контента — берём его + обвязку
        if (activeExpandedItem && activeExpandedItem.implicitHeight > 20) {
            return Math.ceil(activeExpandedItem.implicitHeight + expandedChromeOverhead);
        }
        // 2. Иначе берём заявленный expandedHeight фильтра И добавляем обвязку, чтобы низ не срезался
        if (activeFilter && activeFilter.expandedHeight !== undefined) {
            return Math.ceil(activeFilter.expandedHeight + expandedChromeOverhead);
        }
        return 220;
    }

    property real _stableCompactWidth: 180
    readonly property real _rawCompactWidth: Math.max(164, Math.ceil((compactRow.implicitWidth + 32) / 4) * 4)
    on_RawCompactWidthChanged: {
        if (Math.abs(_rawCompactWidth - _stableCompactWidth) >= 4) {
            _stableCompactWidth = _rawCompactWidth;
        }
    }
    Component.onCompleted: _stableCompactWidth = _rawCompactWidth

    // =========================================================================
    // ЛОГИКА ОТРЫВАЮЩЕЙСЯ КАПЛИ (SPLIT / DETACHMENT)
    // =========================================================================
    readonly property var detachedState: {
        if (islandWindow.expanded || islandWindow.liveToastActive) {
            return { active: false, icon: "", text: "", color: Theme.accentPrimary, pulsing: false, targetIdx: -1 };
        }

        if (islandWindow.transientBurstActive) {
            return {
                active: true,
                icon: islandWindow.transientIcon,
                text: islandWindow.transientText,
                color: islandWindow.transientColor,
                pulsing: false,
                targetIdx: currentModeIndex
            };
        }

        if ((SystemState.isRecording || SystemState.screenShareActive || SystemState.camActive) && currentModeIndex !== 6) {
            return {
                active: true,
                icon: SystemState.camActive ? "󰄀" : "󰑋",
                text: "REC",
                color: "#F43F5E",
                pulsing: true,
                targetIdx: 6
            };
        }

        if ((pomoFilter.timerRunning || pomoFilter.swRunning || pomoFilter.breathRunning) && currentModeIndex !== 5) {
            let tText = pomoFilter.timerRunning
                        ? pomoFilter.fmtMMSS(pomoFilter.timerLeft)
                        : (pomoFilter.swRunning ? pomoFilter.fmtStopwatch(pomoFilter.swDeciseconds) : (pomoFilter.breathSecLeft + "s"));
            return {
                active: true,
                icon: "󰔟",
                text: tText,
                color: Theme.accentPrimary,
                pulsing: true,
                targetIdx: 5
            };
        }

        if (SystemState.activeTrackPlaying && currentModeIndex !== 1) {
            let eqGlyphs = ["▁", "▂", "▃", "▄", "▅", "▆", "▇", "█"];
            let bars = mediaFilter.cavaBars || [0.2, 0.5, 0.3, 0.6];
            let eqStr = "";
            for (let i = 0; i < 4; i++) {
                let idx = Math.min(7, Math.floor((bars[i] || 0.2) * 8));
                eqStr += eqGlyphs[idx];
            }
            return {
                active: true,
                icon: eqStr,
                text: "",
                color: Theme.accentPrimary,
                pulsing: false,
                targetIdx: 1
            };
        }

        return { active: false, icon: "", text: "", color: Theme.accentPrimary, pulsing: false, targetIdx: -1 };
    }

    function _applyBurstItem(item) {
        transientIcon = item.icon;
        transientText = item.text;
        transientColor = item.color || Theme.accentPrimary;
        transientActionCmd = item.actionCmd || "";
        transientBurstActive = true;
        transientTimer.interval = item.durationMs || 3000;
        transientTimer.restart();
    }

    function triggerTransientBurst(icon, text, color, durationMs, actionCmd) {
        let entry = {
            icon: icon,
            text: text,
            color: color || Theme.accentPrimary,
            durationMs: durationMs || 3000,
            actionCmd: actionCmd || ""
        };
        if (transientBurstActive) {
            if (transientText !== text && burstQueue.length < 3) {
                let q = burstQueue.slice();
                q.push(entry);
                burstQueue = q;
            }
            return;
        }
        _applyBurstItem(entry);
    }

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
        notifsFilter.replyingNotifId = -1;
        pomoFilter.hasActiveInput = false;
        toastReplyOpen = false;
        expanded = false;
    }

    // Экземпляры всех 9 фильтров
    ClockFilter {
        id: clockFilter
        now: islandWindow.now
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
        onRequestSwitchFilter: (targetId) => {
            let idx = islandWindow.filterItems.findIndex(f => f.filterId === targetId);
            if (idx !== -1) { islandWindow.selectMode(idx); islandWindow.expanded = true; }
        }
        onRequestBurst: (bIcon, bText, bColor, dur) => {
            islandWindow.triggerTransientBurst(bIcon, bText, bColor, dur, "");
        }
    }
    MediaFilter {
        id: mediaFilter
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
    }
    SystemFilter {
        id: systemFilter
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
        onRequestBurst: (bIcon, bText, bColor, dur, cmd) => {
            islandWindow.triggerTransientBurst(bIcon, bText, bColor, dur, cmd);
        }
    }
    WeatherFilter {
        id: weatherFilter
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
    }
    NetworkFilter {
        id: networkFilter
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
        onRequestBurst: (bIcon, bText, bColor, dur, cmd) => {
            islandWindow.triggerTransientBurst(bIcon, bText, bColor, dur, cmd);
        }
    }
    PomoFilter {
        id: pomoFilter
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
    }
    NotifsFilter {
        id: notifsFilter
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
    }
    DevxFilter {
        id: devxFilter
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
        onRequestBurst: (bIcon, bText, bColor, dur, cmd) => {
            islandWindow.triggerTransientBurst(bIcon, bText, bColor, dur, cmd);
        }
    }
    FeedsFilter {
        id: feedsFilter
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: islandWindow.now = new Date()
    }

    Timer {
        id: pulseResetTimer
        interval: 220
        onTriggered: islandWindow.switchPulse = false
    }

    Timer {
        id: transientTimer
        interval: 3500
        onTriggered: {
            if (islandWindow.burstQueue.length > 0) {
                let nextItem = islandWindow.burstQueue[0];
                islandWindow.burstQueue = islandWindow.burstQueue.slice(1);
                islandWindow._applyBurstItem(nextItem);
            } else {
                islandWindow.transientBurstActive = false;
            }
        }
    }

    Connections {
        target: SystemState

        function onBatteryStatusChanged() {
            let st = (SystemState.batteryStatus || "").toLowerCase();
            if (st !== islandWindow._lastBatteryStatus) {
                islandWindow._lastBatteryStatus = st;
                if (st.indexOf("charg") !== -1 && st.indexOf("discharg") === -1) {
                    islandWindow.triggerTransientBurst("󰂄", SystemState.batteryPercent + "%", "#22C55E", 3500, "");
                }
            }
        }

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
                if (!islandHover.hovered) islandWindow.expanded = false;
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
        interval: 320
        onTriggered: {
            if (islandWindow.liveToastActive || islandWindow.hasActiveInput) return;
            if (!islandHover.hovered) {
                islandWindow.expanded = false;
            }
        }
    }

    // =========================================================================
    // ОТДЕЛЯЮЩАЯСЯ КАПЛЯ
    // =========================================================================
    DetachedPill {
        id: detachedPill
        anchorCard: islandCard
        side: "left"
        swallowing: islandWindow.expanded || islandWindow.liveToastActive
        z: 2

        active: islandWindow.detachedState.active
        icon: islandWindow.detachedState.icon
        text: islandWindow.detachedState.text
        accentColor: islandWindow.detachedState.color
        pulsing: islandWindow.detachedState.pulsing

        onClicked: {
            if (islandWindow.transientBurstActive) {
                if (islandWindow.transientActionCmd !== "") {
                    Quickshell.execDetached(["sh", "-c", islandWindow.transientActionCmd]);
                }
                islandWindow.transientBurstActive = false;
                return;
            }
            let idx = islandWindow.detachedState.targetIdx;
            if (idx >= 0) {
                islandWindow.selectMode(idx);
                islandWindow.expanded = true;
            }
        }

        onDoubleClicked: {
            if (islandWindow.detachedState.targetIdx === 1) {
                SystemState.nextTrack();
            } else if (islandWindow.detachedState.targetIdx === 5 && pomoFilter.timerRunning) {
                pomoFilter.timerRunning = false;
            }
        }

        onWheelDelta: (deltaY) => {
            if (islandWindow.detachedState.targetIdx === 1) {
                Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", deltaY > 0 ? "5%+" : "5%-"]);
            } else if (islandWindow.detachedState.targetIdx === 5 && pomoFilter.timerRunning) {
                pomoFilter.timerLeft = Math.max(60, pomoFilter.timerLeft + (deltaY > 0 ? 60 : -60));
            }
        }
    }

    // =========================================================================
    // ОСНОВНАЯ КАПСУЛА ОСТРОВА
    // =========================================================================
    Rectangle {
        id: islandCard
        property real cornerRadius: islandWindow.expanded ? 18 : 14

        anchors.top: parent.top
        anchors.topMargin: -cornerRadius
        anchors.horizontalCenter: parent.horizontalCenter

        width: islandWindow.expanded ? 452 : islandWindow._stableCompactWidth
        height: (islandWindow.expanded ? islandWindow.activeExpandedHeight : 28) + cornerRadius
        radius: cornerRadius
        z: 5

        color: Theme.bgBase
        border.width: 1
        border.color: (islandWindow.expanded || islandWindow.switchPulse)
                      ? Theme.accentPrimary
                      : Theme.borderActive
        clip: true
        antialiasing: true

        Keys.onEscapePressed: islandWindow.collapse()

        Behavior on width {
            NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing }
        }
        Behavior on height {
            NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing }
        }
        Behavior on cornerRadius {
            NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing }
        }
        Behavior on border.color {
            ColorAnimation { duration: islandWindow.animFastDuration; easing.type: Easing.OutCubic }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, parent.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Theme.accentPrimary
            opacity: islandWindow.switchPulse ? 0.38 : (islandWindow.expanded ? 0.14 : 0.0)
            Behavior on opacity { NumberAnimation { duration: islandWindow.animFastDuration; easing.type: Easing.OutCubic } }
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
            enabled: !islandWindow.expanded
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
                        islandWindow.activeFilter.onMiddleAction(mouse.modifiers);
                    }
                }
            }
        }

        // =====================================================================
        // ВИД 1: КОМПАКТНАЯ ПОЛОСКА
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
            scale: islandWindow.expanded ? 0.88 : (islandWindow.switchPulse ? 1.02 : 1.0)
            transformOrigin: Item.Top

            Behavior on opacity {
                NumberAnimation { duration: islandWindow.expanded ? 90 : 180; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 15
                horizontalAlignment: Text.AlignHCenter
                text: islandWindow.activeFilter ? islandWindow.activeFilter.icon : ""
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: Theme.accentPrimary
            }

            Item {
                anchors.verticalCenter: parent.verticalCenter
                height: 28
                property Item activeCompactItem: (compactRepeater.count > islandWindow.currentModeIndex && compactRepeater.itemAt(islandWindow.currentModeIndex))
                                                 ? compactRepeater.itemAt(islandWindow.currentModeIndex).item
                                                 : null
                width: activeCompactItem ? activeCompactItem.implicitWidth : 0

                Repeater {
                    id: compactRepeater
                    model: islandWindow.filterItems
                    delegate: Loader {
                        anchors.verticalCenter: parent.verticalCenter
                        active: true
                        visible: opacity > 0.01
                        opacity: index === islandWindow.currentModeIndex ? 1.0 : 0.0
                        x: index === islandWindow.currentModeIndex ? 0 : (index < islandWindow.currentModeIndex ? -6 : 6)
                        sourceComponent: modelData.compactView

                        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                    }
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Repeater {
                    model: islandWindow.filterItems.length
                    delegate: Rectangle {
                        width: index === islandWindow.currentModeIndex ? 11 : 3
                        height: 3
                        radius: 1.5
                        color: index === islandWindow.currentModeIndex ? Theme.accentPrimary : Theme.matrixOff
                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                }
            }
        }

        // =====================================================================
        // ВИД 2: РАСКРЫТАЯ КАРТОЧКА (С ПОЛНОЙ ВЫСОТОЙ ПОД КАЖДЫЙ ФИЛЬТР)
        // =====================================================================
        ColumnLayout {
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

            readonly property bool showExpanded: islandWindow.expanded && !islandWindow.liveToastActive
            visible: opacity > 0.01 && !islandWindow.liveToastActive
            opacity: showExpanded ? 1.0 : 0.0
            scale: showExpanded ? 1.0 : 0.92
            anchors.topMargin: islandCard.cornerRadius + (showExpanded ? 10 : 0)
            transformOrigin: Item.Top

            Behavior on opacity {
                NumberAnimation { duration: expandedCol.showExpanded ? 220 : 95; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing }
            }
            Behavior on anchors.topMargin {
                NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing }
            }

            // Верхний селектор 9 фильтров
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 24

                WheelHandler {
                    onWheel: (event) => {
                        if (event.angleDelta.y > 0) islandWindow.prevMode();
                        else islandWindow.nextMode();
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: 4

                    Repeater {
                        model: islandWindow.filterItems
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            radius: 7
                            color: index === islandWindow.currentModeIndex ? Theme.accentPrimary : Theme.bgElevated
                            scale: tabMouse.pressed ? 0.94 : 1.0

                            Behavior on color { ColorAnimation { duration: 150 } }
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutQuint } }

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
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.bgElevated
            }

            // Контейнер активного фильтра
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                Repeater {
                    id: expandedRepeater
                    model: islandWindow.filterItems
                    delegate: Loader {
                        anchors.fill: parent
                        active: islandWindow.expanded || index === islandWindow.currentModeIndex
                        visible: opacity > 0.01
                        opacity: index === islandWindow.currentModeIndex ? 1.0 : 0.0
                        x: index === islandWindow.currentModeIndex ? 0 : (index < islandWindow.currentModeIndex ? -14 : 14)
                        sourceComponent: modelData.expandedView

                        Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                    }
                }
            }
        }

        // =====================================================================
        // ВИД 3: LIVE DYNAMIC ISLAND NOTIFICATION TOAST
        // =====================================================================
        Item {
            id: liveToastCard
            anchors.fill: parent
            anchors.topMargin: islandCard.cornerRadius + 6
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.bottomMargin: 8
            z: 90
            opacity: islandWindow.liveToastActive ? 1.0 : 0.0
            visible: opacity > 0.02
            Behavior on opacity { NumberAnimation { duration: islandWindow.liveToastActive ? 180 : 80; easing.type: Easing.OutCubic } }

            ColumnLayout {
                anchors.fill: parent
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 18
                        color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.16)
                        border.width: 1.5
                        border.color: NotifService.latestUrgency === 2 ? "#F43F5E" : Theme.accentPrimary

                        Text {
                            anchors.centerIn: parent
                            text: islandWindow.appGlyph(NotifService.latestAppName + " " + NotifService.latestSummary)
                            font.family: Theme.fontMono
                            font.pixelSize: 16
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