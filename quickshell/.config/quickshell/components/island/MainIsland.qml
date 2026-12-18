import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "Devx"
import "Media"
import "Network"
import "Pomo"
import "System"
import "Weather"

PanelWindow {
    id: islandWindow
    property alias dormantTimer: dormantTimer
    property alias islandCard: islandCard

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
    readonly property int animDuration: Theme.uiDur(280)
    readonly property int animFastDuration: Theme.uiDur(145)
    readonly property int animEasing: Theme.uiEaseStd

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
    readonly property bool isCriticalState: SystemState.isRecording
                                            || SystemState.screenShareActive
                                            || SystemState.camActive
                                            || devxFilter.qsErrorCount > 0
                                            || devxFilter.ciStatus === "failure"
                                            || (islandWindow.liveToastActive && NotifService.latestUrgency === 2)
    readonly property bool hasAnyBgActivity: hasBackgroundActivity
                                             || isCriticalState
                                             || SystemState.activeTrackPlaying
                                             || pomoFilter.timerRunning
                                             || pomoFilter.swRunning
                                             || pomoFilter.breathRunning
                                             || notifsFilter.unreadCount > 0
                                             || (SystemState.torrentActiveCount > 0 && !feedsFilter.torrentPaused)

    // Временные системные события с очередью
    property bool transientBurstActive: false
    property string transientIcon: ""
    property string transientText: ""
    property string transientActionCmd: ""
    property color transientColor: Theme.uiAccent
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

    readonly property Item activeExpandedItem: (islandExpandedViewInst.expandedRepeater.count > currentModeIndex && islandExpandedViewInst.expandedRepeater.itemAt(currentModeIndex))
                                               ? islandExpandedViewInst.expandedRepeater.itemAt(currentModeIndex).item
                                               : null

    // Высота шапки табов и отступов: 10 top + 30 tabTrack + 8 spacing + 10 bottom = 58px
    readonly property real expandedChromeOverhead: 58

    readonly property real activeExpandedHeight: {
        if (islandWindow.liveToastActive) return islandWindow.toastReplyOpen ? 150 : 116;

        if (activeExpandedItem && activeExpandedItem.implicitHeight > 20) {
            return Math.ceil(activeExpandedItem.implicitHeight + expandedChromeOverhead);
        }
        if (activeFilter && activeFilter.expandedHeight !== undefined) {
            return Math.ceil(activeFilter.expandedHeight + expandedChromeOverhead);
        }
        return 224;
    }

    // Цвет индикатора фоновой активности на вкладках раскрытого острова (связь с боковыми каплями)
    function tabStatusColor(idx) {
        if (idx === 1 && SystemState.activeTrackPlaying) return Theme.uiAccent;
        if (idx === 5 && (pomoFilter.timerRunning || pomoFilter.swRunning || pomoFilter.breathRunning)) return Theme.uiAccent;
        if (idx === 6) {
            if (SystemState.isRecording || SystemState.screenShareActive || SystemState.camActive) return Theme.uiDangerSolid;
            if (notifsFilter.unreadCount > 0) return Theme.uiAccent;
        }
        if (idx === 7) {
            if (devxFilter.qsErrorCount > 0 || devxFilter.ciStatus === "failure") return Theme.uiDangerSolid;
            if (devxFilter.dirtyFilesCount > 0) return Theme.uiWarningSolid;
        }
        if (idx === 8 && SystemState.torrentActiveCount > 0 && !feedsFilter.torrentPaused) return Theme.uiSuccessSolid;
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
    property real _stableCompactWidth: 176
    readonly property real _rawCompactWidth: Math.max(156, Math.ceil((compactRow.implicitWidth + 30) / 4) * 4)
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
            return { active: false, icon: "", text: "", hoverText: "", color: Theme.uiAccent, pulsing: false, badgeDot: false, badgeColor: Theme.uiDangerSolid, progress: -1.0, targetIdx: -1 };
        }

        if ((SystemState.isRecording || SystemState.screenShareActive || SystemState.camActive) && currentModeIndex !== 6) {
            return {
                active: true,
                icon: SystemState.camActive ? "󰄀" : "󰑋",
                text: "REC",
                hoverText: "SCREEN LIVE",
                color: Theme.uiDangerSolid,
                pulsing: true,
                badgeDot: true,
                badgeColor: Theme.uiDangerSolid,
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
                color: Theme.uiDangerSolid,
                pulsing: true,
                badgeDot: true,
                badgeColor: Theme.uiDangerSolid,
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
                color: Theme.uiAccent,
                pulsing: false,
                badgeDot: true,
                badgeColor: Theme.uiAccent,
                progress: -1.0,
                targetIdx: 6
            };
        }

        return { active: false, icon: "", text: "", hoverText: "", color: Theme.uiAccent, pulsing: false, badgeDot: false, badgeColor: Theme.uiDangerSolid, progress: -1.0, targetIdx: -1 };
    }

    readonly property var rightPillState: {
        if (islandWindow.isExpanded || islandWindow.isDormant) {
            return { active: false, icon: "", text: "", hoverText: "", color: Theme.uiAccent, pulsing: false, badgeDot: false, badgeColor: Theme.uiDangerSolid, progress: -1.0, targetIdx: -1 };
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
                color: Theme.uiAccent,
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
                color: Theme.uiAccent,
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
                color: Theme.uiSuccessSolid,
                pulsing: false,
                badgeDot: false,
                progress: Number(SystemState.torrentProgress) > 0 ? Number(SystemState.torrentProgress) : -1.0,
                targetIdx: 8
            };
        }

        return { active: false, icon: "", text: "", hoverText: "", color: Theme.uiAccent, pulsing: false, badgeDot: false, progress: -1.0, targetIdx: -1 };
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
    ClockFilter_UI {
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
    NotifsFilter_UI {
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
    FeedsFilter_UI { id: feedsFilter; expanded: islandWindow.expanded; onRequestCollapse: islandWindow.collapse() }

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
    DetachedPill_UX {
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

    DetachedPill_UX {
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
    // ОСНОВНАЯ КАПСУЛА ОСТРОВА (3 ФОРМ-ФАКТОРА, СИНХРОНИЗАЦИЯ С SETTINGS)
    // =========================================================================
    Rectangle {
        id: islandCard
        property real cornerRadius: islandWindow.isExpanded
                                    ? Theme.uiRadOuter
                                    : (islandWindow.isDormant
                                       ? Math.max(4, Math.min(7, Math.round(6 * Math.max(0.7, Theme.uiRMul))))
                                       : Math.min(16, Math.max(10, Math.round(15 * Math.max(0.65, Theme.uiRMul)))))
        property real visibleHeight: islandWindow.isExpanded
                                     ? islandWindow.activeExpandedHeight
                                     : (islandWindow.isDormant ? 8 : 30)

        anchors.top: parent.top
        anchors.topMargin: -cornerRadius
        anchors.horizontalCenter: parent.horizontalCenter

        width: islandWindow.isExpanded
               ? 468
               : (islandWindow.isDormant ? (islandWindow.hasAnyBgActivity ? 136 : 114) : islandWindow._stableCompactWidth)
        height: visibleHeight + cornerRadius
        radius: cornerRadius
        z: 5

        // Плавная подсветка границы при наведении на остров или на связанную боковую каплю
        readonly property color pillLinkAccent: leftPill.hovered
                                                ? leftPill.accentColor
                                                : (rightPill.hovered ? rightPill.accentColor : Theme.uiAccent)
        readonly property real surfaceHoverMix: (islandHover.hovered && !islandWindow.isExpanded)
                                                ? 0.52
                                                : (islandWindow.anyPillHovered ? 0.42 : 0.0)

        color: Qt.alpha(Theme.uiBg, Theme.uiAlpha)
        border.width: 1
        border.color: islandWindow.isCriticalState
                      ? Qt.alpha(Theme.uiDangerSolid, 0.85)
                      : (islandWindow.isExpanded
                         ? Theme.uiBorderActive
                         : Qt.tint(
                               islandWindow.isDormant ? Theme.uiBorderSubtle : Theme.uiBorder,
                               Qt.alpha(pillLinkAccent, surfaceHoverMix)
                           ))
        clip: true
        antialiasing: true

        transformOrigin: Item.Top
        scale: (!islandWindow.isExpanded && cardMouse.pressed) ? 0.96 : 1.0

        Keys.onEscapePressed: islandWindow.collapse()

        // Одноразовый деликатный световой свайп при раскрытии (отключается в perfMode)
        property real expandSweep: -1.0
        Connections {
            target: islandWindow
            function onIsExpandedChanged() {
                if (islandWindow.isExpanded && Theme.uiFxEnabled) {
                    expandSweepAnim.restart();
                }
            }
        }
        NumberAnimation {
            id: expandSweepAnim
            target: islandCard
            property: "expandSweep"
            from: 0.0
            to: 1.0
            duration: Theme.uiDur(360)
            easing.type: Easing.OutExpo
            onStopped: islandCard.expandSweep = -1.0
        }

        Behavior on width { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }
        Behavior on height { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }
        Behavior on cornerRadius { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }
        Behavior on color { ColorAnimation { duration: Theme.uiDur(220) } }
        Behavior on border.color { ColorAnimation { duration: islandWindow.animFastDuration; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: islandWindow.animFastDuration; easing.type: islandWindow.animEasing } }

        // Слой 1: Деликатный верхний Ambient Bloom от системного акцента (добавляет объём и премиальность)
        Rectangle {
            visible: !Theme.uiPerfMode && !islandWindow.isDormant
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: islandCard.cornerRadius
            height: Math.min(parent.height - islandCard.cornerRadius, islandWindow.isExpanded ? 96 : 30)
            z: 1
            opacity: islandWindow.isExpanded ? 1.0 : (islandWindow.anySurfaceHovered ? 0.85 : 0.45)
            Behavior on opacity { NumberAnimation { duration: islandWindow.animFastDuration } }
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.alpha(islandWindow.isCriticalState ? Theme.uiDangerSolid : Theme.uiAccent, Theme.uiIsDark ? 0.085 : 0.055) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Слой 2: Хрустальный внутренний Specular-ободок (эффект выточенного стекла/керамики)
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, islandCard.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Theme.uiSpecTop
            opacity: islandWindow.isDormant ? 0.25 : (Theme.uiIsDark ? (Theme.uiIsGlass ? 0.72 : 0.45) : 0.82)
            z: 82
            enabled: false
        }

        // Слой 3: Одноразовый мягкий световой блик-свайп при раскрытии
        Rectangle {
            visible: Theme.uiFxEnabled && islandCard.expandSweep >= 0.0 && islandWindow.isExpanded
            x: (islandCard.expandSweep * 1.45 - 0.25) * parent.width
            y: islandCard.cornerRadius
            width: Math.max(64, parent.width * 0.24)
            height: parent.height - islandCard.cornerRadius
            z: 83
            enabled: false
            opacity: (1.0 - Math.max(0, islandCard.expandSweep)) * (Theme.uiIsDark ? 0.14 : 0.22)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Theme.uiIsDark ? "#FFFFFF" : Theme.uiAccent }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Слой 4: Тончайшая нижняя световая кромка-акцент (Signature Seam)
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 0.5
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(40, parent.width * (islandWindow.isExpanded ? 0.58 : 0.46))
            height: 1.5
            radius: 0.75
            z: 84
            enabled: false
            opacity: islandWindow.isExpanded ? 0.72 : (islandWindow.anySurfaceHovered ? 0.52 : 0.0)
            Behavior on opacity { NumberAnimation { duration: islandWindow.animFastDuration } }
            Behavior on width { NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: islandWindow.isCriticalState ? Theme.uiDangerSolid : Theme.uiAccent }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Слой 5: Деликатные угловые микро-скобки видоискателя (в DevX System / Editorial Manga)
        Item {
            visible: Theme.uiIsManga && !Theme.uiPerfMode && islandWindow.isExpanded
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 16
            z: 85
            enabled: false
            opacity: 0.34

            Rectangle {
                anchors.left: parent.left; anchors.leftMargin: 7
                anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                width: 6; height: 1.2; radius: 0.6; color: Theme.uiAccent
            }
            Rectangle {
                anchors.left: parent.left; anchors.leftMargin: 7
                anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                width: 1.2; height: 6; radius: 0.6; color: Theme.uiAccent
            }
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 7
                anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                width: 6; height: 1.2; radius: 0.6; color: Theme.uiAccent
            }
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 7
                anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                width: 1.2; height: 6; radius: 0.6; color: Theme.uiAccent
            }
        }

        // Тонкий градиентный блик со стороны наведённой капли для визуальной связки
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: islandCard.cornerRadius
            anchors.bottom: parent.bottom
            anchors.left: leftPill.hovered ? parent.left : undefined
            anchors.right: rightPill.hovered ? parent.right : undefined
            width: 42
            z: 2
            visible: opacity > 0.01
            opacity: (islandWindow.isCompact && islandWindow.anyPillHovered) ? (Theme.uiIsDark ? 0.18 : 0.12) : 0.0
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
        // ВИД 0: ПОЛИРОВАННАЯ ПОЛОСКА ПОКОЯ (PRECISION DORMANT NOTCH)
        // =====================================================================
        Item {
            id: dormantStripView
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: islandCard.cornerRadius
            height: 8
            z: 6

            enabled: islandWindow.isDormant
            visible: opacity > 0.02
            opacity: islandWindow.isDormant ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: Theme.uiDur(160); easing.type: Easing.OutCubic } }

            readonly property color activeLedCol: islandWindow.isCriticalState ? Theme.uiDangerSolid : Theme.uiAccent

            Row {
                anchors.centerIn: parent
                spacing: 7

                // Двухслойный LED-пульсар фоновой активности (ядро + дешёвый ореол)
                Item {
                    id: dormantPulseWrap
                    visible: islandWindow.hasAnyBgActivity
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8

                    property real pulseAlpha: 1.0
                    SequentialAnimation on pulseAlpha {
                        running: islandWindow.isDormant && islandWindow.hasAnyBgActivity && Theme.uiAllowAnims
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.32; duration: 860; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 860; easing.type: Easing.InOutSine }
                        onRunningChanged: if (!running) dormantPulseWrap.pulseAlpha = 1.0
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 8; height: 8; radius: 4
                        color: dormantStripView.activeLedCol
                        opacity: 0.24 * dormantPulseWrap.pulseAlpha
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 4; height: 4; radius: 2
                        color: dormantStripView.activeLedCol
                        opacity: dormantPulseWrap.pulseAlpha
                    }
                }

                // Полированный центральный индикатор-насечка
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: islandHover.hovered ? 38 : 30
                    height: 6
                    Behavior on width { NumberAnimation { duration: islandWindow.animFastDuration; easing.type: islandWindow.animEasing } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 6
                        height: 6
                        radius: 3
                        color: dormantStripView.activeLedCol
                        opacity: islandHover.hovered ? 0.20 : 0.0
                        Behavior on opacity { NumberAnimation { duration: islandWindow.animFastDuration } }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width
                        height: 2.5
                        radius: 1.25
                        color: (islandHover.hovered || islandWindow.isCriticalState)
                               ? dormantStripView.activeLedCol
                               : Theme.uiTextDim
                        opacity: islandHover.hovered ? 0.95 : (islandWindow.hasAnyBgActivity ? 0.65 : 0.38)
                        Behavior on color { ColorAnimation { duration: islandWindow.animFastDuration } }
                        Behavior on opacity { NumberAnimation { duration: islandWindow.animFastDuration } }
                    }
                }
            }
        }

        // =====================================================================
        // ВИД 1: ОСТАТОЧНАЯ КОМПАКТНАЯ КАПСУЛА (30PX ОПТИЧЕСКИЙ ВОЗДУХ)
        // =====================================================================
        Row {
            id: compactRow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: islandCard.cornerRadius
            height: 30
            spacing: 7
            z: 5

            enabled: islandWindow.isCompact
            visible: opacity > 0.01
            opacity: islandWindow.isCompact ? 1.0 : 0.0
            scale: islandWindow.isExpanded ? 0.92 : (islandWindow.isDormant ? 0.85 : 1.0)
            transformOrigin: Item.Top

            Behavior on opacity {
                NumberAnimation { duration: Theme.uiDur(islandWindow.isCompact ? 190 : 90); easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: islandWindow.animDuration; easing.type: islandWindow.animEasing }
            }

            // Показываем иконку фильтра в тональной мини-капсуле ТОЛЬКО если compactView не рисует свою
            Rectangle {
                id: compactHeaderIconBadge
                anchors.verticalCenter: parent.verticalCenter
                readonly property string iconTxt: islandWindow.activeFilter ? islandWindow.activeFilter.icon : ""
                visible: iconTxt !== "" && !islandWindow.compactItemHasLeadingIcon(compactSlot.activeCompactItem)
                width: visible ? 20 : 0
                height: 20
                radius: Theme.uiIconStyle === "circle" ? 10 : (Theme.uiIconStyle === "squircle" ? 7 : (Theme.uiIconStyle === "square" ? 4 : 6))
                color: Qt.alpha(Theme.uiAccent, Theme.uiIsDark ? 0.16 : 0.13)
                border.width: 1
                border.color: Qt.alpha(Theme.uiAccent, Theme.uiIsDark ? 0.25 : 0.22)
                Behavior on color { ColorAnimation { duration: islandWindow.animFastDuration } }

                Text {
                    id: compactHeaderIcon
                    anchors.centerIn: parent
                    text: compactHeaderIconBadge.iconTxt
                    font.family: Theme.uiFontMono
                    font.pixelSize: 11
                    color: Theme.uiAccent
                    Behavior on color { ColorAnimation { duration: islandWindow.animFastDuration } }
                }
            }

            Item {
                id: compactSlot
                anchors.verticalCenter: parent.verticalCenter
                height: 30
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

                        Behavior on opacity { NumberAnimation { duration: Theme.uiDur(140); easing.type: Easing.OutCubic } }
                        Behavior on x { NumberAnimation { duration: Theme.uiDur(200); easing.type: islandWindow.animEasing } }
                    }
                }
            }
        }

        // =====================================================================
        // ВИД 2: РАСКРЫТАЯ КАРТОЧКА (ЕДИНЫЙ СЕГМЕНТ-БАР С ИНДИКАТОРАМИ КАПЕЛЬ)
        // =========================================================================
        IslandExpandedView_UI {
            id: islandExpandedViewInst
            islandRoot: islandWindow
        }

        // =====================================================================
        // ВИД 3: LIVE DYNAMIC ISLAND NOTIFICATION TOAST
        // =====================================================================
        IslandNotificationToast_UI {
            islandRoot: islandWindow
        }
    }
}
