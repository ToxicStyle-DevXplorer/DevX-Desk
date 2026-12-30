// =========================================================================
// [OVERLAY] DEVX ACTIVITYPULSE — ACTIVITY, BATTERY & WELLBEING HUB (SUPER+N)
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import "../../../../components/Shared"

PanelWindow {
    id: root

    // IPC: quickshell ipc call activitypulse toggle | open | openTab | close | togglePrivacy
    property bool overlayVisible: false
    property bool animShown: false
    property bool isMaximized: false
    property int currentTab: 0           // 0=Overview, 1=Battery, 2=Timeline, 3=Wellbeing
    property string period: "today"      // "today" | "7d" | "30d"
    property bool hasBackgroundJob: false
    property Item focusedInput: null
    readonly property bool textInputFocused: focusedInput !== null
    property string _pendingMutStdin: ""

    function setInputFocus(inp: Item, focused: bool): void {
        if (focused) focusedInput = inp;
        else if (focusedInput === inp) focusedInput = null;
    }

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../../../scripts/activity_helper").toString().replace(/^file:\/\//, "")
    )
    readonly property var emptyArr: []

    // Live per-component Theme tokens
    property var sty: Theme.resolveStyle("activitypulse")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "activitypulse") root.sty = Theme.resolveStyle("activitypulse");
        }
    }
    readonly property bool isDark: sty.isDark
    readonly property bool animOn: !Theme.uiPerfMode && !Theme.uiReduceMotion && d(100) > 0
    readonly property color cBg: sty.bg
    readonly property color cCard: sty.card
    readonly property color cElevated: sty.elevated
    readonly property color cText: sty.text
    readonly property color cTextDim: sty.textDim
    readonly property color cAccent: sty.accent
    readonly property color cOnAccent: sty.onAccent
    readonly property color cAccentFg: (!isDark && cAccent.hslLightness > 0.50)
        ? Qt.hsla(Math.max(0, cAccent.hslHue), Math.min(0.85, Math.max(cAccent.hslSaturation, 0.52)), 0.34, 1.0)
        : cAccent
    readonly property color cBorder: sty.border
    readonly property color cDanger: sty.danger
    readonly property color cSuccess: sty.success
    readonly property color cWarning: sty.warning
    readonly property color cInfo: sty.info
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.50 : 0.24)
    readonly property color cPanelBg: Qt.alpha(cBg, sty.solid ? 1.0 : Math.max(0.88, sty.alpha))
    readonly property color cAccentTint: Qt.alpha(cAccent, isDark ? 0.16 : 0.14)
    readonly property color cSuccessTint: Qt.alpha(cSuccess, isDark ? 0.16 : 0.14)
    readonly property color cDangerTint: Qt.alpha(cDanger, isDark ? 0.16 : 0.14)
    readonly property color cWarnTint: Qt.alpha(cWarning, isDark ? 0.16 : 0.14)
    readonly property string fDisplay: sty.fontDisplay
    readonly property string fMono: sty.fontMono

    readonly property int rad6: r(6)
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad12: r(12)
    readonly property int rad14: r(14)
    readonly property int rad22: r(22)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs16: fs(16)

    function r(n: real): int { return sty.rad(n); }
    function d(ms: int): int { return Theme.uiPerfMode ? 0 : sty.dur(ms); }
    function fs(n: real): int { return Math.round(sty.fs(n)); }

    function fmtDur(sec: real): string {
        const s = Math.max(0, Math.round(sec || 0));
        if (s < 60) return s + "s";
        const m = Math.floor(s / 60);
        const h = Math.floor(m / 60);
        const rm = m % 60;
        return h > 0 ? (h + "h " + rm + "m") : (rm + "m");
    }

    function catColor(cat: string): color {
        if (cat === "Dev/Code") return isDark ? "#60A5FA" : "#2563EB";
        if (cat === "Study/Notes") return isDark ? "#34D399" : "#059669";
        if (cat === "Terminal") return isDark ? "#A78BFA" : "#7C3AED";
        if (cat === "Browser") return isDark ? "#FBBF24" : "#D97706";
        if (cat === "Media") return isDark ? "#F87171" : "#DC2626";
        if (cat === "Comms") return isDark ? "#38BDF8" : "#0284C7";
        return cTextDim;
    }

    // Report payload from C++20 SQLite backend
    property bool loading: false
    property bool daemonRunning: false
    property int privacyRemainingSec: 0
    property int totalSec: 0
    property int prevTotalSec: 0
    property real deltaPct: 0
    property int onBatterySec: 0
    property int onAcSec: 0
    property int focusScore: 0
    property int deepWorkSec: 0
    property int bestStreakSec: 0
    property real contextSwitchesPerHour: 0
    property var topApps: []
    property var categories: []
    property var hourly: []
    property var batteryCurve: []
    property var timeline: []
    property var dailyHeatmap: []
    property var heatmapStats: ({ activeDays: 0, currentStreakDays: 0, longestStreakDays: 0, totalHours: 0 })
    property var deepSessions: []
    property var limitsStatus: []
    property var todayMood: null
    property var recentMoods: []
    property var cfg: ({})
    property var battery: ({
        present: false, capacity: 100, status: "Unknown", onBattery: false,
        wattsNow: 0, healthPct: 100, cycles: 0, energyFullWh: 0, energyNowWh: 0
    })

    property string statusText: ""
    property string errorText: ""
    property bool sunsetActive: false

    visible: overlayVisible || winOpacityAnim.running
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-activitypulse"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    Component.onDestruction: {
        statusTimer.stop();
        refreshTimer.stop();
        if (reportProc.running) reportProc.running = false;
        if (mutProc.running) mutProc.running = false;
    }

    function setStatus(msg: string, isErr: bool): void {
        if (isErr) { errorText = msg; statusText = ""; }
        else { errorText = ""; statusText = msg; }
        if (msg !== "") statusTimer.restart();
        else statusTimer.stop();
    }

    function open(): void {
        if (overlayVisible) {
            Qt.callLater(() => { if (root.overlayVisible) keyCatcher.forceActiveFocus(); });
            return;
        }
        overlayVisible = true;
        animShown = true;
        errorText = "";
        refreshReport();
        refreshTimer.restart();
        Qt.callLater(() => { if (root.overlayVisible) keyCatcher.forceActiveFocus(); });
        if (Theme.uiIsManga) {
            const mc = mangaLoader.item as MangaEditChrome_UI;
            if (mc) mc.triggerImpact();
        }
    }

    function openTab(idx: int): void {
        currentTab = Math.max(0, Math.min(3, idx));
        open();
    }

    function close(): void {
        overlayVisible = false;
        animShown = false;
        refreshTimer.stop();
        if (reportProc.running) reportProc.running = false;
    }

    function toggle(): void {
        if (overlayVisible) close();
        else open();
    }

    function togglePrivacy(): void {
        setPrivacy(privacyRemainingSec > 0 ? 0 : 30);
    }

    function selectPeriod(p: string): void {
        if (period === p) return;
        period = p;
        refreshReport();
    }

    function refreshReport(): void {
        if (reportProc.running) return;
        loading = true;
        reportProc.command = [root.helperPath, "--report", root.period];
        reportProc.running = true;
    }

    function startDaemon(): void {
        Quickshell.execDetached([root.helperPath, "--daemon"]);
        setStatus("Starting ActivityPulse daemon…", false);
        Qt.callLater(() => { if (root.overlayVisible) root.refreshReport(); });
    }

    function setPrivacy(minutes: int): void {
        if (mutProc.running) mutProc.running = false;
        mutProc.stdinEnabled = false;
        mutProc.command = [root.helperPath, "--privacy", String(minutes)];
        mutProc.running = true;
        setStatus(minutes > 0 ? ("Privacy pause enabled (" + minutes + "m)") : "Activity tracking resumed", false);
    }

    function saveConfigPatch(patchObj: var): void {
        if (mutProc.running) mutProc.running = false;
        _pendingMutStdin = JSON.stringify(patchObj);
        mutProc.stdinEnabled = true;
        mutProc.command = [root.helperPath, "--set-config-stdin"];
        mutProc.running = true;
    }

    function logMood(moodVal: int, noteStr: string): void {
        if (mutProc.running) mutProc.running = false;
        _pendingMutStdin = JSON.stringify({ mood: moodVal, note: noteStr || "" });
        mutProc.stdinEnabled = true;
        mutProc.command = [root.helperPath, "--log-mood-stdin"];
        mutProc.running = true;
        setStatus("Check-in saved (" + moodVal + "/5)", false);
    }

    function exportMarkdown(): void {
        if (mutProc.running) mutProc.running = false;
        mutProc.stdinEnabled = false;
        const vp = (cfg && cfg.obsidianVault) ? String(cfg.obsidianVault) : "";
        mutProc.command = vp !== ""
            ? [root.helperPath, "--export-md", root.period, vp]
            : [root.helperPath, "--export-md", root.period];
        mutProc.running = true;
    }

    function toggleWarmFilter(): void {
        if (sunsetActive) {
            Quickshell.execDetached(["pkill", "-x", "hyprsunset"]);
            sunsetActive = false;
            setStatus("Warm screen filter disabled", false);
        } else {
            Quickshell.execDetached(["hyprsunset", "-t", "3800"]);
            sunsetActive = true;
            setStatus("Warm Wind-Down filter ON (3800K)", false);
        }
    }

    Timer {
        id: statusTimer
        interval: 3200
        onTriggered: { root.statusText = ""; root.errorText = ""; }
    }

    // Gentle 15s refresh ONLY while overlay is visibly open (0% CPU when closed)
    Timer {
        id: refreshTimer
        interval: 15000
        repeat: true
        running: false
        onTriggered: if (root.overlayVisible) root.refreshReport()
    }

    Process {
        id: reportProc
        onRunningChanged: if (!running) root.loading = false
        onExited: (exitCode) => {
            root.loading = false;
            if (exitCode !== 0 && root.errorText === "") {
                root.setStatus("Activity helper exited (" + exitCode + ")", true);
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    if (!d.ok) {
                        if (d.error) root.setStatus(String(d.error), true);
                        return;
                    }
                    root.daemonRunning = Boolean(d.daemonRunning);
                    root.privacyRemainingSec = Number(d.privacyRemainingSec) || 0;
                    root.totalSec = Number(d.totalSec) || 0;
                    root.prevTotalSec = Number(d.prevTotalSec) || 0;
                    root.deltaPct = Number(d.deltaPct) || 0;
                    root.onBatterySec = Number(d.onBatterySec) || 0;
                    root.onAcSec = Number(d.onAcSec) || 0;
                    root.focusScore = Number(d.focusScore) || 0;
                    root.deepWorkSec = Number(d.deepWorkSec) || 0;
                    root.bestStreakSec = Number(d.bestStreakSec) || 0;
                    root.contextSwitchesPerHour = Number(d.contextSwitchesPerHour) || 0;
                    if (Array.isArray(d.topApps)) root.topApps = d.topApps;
                    if (Array.isArray(d.categories)) root.categories = d.categories;
                    if (Array.isArray(d.hourly)) root.hourly = d.hourly;
                    if (Array.isArray(d.batteryCurve)) root.batteryCurve = d.batteryCurve;
                    if (Array.isArray(d.timeline)) root.timeline = d.timeline;
                    if (Array.isArray(d.dailyHeatmap)) root.dailyHeatmap = d.dailyHeatmap;
                    if (d.heatmapStats) root.heatmapStats = d.heatmapStats;
                    if (Array.isArray(d.deepSessions)) root.deepSessions = d.deepSessions;
                    if (Array.isArray(d.limitsStatus)) root.limitsStatus = d.limitsStatus;
                    root.todayMood = d.todayMood !== undefined ? d.todayMood : null;
                    if (Array.isArray(d.recentMoods)) root.recentMoods = d.recentMoods;
                    if (d.config) root.cfg = d.config;
                    if (d.battery) root.battery = d.battery;
                } catch (e) {
                    root.setStatus("Report parse error", true);
                }
            }
        }
    }

    Process {
        id: mutProc
        onStarted: {
            if (root._pendingMutStdin !== "") {
                write(root._pendingMutStdin);
                root._pendingMutStdin = "";
            }
            stdinEnabled = false;
        }
        onExited: (exitCode) => {
            root._pendingMutStdin = "";
            if (exitCode !== 0 && root.errorText === "") {
                root.setStatus("Action failed (code " + exitCode + ")", true);
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (raw) {
                    try {
                        const d = JSON.parse(raw);
                        if (d.copied !== undefined) {
                            root.setStatus(d.savedPath ? ("Exported to Obsidian & clipboard: " + d.savedPath) : "Markdown report copied to clipboard", false);
                        } else if (d.ok === false && d.error) {
                            root.setStatus(String(d.error), true);
                        }
                    } catch (e) {}
                }
                if (root.overlayVisible) root.refreshReport();
            }
        }
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: {
            if (root.focusedInput !== null) {
                keyCatcher.forceActiveFocus();
            } else {
                root.close();
            }
        }
        Keys.onPressed: function(event) {
            if (root.textInputFocused) return;
            if (event.key === Qt.Key_1) { root.currentTab = 0; event.accepted = true; }
            else if (event.key === Qt.Key_2) { root.currentTab = 1; event.accepted = true; }
            else if (event.key === Qt.Key_3) { root.currentTab = 2; event.accepted = true; }
            else if (event.key === Qt.Key_4) { root.currentTab = 3; event.accepted = true; }
            else if (event.key === Qt.Key_R) { root.refreshReport(); event.accepted = true; }
        }

        // Backdrop
        Rectangle {
            anchors.fill: parent
            color: root.cBackdrop
            opacity: winBox.opacity
            visible: opacity > 0.001
            MouseArea { anchors.fill: parent; hoverEnabled: false; onClicked: root.close() }
        }

        // Main Window
        Rectangle {
            id: winBox
            width: Math.round(root.isMaximized ? Math.max(640, parent.width - 24) : Math.max(760, Math.min(1220, parent.width - 40)))
            height: Math.round(root.isMaximized ? Math.max(520, parent.height - 28) : Math.max(600, Math.min(860, parent.height - 48)))
            anchors.centerIn: parent
            Behavior on width { enabled: root.animOn; NumberAnimation { duration: root.d(180); easing.type: Easing.OutCubic } }
            Behavior on height { enabled: root.animOn; NumberAnimation { duration: root.d(180); easing.type: Easing.OutCubic } }
            radius: root.rad22
            color: root.cPanelBg
            border.width: 1
            border.color: root.cBorder

            opacity: root.animShown ? 1.0 : 0.0
            scale: root.animShown ? 1.0 : Theme.uiOpenScale
            Behavior on opacity { NumberAnimation { id: winOpacityAnim; duration: root.d(170); easing.type: Theme.uiEaseStd } }
            Behavior on scale { NumberAnimation { id: winScaleAnim; duration: root.d(210); easing.type: Theme.uiEaseEmph; easing.overshoot: Theme.uiOvershoot * 0.5 } }
            layer.enabled: winOpacityAnim.running || winScaleAnim.running

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                onPressed: keyCatcher.forceActiveFocus()
            }

            Loader {
                id: mangaLoader
                anchors.fill: parent
                active: root.overlayVisible && root.sty.isManga && !Theme.uiPerfMode
                asynchronous: true
                sourceComponent: Component {
                    MangaEditChrome_UI {
                        visible: true
                        fxEnabled: root.overlayVisible && Theme.uiFxEnabled
                        accent: root.cAccent
                        radius: root.rad22
                        isDark: root.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: "DEVX // ACTIVITYPULSE"
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10
                z: 2

                // 1. HEADER BAR
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    WindowControls_UI {
                        styleModuleId: "activitypulse"
                        styleModuleTitle: "ActivityPulse"
                        isMaximized: root.isMaximized
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: root.isMaximized = !root.isMaximized
                    }

                    Column {
                        spacing: 1
                        Text {
                            text: "ActivityPulse"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fDisplay
                            font.pixelSize: root.fs16
                            font.bold: true
                            color: root.cText
                        }
                        Text {
                            text: "FOCUS · BATTERY IMPACT · TIMELINE · WELLBEING"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: 9
                            color: root.cTextDim
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Period Switcher (Today | 7d | 30d)
                    Rectangle {
                        id: perBox
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 162
                        radius: root.rad8
                        color: root.cCard
                        border.width: 1
                        border.color: root.cBorder
                        readonly property int pIdx: root.period === "today" ? 0 : (root.period === "7d" ? 1 : 2)
                        readonly property real segW: (width - 6) / 3

                        Rectangle {
                            x: 3; y: 3
                            width: Math.round(perBox.segW)
                            height: perBox.height - 6
                            radius: Math.max(4, root.rad8 - 2)
                            color: root.cAccent
                            transform: Translate {
                                x: Math.round(perBox.pIdx * perBox.segW)
                                Behavior on x { enabled: root.animOn; NumberAnimation { duration: root.d(200); easing.type: Easing.OutBack; easing.overshoot: 0.85 } }
                            }
                        }
                        RowLayout {
                            anchors.fill: parent; anchors.margins: 3; spacing: 0
                            Repeater {
                                model: [
                                    { id: "today", lbl: "Today" },
                                    { id: "7d",    lbl: "7d" },
                                    { id: "30d",   lbl: "30d" }
                                ]
                                delegate: Item {
                                    id: perItem
                                    required property var modelData
                                    readonly property bool sel: root.period === modelData.id
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    Text {
                                        anchors.centerIn: parent
                                        text: perItem.modelData.lbl
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        font.bold: perItem.sel
                                        color: perItem.sel ? root.cOnAccent : root.cTextDim
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selectPeriod(perItem.modelData.id) }
                                }
                            }
                        }
                    }

                    // Live Tracking / Privacy / Start Daemon Badge
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: trackRow.implicitWidth + 16
                        radius: root.rad8
                        color: root.privacyRemainingSec > 0
                               ? root.cWarnTint
                               : (root.daemonRunning ? root.cSuccessTint : root.cDangerTint)
                        border.width: 1
                        border.color: root.privacyRemainingSec > 0
                                      ? root.cWarning
                                      : (root.daemonRunning ? root.cSuccess : root.cDanger)
                        scale: (root.animOn && trkMa.pressed) ? 0.94 : 1.0
                        Behavior on scale { enabled: root.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                        Row {
                            id: trackRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7; height: 7; radius: 4
                                color: root.privacyRemainingSec > 0
                                       ? root.cWarning
                                       : (root.daemonRunning ? root.cSuccess : root.cDanger)
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.privacyRemainingSec > 0
                                      ? ("⏸ PRIVACY " + Math.ceil(root.privacyRemainingSec / 60) + "m")
                                      : (root.daemonRunning ? "TRACKING" : "START DAEMON")
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono
                                font.pixelSize: 10
                                font.bold: true
                                color: root.privacyRemainingSec > 0
                                       ? (root.isDark ? root.cWarning : "#92400E")
                                       : (root.daemonRunning
                                          ? (root.isDark ? root.cSuccess : "#15803D")
                                          : (root.isDark ? root.cDanger : "#B91C1C"))
                            }
                        }
                        MouseArea {
                            id: trkMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!root.daemonRunning) root.startDaemon();
                                else root.togglePrivacy();
                            }
                        }
                    }

                    // Focus Sprint (DND toggle via NotifService)
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: sprintT.implicitWidth + 16
                        radius: root.rad8
                        color: NotifService.dndEnabled ? root.cAccent : root.cCard
                        border.width: 1
                        border.color: NotifService.dndEnabled ? root.cAccent : root.cBorder
                        scale: (root.animOn && sprMa.pressed) ? 0.94 : 1.0
                        Behavior on scale { enabled: root.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                        Text {
                            id: sprintT
                            anchors.centerIn: parent
                            text: NotifService.dndEnabled ? "󰂛 Focus DND ON" : "󰂚 Focus Sprint"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: 10
                            font.bold: NotifService.dndEnabled
                            color: NotifService.dndEnabled ? root.cOnAccent : root.cText
                        }
                        MouseArea {
                            id: sprMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                NotifService.toggleDnd();
                                root.saveConfigPatch({ dndActive: NotifService.dndEnabled });
                                root.setStatus(NotifService.dndEnabled ? "Focus Sprint ON (DND active)" : "Focus Sprint OFF", false);
                            }
                        }
                    }

                    // Export Markdown (.md -> Obsidian / Clipboard)
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: expT.implicitWidth + 16
                        radius: root.rad8
                        color: root.cCard
                        border.width: 1
                        border.color: root.cBorder
                        scale: (root.animOn && expMa.pressed) ? 0.94 : 1.0
                        Behavior on scale { enabled: root.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                        Text {
                            id: expT
                            anchors.centerIn: parent
                            text: "󰈙 Export .md"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.cText
                        }
                        MouseArea {
                            id: expMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.exportMarkdown()
                        }
                    }
                }

                // 2. 4-TAB SEGMENTED SWITCHER (GPU Translate iOS capsule, NO Liquid Glass)
                Rectangle {
                    id: tabBarBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: root.rad10
                    color: root.cCard
                    border.width: 1
                    border.color: root.cBorder
                    readonly property real segW: Math.max(0, (width - 8) / 4)

                    Rectangle {
                        x: 4; y: 4
                        width: Math.round(tabBarBox.segW)
                        height: tabBarBox.height - 8
                        radius: Math.max(6, root.rad10 - 2)
                        color: root.cAccent
                        transform: Translate {
                            x: Math.round(root.currentTab * tabBarBox.segW)
                            Behavior on x {
                                enabled: root.animOn
                                NumberAnimation { duration: root.d(240); easing.type: Easing.OutBack; easing.overshoot: 0.85 }
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 0

                        Repeater {
                            model: [
                                { idx: 0, label: "1 · Overview" },
                                { idx: 1, label: "2 · Battery & Power" },
                                { idx: 2, label: "3 · Timeline" },
                                { idx: 3, label: "4 · Wellbeing & Focus" }
                            ]
                            delegate: Item {
                                id: tBtn
                                required property var modelData
                                readonly property bool sel: root.currentTab === modelData.idx
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                scale: (root.animOn && tMa.pressed) ? 0.94 : 1.0
                                Behavior on scale { enabled: root.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: tBtn.modelData.label
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: root.fMono
                                    font.pixelSize: root.fs10
                                    font.bold: tBtn.sel
                                    color: tBtn.sel ? root.cOnAccent : root.cTextDim
                                }
                                MouseArea {
                                    id: tMa
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.currentTab = tBtn.modelData.idx
                                }
                            }
                        }
                    }
                }

                // 3. LAZY-LOADED TAB BODY (0% idle CPU/RAM for inactive tabs)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 0
                        visible: active
                        sourceComponent: ActivityOverviewTab_UI { host: root }
                    }
                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 1
                        visible: active
                        sourceComponent: ActivityBatteryTab_UI { host: root }
                    }
                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 2
                        visible: active
                        sourceComponent: ActivityTimelineTab_UI { host: root }
                    }
                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 3
                        visible: active
                        sourceComponent: ActivityWellbeingTab_UI { host: root }
                    }
                }

                // 4. CARE & STATUS FOOTER
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.errorText !== ""
                              ? root.errorText
                              : (root.statusText !== ""
                                 ? root.statusText
                                 : ("Battery: " + root.battery.capacity + "% (" + root.battery.wattsNow + "W · " + root.battery.status + ") · 1-4: Tabs · R: Refresh · Esc: Close"))
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: root.fMono
                        font.pixelSize: 10
                        color: root.errorText !== "" ? root.cDanger : (root.statusText !== "" ? root.cAccentFg : root.cTextDim)
                    }
                }
            }
        }
    }
}
