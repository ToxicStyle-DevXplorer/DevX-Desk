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
    // НАСТРОЙКИ ПОВЕДЕНИЯ ТРЁХ СОСТОЯНИЙ (ПОЛОСКА -> ОСТАТОЧНАЯ КАПСУЛА -> КАРТОЧКА)
    // =========================================================================
    property bool autoHideStrip: true          // Сворачивать в тонкую полоску при простое
    property int dormantTimeoutMs: 4500        // Через сколько мс бездействия уходить в полоску
    property int hoverExpandDelayMs: 420       // Задержка удержания курсора для полного раскрытия (0 = сразу)
    property int batteryLowAlertPercent: 20    // Резервный порог предупреждения о низком заряде батареи

    // =========================================================================
    // IPC-ИНТЕРФЕЙС ДЛЯ HYPRLAND / ВНЕШНИХ СКРИПТОВ
    // =========================================================================
    IpcHandler {
        target: "island"

        function toggle() {
            if (islandWindow.expanded) {
                islandWindow.collapse();
            } else {
                islandWindow.wake();
                islandWindow.expanded = true;
            }
        }

        function open(filterId: string) {
            let idx = islandWindow.filterItems.findIndex(f => f.filterId === filterId);
            if (idx === -1) return;
            if (islandWindow.expanded && islandWindow.currentModeIndex === idx) {
                islandWindow.collapse();
            } else {
                islandWindow.wake();
                islandWindow.selectMode(idx);
                islandWindow.expanded = true;
            }
        }

        function wake() { islandWindow.wake(); }
        function setAutoHide(enabled: bool) {
            islandWindow.autoHideStrip = enabled;
            if (!enabled) islandWindow.dormant = false;
        }
        function next() { islandWindow.wake(); islandWindow.nextMode(); }
        function prev() { islandWindow.wake(); islandWindow.prevMode(); }

        function action() {
            if (islandWindow.activeFilter && islandWindow.activeFilter.onMiddleAction) {
                islandWindow.activeFilter.onMiddleAction(0);
            }
        }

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

    implicitHeight: 340
    color: "transparent"

    readonly property int gridGap: 6
    readonly property int animDuration: 300
    readonly property int animFastDuration: 150
    readonly property int animEasing: Easing.OutQuint

    // Стабилизированная интерактивная маска без пересоздания Region при анимации капель
    mask: Region {
        item: islandCard
        regions: [
            Region { item: leftPill },
            Region { item: rightPill }
        ]
    }

    property int currentModeIndex: 0
    property bool dormant: false
    property bool expanded: false
    property bool liveToastActive: false
    property bool toastReplyOpen: false
    property real toastProgress: 1.0
    property date now: new Date()

    // Единый флаг активного текстового поля во всех фильтрах
    readonly property bool hasActiveInput: Boolean(
        notifsFilter.hasActiveInput ||
        pomoFilter.hasActiveInput ||
        feedsFilter.hasActiveInput ||
        (weatherFilter.hasActiveInput === true)
    )

    // Связанное состояние наведения (основная капсула или любая из боковых капель)
    readonly property bool anyPillHovered: leftPill.hovered || rightPill.hovered
    readonly property bool anySurfaceHovered: islandHover.hovered || anyPillHovered

    // Вычисляемые состояния отображения
    readonly property bool isExpanded: islandWindow.expanded || islandWindow.liveToastActive
    readonly property bool isDormant: !isExpanded
                                      && islandWindow.autoHideStrip
                                      && islandWindow.dormant
                                      && !islandWindow.hasActiveInput
                                      && !islandWindow.transientBurstActive
                                      && !islandWindow.anyPillHovered
    readonly property bool isCompact: !isExpanded && !isDormant

    // Есть ли фоновая активность (для микро-индикатора на тонкой полоске)
    readonly property bool hasBackgroundActivity: leftPillState.active || rightPillState.active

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

    readonly property Item activeExpandedItem: (expandedRepeater.count > currentModeIndex && expandedRepeater.itemAt(currentModeIndex))
                                               ? expandedRepeater.itemAt(currentModeIndex).item
                                               : null

    // Высота шапки табов и отступов: 10 top + 26 tabTrack + 8 spacing + 10 bottom = 54px
    readonly property real expandedChromeOverhead: 54

    readonly property real activeExpandedHeight: {
        if (islandWindow.liveToastActive) return islandWindow.toastReplyOpen ? 142 : 108;

        if (activeExpandedItem && activeExpandedItem.implicitHeight > 20) {
            return Math.ceil(activeExpandedItem.implicitHeight + expandedChromeOverhead);
        }
        if (activeFilter && activeFilter.expandedHeight !== undefined) {
            return Math.ceil(activeFilter.expandedHeight + expandedChromeOverhead);
        }
        return 220;
    }

    // Цвет индикатора фоновой активности на вкладках раскрытого острова (связь с боковыми каплями)
    function tabStatusColor(idx) {
        if (idx === 1 && SystemState.activeTrackPlaying) return Theme.accentPrimary;
        if (idx === 5 && (pomoFilter.timerRunning || pomoFilter.swRunning || pomoFilter.breathRunning)) return Theme.accentPrimary;
        if (idx === 6) {
            if (SystemState.isRecording || SystemState.screenShareActive || SystemState.camActive) return "#F43F5E";
            if (notifsFilter.unreadCount > 0) return Theme.accentPrimary;
        }
        if (idx === 7) {
            if (devxFilter.qsErrorCount > 0 || devxFilter.ciStatus === "failure") return "#F43F5E";
            if (devxFilter.dirtyFilesCount > 0) return "#F59E0B";
        }
        if (idx === 8 && SystemState.torrentActiveCount > 0 && !feedsFilter.torrentPaused) return "#22C55E";
        return "transparent";
    }

    // Проверка: содержит ли compactView фильтра собственную иконку в начале (защита от дублей)
    function compactItemHasLeadingIcon(item) {
        if (!item) return false;
        if (item.hasOwnIcon === true) return true;
        let first = (item.children && item.children.length > 0) ? item.children[0] : null;
        if (first && first.text !== undefined) {
            let t = String(first.text).trim();
            if (t.length >= 1 && t.length <= 2 && t.charCodeAt(0) > 0x2000) return true;
        }
        return false;
    }

    // Стабилизированная ширина остаточной компактной капсулы
    property real _stableCompactWidth: 168
    readonly property real _rawCompactWidth: Math.max(148, Math.ceil((compactRow.implicitWidth + 28) / 4) * 4)
    on_RawCompactWidthChanged: {
        if (Math.abs(_rawCompactWidth - _stableCompactWidth) >= 4) {
            _stableCompactWidth = _rawCompactWidth;
        }
    }
    Component.onCompleted: {
        _stableCompactWidth = _rawCompactWidth;
        if (autoHideStrip) dormantTimer.restart();
    }

    // =========================================================================
    // ЛОГИКА БОКОВЫХ КАПЕЛЬ (СКРЫВАЮТСЯ В РЕЖИМЕ ТОНКОЙ ПОЛОСКИ И РАСКРЫТОЙ КАРТОЧКИ)
    // =========================================================================
    readonly property var leftPillState: {
        if (islandWindow.isExpanded || islandWindow.isDormant) {
            return { active: false, icon: "", text: "", hoverText: "", color: Theme.accentPrimary, pulsing: false, badgeDot: false, badgeColor: "#F43F5E", progress: -1.0, targetIdx: -1 };
        }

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
        if (islandWindow.isExpanded || islandWindow.isDormant) {
            return { active: false, icon: "", text: "", hoverText: "", color: Theme.accentPrimary, pulsing: false, badgeDot: false, badgeColor: "#F43F5E", progress: -1.0, targetIdx: -1 };
        }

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

    function wake() {
        islandWindow.dormant = false;
        if (islandWindow.autoHideStrip && !islandWindow.isExpanded) {
            dormantTimer.restart();
        }
    }

    function _applyBurstItem(item) {
        wake();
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
            wake();
            selectMode(idx);
            expanded = true;
        }
    }

    function nextMode() {
        wake();
        currentModeIndex = (currentModeIndex + 1) % filterItems.length;
    }

    function prevMode() {
        wake();
        currentModeIndex = (currentModeIndex - 1 + filterItems.length) % filterItems.length;
    }

    function selectMode(idx) {
        if (idx >= 0 && idx < filterItems.length && idx !== currentModeIndex) {
            wake();
            currentModeIndex = idx;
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
        hoverExpandTimer.stop();
        if (expanded) {
            expanded = false;
            if (autoHideStrip) dormantTimer.restart();
        } else if (autoHideStrip) {
            dormant = true;
        }
    }

    // =========================================================================
    // ЭКЗЕМПЛЯРЫ ВСЕХ 9 ФИЛЬТРОВ
    // =========================================================================
    ClockFilter {
        id: clockFilter
        now: islandWindow.now
        expanded: islandWindow.expanded
        isCurrentTab: islandWindow.expanded && !islandWindow.liveToastActive && islandWindow.currentModeIndex === 0
        isCompactTab: islandWindow.isCompact && islandWindow.currentModeIndex === 0
        onRequestCollapse: islandWindow.collapse()
    }
    MediaFilter {
        id: mediaFilter
        expanded: islandWindow.expanded
        isCurrentTab: islandWindow.expanded && !islandWindow.liveToastActive && islandWindow.currentModeIndex === 1
        isCompactTab: islandWindow.isCompact && islandWindow.currentModeIndex === 1
        isDormant: islandWindow.isDormant
        onRequestCollapse: islandWindow.collapse()
    }
    SystemFilter {
        id: systemFilter
        expanded: islandWindow.expanded
        isCurrentTab: islandWindow.expanded && !islandWindow.liveToastActive && islandWindow.currentModeIndex === 2
        isCompactTab: islandWindow.isCompact && islandWindow.currentModeIndex === 2
        onRequestCollapse: islandWindow.collapse()
    }
    WeatherFilter {
        id: weatherFilter
        expanded: islandWindow.expanded
        isCurrentTab: islandWindow.expanded && !islandWindow.liveToastActive && islandWindow.currentModeIndex === 3
        isCompactTab: islandWindow.isCompact && islandWindow.currentModeIndex === 3
        onRequestCollapse: islandWindow.collapse()
    }
    NetworkFilter {
        id: networkFilter
        expanded: islandWindow.expanded
        isCurrentTab: islandWindow.expanded && !islandWindow.liveToastActive && islandWindow.currentModeIndex === 4
        isCompactTab: islandWindow.isCompact && islandWindow.currentModeIndex === 4
        onRequestCollapse: islandWindow.collapse()
    }
    PomoFilter {
        id: pomoFilter
        expanded: islandWindow.expanded
        isCurrentTab: islandWindow.expanded && !islandWindow.liveToastActive && islandWindow.currentModeIndex === 5
        isCompactTab: islandWindow.isCompact && islandWindow.currentModeIndex === 5
        onRequestCollapse: islandWindow.collapse()
    }
    NotifsFilter {
        id: notifsFilter
        expanded: islandWindow.expanded
        isCurrentTab: islandWindow.expanded && !islandWindow.liveToastActive && islandWindow.currentModeIndex === 6
        isCompactTab: islandWindow.isCompact && islandWindow.currentModeIndex === 6
        onRequestCollapse: islandWindow.collapse()
    }
    DevxFilter {
        id: devxFilter
        expanded: islandWindow.expanded
        isCurrentTab: islandWindow.expanded && !islandWindow.liveToastActive && islandWindow.currentModeIndex === 7
        isCompactTab: islandWindow.isCompact && islandWindow.currentModeIndex === 7
        onRequestCollapse: islandWindow.collapse()
    }
    FeedsFilter { id: feedsFilter; expanded: islandWindow.expanded; onRequestCollapse: islandWindow.collapse() }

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

    // Таймер ухода в тонкую полоску при бездействии (учитывает наведение и на капли)
    Timer {
        id: dormantTimer
        interval: islandWindow.dormantTimeoutMs
        running: islandWindow.autoHideStrip
                 && !islandWindow.isExpanded
                 && !islandWindow.dormant
                 && !islandWindow.anySurfaceHovered
                 && !islandWindow.hasActiveInput
                 && !islandWindow.transientBurstActive
        onTriggered: islandWindow.dormant = true
    }

    // Задержка удержания курсора для раскрытия полной карточки
    Timer {
        id: hoverExpandTimer
        interval: islandWindow.hoverExpandDelayMs
        onTriggered: {
            if (islandHover.hovered && !islandWindow.liveToastActive) {
                islandWindow.expanded = true;
            }
        }
    }

    Timer {
        id: hoverCloseTimer
        interval: 320
        onTriggered: {
            let drawerOpen = islandWindow.activeFilter && islandWindow.activeFilter.hasActiveDrawer === true;
            if (islandWindow.liveToastActive || islandWindow.hasActiveInput || cardPointer.active || drawerOpen) return;
            if (!islandWindow.anySurfaceHovered) {
                islandWindow.expanded = false;
                if (islandWindow.autoHideStrip) dormantTimer.restart();
            }
        }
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
                if (islandWindow.autoHideStrip && !islandWindow.anySurfaceHovered && !islandWindow.isExpanded) {
                    dormantTimer.restart();
                }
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
            let lowThreshold = (typeof Config !== "undefined" && Config.batteryLowAlertPercent !== undefined)
                               ? Config.batteryLowAlertPercent
                               : islandWindow.batteryLowAlertPercent;

            if (isDischarging && SystemState.batteryPercent > 0 && SystemState.batteryPercent <= lowThreshold && !islandWindow._lowBatWarned) {
                islandWindow._lowBatWarned = true;
                islandWindow.triggerTransientBurst("󰁻", SystemState.batteryPercent + "%", "#F43F5E", 4000, "");
            } else if (SystemState.batteryPercent > lowThreshold + 5) {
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
                if (!islandWindow.anySurfaceHovered) {
                    islandWindow.expanded = false;
                    if (islandWindow.autoHideStrip) dormantTimer.restart();
                }
            }
        }
    }

    Connections {
        target: NotifService
        function onLastNotifSeqChanged() {
            islandWindow.wake();
            islandWindow.selectMode(6); // Индекс notifsFilter в filterItems
            islandWindow.liveToastActive = false;
            islandWindow.toastReplyOpen = false;
            islandWindow.expanded = true;
            autoCollapseNotifTimer.restart();
        }
    }

    // Автосворачивание через 5 секунд, если пользователь не навёл курсор и не пишет ответ
    Timer {
        id: autoCollapseNotifTimer
        interval: 5000
        onTriggered: {
            if (!islandWindow.anySurfaceHovered && !islandWindow.hasActiveInput) {
                islandWindow.expanded = false;
                if (islandWindow.autoHideStrip) dormantTimer.restart();
            }
        }
    }

    // =========================================================================
    // ЛЕВАЯ И ПРАВАЯ БОКОВЫЕ КАПЛИ (СВЯЗАНЫ С ОСНОВНОЙ КАПСУЛОЙ)
    // =========================================================================
    DetachedPill {
        id: leftPill
        anchorCard: islandCard
        baseBorderColor: islandCard.border.color
        side: "left"
        swallowing: islandWindow.isExpanded || islandWindow.isDormant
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

        onHoveredChanged: if (hovered) islandWindow.wake()

        onClicked: {
            islandWindow.wake();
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
            islandWindow.wake();
            if (islandWindow.leftPillState.targetIdx === 6) {
                notifsFilter.clearAllNotifs();
            }
        }

        onWheelDelta: (deltaY) => {
            islandWindow.wake();
            if (islandWindow.leftPillState.targetIdx === 6) {
                islandWindow.selectMode(6);
                islandWindow.expanded = true;
            }
        }
    }

    DetachedPill {
        id: rightPill
        anchorCard: islandCard
        baseBorderColor: islandCard.border.color
        side: "right"
        swallowing: islandWindow.isExpanded || islandWindow.isDormant
        z: 2

        active: islandWindow.rightPillState.active
        icon: islandWindow.rightPillState.icon
        text: islandWindow.rightPillState.text
        hoverText: islandWindow.rightPillState.hoverText
        accentColor: islandWindow.rightPillState.color
        pulsing: islandWindow.rightPillState.pulsing
        badgeDot: islandWindow.rightPillState.badgeDot
        progress: islandWindow.rightPillState.progress

        onHoveredChanged: if (hovered) islandWindow.wake()

        onClicked: {
            islandWindow.wake();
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
            islandWindow.wake();
            let idx = islandWindow.rightPillState.targetIdx;
            if (idx === 1) SystemState.nextTrack();
            else if (idx === 5 && pomoFilter.timerRunning) pomoFilter.timerRunning = false;
            else if (idx === 8) feedsFilter.toggleTorrents();
        }

        onRightClicked: {
            islandWindow.wake();
            if (islandWindow.transientBurstActive) {
                islandWindow.transientBurstActive = false;
            } else if (islandWindow.rightPillState.targetIdx === 1) {
                SystemState.playPause();
            }
        }

        onWheelDelta: (deltaY) => {
            islandWindow.wake();
            let idx = islandWindow.rightPillState.targetIdx;
            if (idx === 1) {
                Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", deltaY > 0 ? "5%+" : "5%-"]);
            } else if (idx === 5 && pomoFilter.timerRunning) {
                pomoFilter.timerLeft = Math.max(60, pomoFilter.timerLeft + (deltaY > 0 ? 60 : -60));
            }
        }
    }

    // =========================================================================
    // ОСНОВНАЯ КАПСУЛА ОСТРОВА (3 ФОРМ-ФАКТОРА)
    // =========================================================================
    Rectangle {
        id: islandCard
        property real cornerRadius: islandWindow.isExpanded ? 18 : (islandWindow.isDormant ? 5 : 14)
        property real visibleHeight: islandWindow.isExpanded
                                     ? islandWindow.activeExpandedHeight
                                     : (islandWindow.isDormant ? 7 : 28)

        anchors.top: parent.top
        anchors.topMargin: -cornerRadius
        anchors.horizontalCenter: parent.horizontalCenter

        width: islandWindow.isExpanded
               ? 456
               : (islandWindow.isDormant ? (islandWindow.hasBackgroundActivity ? 132 : 112) : islandWindow._stableCompactWidth)
        height: visibleHeight + cornerRadius
        radius: cornerRadius
        z: 5

        // Плавная подсветка границы при наведении на остров или на связанную боковую каплю
        readonly property color pillLinkAccent: leftPill.hovered
                                                ? leftPill.accentColor
                                                : (rightPill.hovered ? rightPill.accentColor : Theme.accentPrimary)
        readonly property real surfaceHoverMix: (islandHover.hovered && !islandWindow.isExpanded)
                                                ? 0.45
                                                : (islandWindow.anyPillHovered ? 0.35 : 0.0)

        color: Theme.bgBase
        border.width: 1
        border.color: islandWindow.isExpanded
                      ? Theme.borderActive
                      : Qt.tint(
                            islandWindow.isDormant ? Qt.rgba(1, 1, 1, 0.14) : Theme.borderDefault,
                            Qt.alpha(pillLinkAccent, surfaceHoverMix)
                        )
        clip: true
        antialiasing: true

        transformOrigin: Item.Top
        scale: (!islandWindow.isExpanded && cardMouse.pressed) ? 0.96 : 1.0

        Keys.onEscapePressed: islandWindow.collapse()

        Behavior on width { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }
        Behavior on height { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }
        Behavior on cornerRadius { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }
        Behavior on border.color { ColorAnimation { duration: islandWindow.animFastDuration; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: islandWindow.animFastDuration; easing.type: islandWindow.animEasing } }

        // Тонкий градиентный блик со стороны наведённой капли для визуальной связки
        Rectangle {
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: leftPill.hovered ? parent.left : undefined
            anchors.right: rightPill.hovered ? parent.right : undefined
            width: 34
            visible: opacity > 0.01
            opacity: (islandWindow.isCompact && islandWindow.anyPillHovered) ? 0.14 : 0.0
            Behavior on opacity { NumberAnimation { duration: islandWindow.animFastDuration; easing.type: Easing.OutCubic } }

            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: leftPill.hovered ? leftPill.accentColor : "transparent" }
                GradientStop { position: 1.0; color: rightPill.hovered ? rightPill.accentColor : "transparent" }
            }
        }

        PointHandler {
            id: cardPointer
            acceptedButtons: Qt.AllButtons
            onActiveChanged: {
                if (!active && islandWindow.expanded && !islandWindow.anySurfaceHovered) {
                    hoverCloseTimer.restart();
                }
            }
        }

        HoverHandler {
            id: islandHover
            onHoveredChanged: {
                if (hovered) {
                    hoverCloseTimer.stop();
                    dormantTimer.stop();
                    islandWindow.dormant = false;
                    if (!islandWindow.isExpanded) {
                        if (islandWindow.hoverExpandDelayMs <= 0) {
                            islandWindow.expanded = true;
                        } else {
                            hoverExpandTimer.restart();
                        }
                    }
                } else {
                    hoverExpandTimer.stop();
                    if (islandWindow.expanded && !cardPointer.active) {
                        hoverCloseTimer.restart();
                    } else if (islandWindow.autoHideStrip && !islandWindow.anyPillHovered && !cardPointer.active) {
                        dormantTimer.restart();
                    }
                }
            }
        }

        WheelHandler {
            target: islandCard
            enabled: !islandWindow.isExpanded
            onWheel: (event) => {
                if (event.angleDelta.y > 0) islandWindow.prevMode();
                else islandWindow.nextMode();
            }
        }

        MouseArea {
            id: cardMouse
            anchors.fill: parent
            enabled: !islandWindow.isExpanded
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: islandWindow.isExpanded ? Qt.ArrowCursor : Qt.PointingHandCursor
            z: 1
            onClicked: (mouse) => {
                if (mouse.button === Qt.LeftButton) {
                    if (islandWindow.isDormant) {
                        islandWindow.wake();
                    } else if (!islandWindow.expanded) {
                        hoverExpandTimer.stop();
                        islandWindow.expanded = true;
                    }
                } else if (mouse.button === Qt.RightButton) {
                    if (!islandWindow.expanded) {
                        islandWindow.nextMode();
                    }
                } else if (mouse.button === Qt.MiddleButton) {
                    if (islandWindow.activeFilter && islandWindow.activeFilter.onMiddleAction) {
                        islandWindow.activeFilter.onMiddleAction(mouse.modifiers);
                    }
                }
            }
        }

        // =====================================================================
        // ВИД 0: ТОНКАЯ ПОЛОСОЧКА (DORMANT NOTCH)
        // =====================================================================
        Item {
            id: dormantStripView
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: islandCard.cornerRadius
            height: 7
            z: 6

            enabled: islandWindow.isDormant
            visible: opacity > 0.02
            opacity: islandWindow.isDormant ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            Row {
                anchors.centerIn: parent
                spacing: islandWindow.gridGap

                // Микро-индикатор фоновой активности (таймер / музыка / уведомления)
                Rectangle {
                    id: dormantDot
                    visible: islandWindow.hasBackgroundActivity
                    anchors.verticalCenter: parent.verticalCenter
                    width: 4
                    height: 4
                    radius: 2
                    color: Theme.accentPrimary

                    SequentialAnimation on opacity {
                        running: islandWindow.isDormant && islandWindow.hasBackgroundActivity
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 900; easing.type: Easing.InOutSine }
                    }
                }

                // Сдержанная горизонтальная насечка в стиле Nothing OS
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 2
                    radius: 1
                    color: islandHover.hovered ? Theme.accentPrimary : Theme.textSecondary
                    opacity: islandHover.hovered ? 0.85 : 0.45
                    Behavior on color { ColorAnimation { duration: islandWindow.animFastDuration } }
                    Behavior on opacity { NumberAnimation { duration: islandWindow.animFastDuration } }
                }
            }
        }

        // =====================================================================
        // ВИД 1: ОСТАТОЧНАЯ КОМПАКТНАЯ КАПСУЛА
        // =====================================================================
        Row {
            id: compactRow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: islandCard.cornerRadius
            height: 28
            spacing: 7
            z: 5

            enabled: islandWindow.isCompact
            visible: opacity > 0.01
            opacity: islandWindow.isCompact ? 1.0 : 0.0
            scale: islandWindow.isExpanded ? 0.92 : (islandWindow.isDormant ? 0.85 : 1.0)
            transformOrigin: Item.Top

            Behavior on opacity {
                NumberAnimation { duration: islandWindow.isCompact ? 190 : 90; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing }
            }

            // Показываем иконку фильтра ТОЛЬКО если compactView не рисует свою собственную
            Text {
                id: compactHeaderIcon
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== "" && !islandWindow.compactItemHasLeadingIcon(compactSlot.activeCompactItem)
                width: visible ? 14 : 0
                horizontalAlignment: Text.AlignHCenter
                text: islandWindow.activeFilter ? islandWindow.activeFilter.icon : ""
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: Theme.accentPrimary
                Behavior on color { ColorAnimation { duration: islandWindow.animFastDuration } }
            }

            Item {
                id: compactSlot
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
                        enabled: islandWindow.isCompact && index === islandWindow.currentModeIndex
                        z: index === islandWindow.currentModeIndex ? 2 : 1
                        visible: opacity > 0.01
                        opacity: index === islandWindow.currentModeIndex ? 1.0 : 0.0
                        x: index === islandWindow.currentModeIndex ? 0 : (index < islandWindow.currentModeIndex ? -5 : 5)
                        sourceComponent: modelData.compactView

                        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                    }
                }
            }
        }

        // =====================================================================
        // ВИД 2: РАСКРЫТАЯ КАРТОЧКА (ЕДИНЫЙ СЕГМЕНТ-БАР С ИНДИКАТОРАМИ КАПЕЛЬ)
        // =========================================================================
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
            enabled: showExpanded
            visible: opacity > 0.01 && !islandWindow.liveToastActive
            opacity: showExpanded ? 1.0 : 0.0
            scale: showExpanded ? 1.0 : 0.94
            anchors.topMargin: islandCard.cornerRadius + (showExpanded ? 10 : 0)
            transformOrigin: Item.Top

            Behavior on opacity { NumberAnimation { duration: expandedCol.showExpanded ? 210 : 90; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }
            Behavior on anchors.topMargin { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }

            // Единый сегментированный переключатель со скользящим бегунком
            Rectangle {
                id: tabTrack
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                radius: 8
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.borderDefault

                readonly property int tabCount: islandWindow.filterItems.length
                readonly property real innerWidth: width - 4
                readonly property real tabWidth: tabCount > 0 ? (innerWidth / tabCount) : 0

                WheelHandler {
                    onWheel: (event) => {
                        if (event.angleDelta.y > 0) islandWindow.prevMode();
                        else islandWindow.nextMode();
                    }
                }

                // Скользящий индикатор активной вкладки
                Rectangle {
                    x: 2 + islandWindow.currentModeIndex * tabTrack.tabWidth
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
                        model: islandWindow.filterItems
                        delegate: Item {
                            width: tabTrack.tabWidth
                            height: parent.height

                            readonly property bool isCurrent: index === islandWindow.currentModeIndex
                            readonly property color statusDotColor: islandWindow.tabStatusColor(index)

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
                                Behavior on scale { NumberAnimation { duration: islandWindow.animFastDuration; easing.type: islandWindow.animEasing } }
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
                                onClicked: islandWindow.selectMode(index)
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
                    model: islandWindow.filterItems
                    delegate: Loader {
                        property bool _cached: false
                        readonly property bool isCurrent: index === islandWindow.currentModeIndex
                        anchors.fill: parent
                        active: _cached || (islandWindow.expanded && isCurrent)
                        onActiveChanged: if (active) _cached = true
                        enabled: islandWindow.expanded && !islandWindow.liveToastActive && isCurrent
                        z: isCurrent ? 2 : 1
                        visible: opacity > 0.01
                        opacity: isCurrent ? 1.0 : 0.0
                        x: isCurrent ? 0 : (index < islandWindow.currentModeIndex ? -12 : 12)
                        sourceComponent: modelData.expandedView

                        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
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
            anchors.topMargin: islandCard.cornerRadius + (islandWindow.liveToastActive ? 6 : 0)
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.bottomMargin: 8
            z: 90
            opacity: islandWindow.liveToastActive ? 1.0 : 0.0
            scale: islandWindow.liveToastActive ? 1.0 : 0.95
            transformOrigin: Item.Top
            enabled: islandWindow.liveToastActive
            visible: opacity > 0.02

            Behavior on opacity { NumberAnimation { duration: islandWindow.liveToastActive ? 180 : 80; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }
            Behavior on anchors.topMargin { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }

            ColumnLayout {
                anchors.fill: parent
                spacing: islandWindow.gridGap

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
                            spacing: islandWindow.gridGap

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
                            color: closeToastHover.hovered ? Qt.alpha("#F43F5E", 0.16) : Theme.bgElevated
                            border.width: 1
                            border.color: closeToastHover.hovered ? "#F43F5E" : Theme.borderDefault
                            scale: closeToastMa.pressed ? 0.90 : 1.0
                            Behavior on color { ColorAnimation { duration: islandWindow.animFastDuration } }
                            Behavior on border.color { ColorAnimation { duration: islandWindow.animFastDuration } }
                            Behavior on scale { NumberAnimation { duration: islandWindow.animFastDuration; easing.type: islandWindow.animEasing } }

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: closeToastHover.hovered ? "#F43F5E" : Theme.textSecondary
                                Behavior on color { ColorAnimation { duration: islandWindow.animFastDuration } }
                            }
                            HoverHandler { id: closeToastHover }
                            MouseArea {
                                id: closeToastMa
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    islandWindow.toastReplyOpen = false;
                                    islandWindow.liveToastActive = false;
                                    islandWindow.expanded = false;
                                    if (islandWindow.autoHideStrip) dormantTimer.restart();
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            radius: 6
                            color: inboxToastHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgElevated
                            border.width: 1
                            border.color: inboxToastHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                            scale: inboxToastMa.pressed ? 0.90 : 1.0
                            Behavior on color { ColorAnimation { duration: islandWindow.animFastDuration } }
                            Behavior on border.color { ColorAnimation { duration: islandWindow.animFastDuration } }
                            Behavior on scale { NumberAnimation { duration: islandWindow.animFastDuration; easing.type: islandWindow.animEasing } }

                            Text {
                                anchors.centerIn: parent
                                text: "󰂚"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.accentPrimary
                            }
                            HoverHandler { id: inboxToastHover }
                            MouseArea {
                                id: inboxToastMa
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
                            color: islandWindow.toastReplyOpen
                                   ? Theme.accentPrimary
                                   : (replyToastHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgElevated)
                            border.width: 1
                            border.color: Theme.accentPrimary
                            scale: replyToastMa.pressed ? 0.90 : 1.0
                            Behavior on color { ColorAnimation { duration: islandWindow.animFastDuration } }
                            Behavior on scale { NumberAnimation { duration: islandWindow.animFastDuration; easing.type: islandWindow.animEasing } }

                            Text {
                                anchors.centerIn: parent
                                text: "󰑚"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: islandWindow.toastReplyOpen ? Theme.bgBase : Theme.accentPrimary
                            }
                            HoverHandler { id: replyToastHover }
                            MouseArea {
                                id: replyToastMa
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
                        spacing: islandWindow.gridGap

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
                            scale: sendReplyMa.pressed ? 0.88 : 1.0
                            Behavior on scale { NumberAnimation { duration: islandWindow.animFastDuration; easing.type: islandWindow.animEasing } }

                            MouseArea {
                                id: sendReplyMa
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
