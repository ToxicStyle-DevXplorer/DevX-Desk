import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"

PanelWindow {
    id: islandWindow

    // =========================================================================
    // IPC-ИНТЕРФЕЙС ДЛЯ HYPRLAND / ВНЕШНИХ СКРИПТОВ
    // =========================================================================
    IpcHandler {
        target: "island"

        // Переключить раскрытие/сворачивание текущего острова
        function toggle() {
            if (islandWindow.expanded) {
                islandWindow.collapse();
            } else {
                islandWindow.expanded = true;
            }
        }

        // Открыть конкретный фильтр по filterId ("clock", "media", "system", "weather", "network", "pomo", "notifs", "devx", "feeds")
        // Если этот фильтр уже открыт и остров раскрыт — сворачивает его
        function open(filterId: string) {
            let idx = islandWindow.filterItems.findIndex(f => f.filterId === filterId);
            if (idx === -1) return;
            if (islandWindow.expanded && islandWindow.currentModeIndex === idx) {
                islandWindow.collapse();
            } else {
                islandWindow.selectMode(idx);
                islandWindow.expanded = true;
            }
        }

        // Листать вкладки с клавиатуры
        function next() { islandWindow.nextMode(); }
        function prev() { islandWindow.prevMode(); }

        // Выполнить среднее действие текущего фильтра (пауза, sync, очистка и т.д.)
        function action() {
            if (islandWindow.activeFilter && islandWindow.activeFilter.onMiddleAction) {
                islandWindow.activeFilter.onMiddleAction(0);
            }
        }

        // Принудительно свернуть остров и сбросить ввод
        function close() { islandWindow.collapse(); }
    }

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

    // Окно Wayland динамически подстраивается под высоту раскрытого острова без обрезки
    implicitHeight: Math.max(280, Math.ceil(islandCard.height + 28))
    color: "transparent"

    // Единые константы «шелковистой» физики ColorOS / iOS 17 без отскока
    readonly property int animDuration: 340
    readonly property int animFastDuration: 180
    readonly property int animEasing: Easing.OutQuint

    // Интерактивная маска строго по видимым границам капсулы и обеих активных капель
    mask: Region {
        item: islandCard
        regions: [
            Region {
                item: leftPill.visible ? leftPill : null
            },
            Region {
                item: rightPill.visible ? rightPill : null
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

    // Единый флаг активного текстового поля во всех фильтрах
    readonly property bool hasActiveInput: Boolean(
        notifsFilter.hasActiveInput ||
        pomoFilter.hasActiveInput ||
        feedsFilter.hasActiveInput ||
        (weatherFilter.hasActiveInput === true)
    )

    // Временные системные события с очередью
    property bool transientBurstActive: false
    property string transientIcon: ""
    property string transientText: ""
    property string transientActionCmd: ""
    property color transientColor: Theme.accentPrimary
    property var burstQueue: []
    property string _lastBatteryStatus: SystemState.batteryStatus
    property bool _lowBatWarned: false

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

    // Высота шапки табов и отступов: 10 topMargin + 24 tabBar + 8 spacing + 1 divider + 8 spacing + 10 bottomMargin = 61px
    readonly property real expandedChromeOverhead: 61

    readonly property real activeExpandedHeight: {
        if (islandWindow.liveToastActive) return islandWindow.toastReplyOpen ? 142 : 108;

        // 1. Приоритет: реальный implicitHeight содержимого фильтра + шапка
        if (activeExpandedItem && activeExpandedItem.implicitHeight > 20) {
            return Math.ceil(activeExpandedItem.implicitHeight + expandedChromeOverhead);
        }
        // 2. Фолбэк: ручной expandedHeight фильтра + шапка (чтобы нижние кнопки не срезались)
        if (activeFilter && activeFilter.expandedHeight !== undefined) {
            return Math.ceil(activeFilter.expandedHeight + expandedChromeOverhead);
        }
        return 220;
    }

    // Стабилизированная ширина свёрнутой капсулы (шаг 4px убирает дрожание от секунд)
    property real _stableCompactWidth: 180
    readonly property real _rawCompactWidth: Math.max(164, Math.ceil((compactRow.implicitWidth + 32) / 4) * 4)
    on_RawCompactWidthChanged: {
        if (Math.abs(_rawCompactWidth - _stableCompactWidth) >= 4) {
            _stableCompactWidth = _rawCompactWidth;
        }
    }
    Component.onCompleted: _stableCompactWidth = _rawCompactWidth

    // =========================================================================
    // ЛОГИКА ОТРЫВАЮЩИХСЯ КАПЕЛЬ (LEFT: АЛЕРТЫ/СТАТУСЫ, RIGHT: ТАЙМЕРЫ/МЕДИА)
    // =========================================================================
    readonly property var leftPillState: {
        if (islandWindow.expanded || islandWindow.liveToastActive) {
            return { active: false, icon: "", text: "", hoverText: "", color: Theme.accentPrimary, pulsing: false, badgeDot: false, badgeColor: "#F43F5E", progress: -1.0, targetIdx: -1 };
        }

        // 1. Запись экрана / камеры
        if ((SystemState.isRecording || SystemState.screenShareActive || SystemState.camActive) && currentModeIndex !== 6) {
            return {
                active: true,
                icon: SystemState.camActive ? "󰄀" : "󰑋",
                text: "REC",
                hoverText: "SCREEN LIVE",
                color: "#F43F5E",
                pulsing: true,
                badgeDot: true,
                badgeColor: "#F43F5E",
                progress: -1.0,
                targetIdx: 6
            };
        }

        // 2. Критические ошибки Quickshell или падение GitHub CI в DevX
        if ((devxFilter.qsErrorCount > 0 || devxFilter.ciStatus === "failure") && currentModeIndex !== 7) {
            let isQs = devxFilter.qsErrorCount > 0;
            return {
                active: true,
                icon: isQs ? "󰀦" : "󰅙",
                text: isQs ? ("QS:" + devxFilter.qsErrorCount) : "CI FAIL",
                hoverText: isQs ? "OPEN QS LOG" : (devxFilter.ciWorkflowName || "WORKFLOW FAILED"),
                color: "#F43F5E",
                pulsing: true,
                badgeDot: true,
                badgeColor: "#F43F5E",
                progress: -1.0,
                targetIdx: 7
            };
        }

        // 3. Непрочитанные уведомления (если открыта не вкладка Notifs)
        if (notifsFilter.unreadCount > 0 && currentModeIndex !== 6) {
            return {
                active: true,
                icon: "󱅫",
                text: String(notifsFilter.unreadCount),
                hoverText: "INBOX (" + notifsFilter.unreadCount + ")",
                color: Theme.accentPrimary,
                pulsing: false,
                badgeDot: true,
                badgeColor: Theme.accentPrimary,
                progress: -1.0,
                targetIdx: 6
            };
        }

        return { active: false, icon: "", text: "", hoverText: "", color: Theme.accentPrimary, pulsing: false, badgeDot: false, badgeColor: "#F43F5E", progress: -1.0, targetIdx: -1 };
    }

    readonly property var rightPillState: {
        if (islandWindow.expanded || islandWindow.liveToastActive) {
            return { active: false, icon: "", text: "", hoverText: "", color: Theme.accentPrimary, pulsing: false, badgeDot: false, progress: -1.0, targetIdx: -1 };
        }

        // 1. Временные системные всплески (копирование UUID, зарядка, SYNC и т.д.)
        if (islandWindow.transientBurstActive) {
            return {
                active: true,
                icon: islandWindow.transientIcon,
                text: islandWindow.transientText,
                hoverText: "",
                color: islandWindow.transientColor,
                pulsing: false,
                badgeDot: false,
                progress: -1.0,
                targetIdx: currentModeIndex
            };
        }

        // 2. Активный таймер Pomo / секундомер / дыхание с нижним прогресс-баром
        if ((pomoFilter.timerRunning || pomoFilter.swRunning || pomoFilter.breathRunning) && currentModeIndex !== 5) {
            let tText = pomoFilter.timerRunning
                        ? pomoFilter.fmtMMSS(pomoFilter.timerLeft)
                        : (pomoFilter.swRunning ? pomoFilter.fmtStopwatch(pomoFilter.swDeciseconds) : (pomoFilter.breathSecLeft + "s"));
            let prog = -1.0;
            if (pomoFilter.timerRunning && pomoFilter.timerTotal > 0) {
                prog = 1.0 - (pomoFilter.timerLeft / pomoFilter.timerTotal);
            } else if (pomoFilter.breathRunning && pomoFilter.breathSecTotal > 0) {
                prog = 1.0 - (pomoFilter.breathSecLeft / pomoFilter.breathSecTotal);
            }
            return {
                active: true,
                icon: "󰔟",
                text: tText,
                hoverText: pomoFilter.timerRunning ? (pomoFilter.isBreak ? "BREAK" : "FOCUS") : "POMO",
                color: Theme.accentPrimary,
                pulsing: true,
                badgeDot: false,
                progress: prog,
                targetIdx: 5
            };
        }

        // 3. Играющий трек Media (мини-эквалайзер + название при наведении)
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
                hoverText: SystemState.activeTrackTitle || "NOW PLAYING",
                color: Theme.accentPrimary,
                pulsing: false,
                badgeDot: false,
                progress: -1.0,
                targetIdx: 1
            };
        }

        // 4. Активные торренты в фоне
        if (SystemState.torrentActiveCount > 0 && !feedsFilter.torrentPaused && currentModeIndex !== 8) {
            return {
                active: true,
                icon: "󰇚",
                text: SystemState.torrentSpeed || (SystemState.torrentActiveCount + " DL"),
                hoverText: "TORRENTS (" + SystemState.torrentActiveCount + ")",
                color: "#22C55E",
                pulsing: false,
                badgeDot: false,
                progress: Number(SystemState.torrentProgress) > 0 ? Number(SystemState.torrentProgress) : -1.0,
                targetIdx: 8
            };
        }

        return { active: false, icon: "", text: "", hoverText: "", color: Theme.accentPrimary, pulsing: false, badgeDot: false, progress: -1.0, targetIdx: -1 };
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

    function switchToFilterId(targetId) {
        let idx = filterItems.findIndex(f => f.filterId === targetId);
        if (idx !== -1) {
            selectMode(idx);
            expanded = true;
        }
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
        feedsFilter.activeFxCalc = "";
        if (weatherFilter.hasActiveInput !== undefined) {
            weatherFilter.hasActiveInput = false;
        }
        toastReplyOpen = false;
        expanded = false;
    }

    // =========================================================================
    // ЭКЗЕМПЛЯРЫ ВСЕХ 9 ФИЛЬТРОВ + БЕЗОПАСНАЯ ПОДПИСКА НА СИГНАЛЫ
    // =========================================================================
    ClockFilter {
        id: clockFilter
        now: islandWindow.now
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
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
    }
    FeedsFilter {
        id: feedsFilter
        expanded: islandWindow.expanded
        onRequestCollapse: islandWindow.collapse()
    }

    // Единый обработчик сигналов requestBurst и requestSwitchFilter от всех 9 фильтров
    Instantiator {
        model: islandWindow.filterItems
        delegate: Connections {
            target: modelData
            ignoreUnknownSignals: true
            function onRequestBurst(bIcon, bText, bColor, dur, cmd) {
                islandWindow.triggerTransientBurst(bIcon, bText, bColor, dur, cmd || "");
            }
            function onRequestSwitchFilter(targetId) {
                islandWindow.switchToFilterId(targetId);
            }
        }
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
                    islandWindow._lowBatWarned = false;
                    islandWindow.triggerTransientBurst("󰂄", SystemState.batteryPercent + "%", "#22C55E", 3500, "");
                }
            }
        }

        function onBatteryPercentChanged() {
            let st = (SystemState.batteryStatus || "").toLowerCase();
            let isDischarging = st.indexOf("discharg") !== -1;
            if (isDischarging && SystemState.batteryPercent > 0 && SystemState.batteryPercent <= Config.batteryLowAlertPercent && !islandWindow._lowBatWarned) {
                islandWindow._lowBatWarned = true;
                islandWindow.triggerTransientBurst("󰁻", SystemState.batteryPercent + "%", "#F43F5E", 4000, "");
            } else if (SystemState.batteryPercent > Config.batteryLowAlertPercent + 5) {
                islandWindow._lowBatWarned = false;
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
        if (n.indexOf("telegram") !== -1 || n.indexOf("ayugram") !== -1) return "󰈎";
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
    // ЛЕВАЯ КАПЛЯ: АЛЕРТЫ DEVX (QS/CI), ЗАПИСЬ ЭКРАНА, СЧЁТЧИК УВЕДОМЛЕНИЙ
    // =========================================================================
    DetachedPill {
        id: leftPill
        anchorCard: islandCard
        side: "left"
        swallowing: islandWindow.expanded || islandWindow.liveToastActive
        z: 2

        active: islandWindow.leftPillState.active
        icon: islandWindow.leftPillState.icon
        text: islandWindow.leftPillState.text
        hoverText: islandWindow.leftPillState.hoverText
        accentColor: islandWindow.leftPillState.color
        pulsing: islandWindow.leftPillState.pulsing
        badgeDot: islandWindow.leftPillState.badgeDot
        badgeColor: islandWindow.leftPillState.badgeColor
        progress: islandWindow.leftPillState.progress

        onClicked: {
            let idx = islandWindow.leftPillState.targetIdx;
            if (idx === 7 && devxFilter.qsErrorCount > 0) {
                devxFilter.openQsLog();
                return;
            }
            if (idx >= 0) {
                islandWindow.selectMode(idx);
                islandWindow.expanded = true;
            }
        }

        onRightClicked: {
            if (islandWindow.leftPillState.targetIdx === 6) {
                notifsFilter.clearAllNotifs();
            }
        }
    }

    // =========================================================================
    // ПРАВАЯ КАПЛЯ: BURST-СОБЫТИЯ, ТАЙМЕР POMO С ПРОГРЕССОМ, МЕДИА, ТОРРЕНТЫ
    // =========================================================================
    DetachedPill {
        id: rightPill
        anchorCard: islandCard
        side: "right"
        swallowing: islandWindow.expanded || islandWindow.liveToastActive
        z: 2

        active: islandWindow.rightPillState.active
        icon: islandWindow.rightPillState.icon
        text: islandWindow.rightPillState.text
        hoverText: islandWindow.rightPillState.hoverText
        accentColor: islandWindow.rightPillState.color
        pulsing: islandWindow.rightPillState.pulsing
        badgeDot: islandWindow.rightPillState.badgeDot
        progress: islandWindow.rightPillState.progress

        onClicked: {
            if (islandWindow.transientBurstActive) {
                if (islandWindow.transientActionCmd !== "") {
                    Quickshell.execDetached(["sh", "-c", islandWindow.transientActionCmd]);
                }
                islandWindow.transientBurstActive = false;
                return;
            }
            let idx = islandWindow.rightPillState.targetIdx;
            if (idx >= 0) {
                islandWindow.selectMode(idx);
                islandWindow.expanded = true;
            }
        }

        onDoubleClicked: {
            let idx = islandWindow.rightPillState.targetIdx;
            if (idx === 1) {
                SystemState.nextTrack();
            } else if (idx === 5 && pomoFilter.timerRunning) {
                pomoFilter.timerRunning = false;
            } else if (idx === 8) {
                feedsFilter.toggleTorrents();
            }
        }

        onRightClicked: {
            if (islandWindow.transientBurstActive) {
                islandWindow.transientBurstActive = false;
            } else if (islandWindow.rightPillState.targetIdx === 1) {
                SystemState.playPause();
            }
        }

        onWheelDelta: (deltaY) => {
            let idx = islandWindow.rightPillState.targetIdx;
            if (idx === 1) {
                Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", deltaY > 0 ? "5%+" : "5%-"]);
            } else if (idx === 5 && pomoFilter.timerRunning) {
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

        width: islandWindow.expanded ? 456 : islandWindow._stableCompactWidth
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

        // Мягкое внутреннее свечение по контуру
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
        // ВИД 2: РАСКРЫТАЯ КАРТОЧКА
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

            // Контейнер активного фильтра со скользящим переходом между вкладками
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
                            onVisibleChanged: if (visible) forceActiveFocus()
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