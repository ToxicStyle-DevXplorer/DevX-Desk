import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

Item {
    id: root
    property alias visibleTodosModel: visibleTodosModel
    property string filterId: "pomo"
    property string icon: activeMode === "STOPWATCH" ? "󰔛" : (activeMode === "BREATH" ? "󰌪" : (timerRunning ? "󱦟" : "󰔟"))
    property string label: "POMO"
    property bool expanded: false
    property bool isCurrentTab: false
    property bool isCompactTab: false
    readonly property bool hasActiveDrawer: activeDrawer !== "" || hasActiveInput
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: 150
    readonly property int animSmooth: 280

    // --- Флаг фокуса ввода для Wayland (MainIsland.qml) ---
    property bool hasActiveInput: false

    // --- Динамическая высота: 136 базовый -> 194 с панелью задач и заметок ---
    property string activeDrawer: "" // "", "tasks", "notes"
    property string _lastDrawer: ""
    readonly property real expandedHeight: activeDrawer !== "" ? 194 : 136

    onActiveDrawerChanged: {
        if (activeDrawer !== "") _lastDrawer = activeDrawer;
    }

    onExpandedChanged: {
        if (!expanded) {
            if (activeDrawer !== "") activeDrawer = "";
            if (hasActiveInput) hasActiveInput = false;
            flushStateToDisk();
        }
    }

    // --- Режимы: "POMO", "STOPWATCH", "BREATH" ---
    readonly property var modesList: ["POMO", "STOPWATCH", "BREATH"]
    property string activeMode: "POMO"
    readonly property int activeModeIdx: Math.max(0, modesList.indexOf(activeMode))
    readonly property bool isAnyRunning: activeMode === "POMO" ? timerRunning : (activeMode === "STOPWATCH" ? swRunning : breathRunning)

    // --- 1. Таймер Pomodoro (на базе timestamp без дрейфа) ---
    property bool timerRunning: false
    property int timerTotal: 1500
    property int timerLeft: 1500
    property double _timerEndMs: 0
    property int completedSessions: 0
    readonly property real timerProgress: timerTotal > 0 ? Math.max(0, Math.min(1, (timerTotal - timerLeft) / timerTotal)) : 0

    // --- 2. Секундомер (десятые доли секунды без дрейфа) ---
    property bool swRunning: false
    property int swDeciseconds: 0
    property double _swStartMs: 0
    property int _swAccumulatedDs: 0

    // --- 3. Дыхательный тренажёр (Box Breathing 4-4-4-4) ---
    property bool breathRunning: false
    readonly property var breathPhases: ["INHALE", "HOLD", "EXHALE", "WAIT"]
    property int breathPhaseIdx: 0
    property int breathSecLeft: 4
    readonly property real breathProgress: {
        if (breathPhaseIdx === 0) return (5 - breathSecLeft) / 4.0;
        if (breathPhaseIdx === 1) return 1.0;
        if (breathPhaseIdx === 2) return (breathSecLeft - 1) / 4.0;
        return 0.0;
    }
    readonly property color breathColor: (breathPhaseIdx === 0 || breathPhaseIdx === 1) ? "#38BDF8" : "#22C55E"

    // --- Акцент активного режима ---
    readonly property color modeAccent: activeMode === "BREATH"
                                      ? breathColor
                                      : (activeMode === "STOPWATCH" ? "#38BDF8" : Theme.accentPrimary)

    // --- Угол переворота колбы ---
    property real hourglassFlipAngle: 0.0

    Behavior on hourglassFlipAngle {
        NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
    }

    // --- 4. Задачи Todo и быстрые заметки ---
    property var todoList: []
    ListModel { id: visibleTodosModel }
    property string scratchNote: ""
    property bool stateLoaded: false
    property bool _dirtyState: false

    function syncVisibleTodos() {
        let count = Math.min(3, todoList.length);
        while (visibleTodosModel.count > count) {
            visibleTodosModel.remove(visibleTodosModel.count - 1);
        }
        for (let i = 0; i < count; i++) {
            let item = todoList[i];
            if (i < visibleTodosModel.count) {
                visibleTodosModel.set(i, { text: String(item.text || ""), done: !!item.done });
            } else {
                visibleTodosModel.append({ text: String(item.text || ""), done: !!item.done });
            }
        }
    }

    function fmtMMSS(sec) {
        let s = Math.max(0, Math.floor(sec || 0));
        let m = Math.floor(s / 60);
        let r = s % 60;
        return (m < 10 ? "0" + m : m) + ":" + (r < 10 ? "0" + r : r);
    }

    function fmtStopwatch(ds) {
        let totalSec = Math.floor(ds / 10);
        let d = ds % 10;
        let m = Math.floor(totalSec / 60);
        let s = totalSec % 60;
        return (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s) + "." + d;
    }

    function triggerHourglassFlip() {
        hourglassFlipAngle = (hourglassFlipAngle >= 180) ? 0 : 180;
    }

    function setPomoPreset(minutes) {
        let clamped = Math.max(1, Math.min(120, minutes));
        timerRunning = false;
        _timerEndMs = 0;
        timerTotal = clamped * 60;
        timerLeft = clamped * 60;
        triggerHourglassFlip();
    }

    function scrubPomoRatio(ratio) {
        if (activeMode !== "POMO" || timerTotal <= 0) return;
        let clampedRatio = Math.max(0, Math.min(1, ratio));
        let nextLeft = Math.round(timerTotal * (1.0 - clampedRatio));
        timerLeft = nextLeft;
        if (timerRunning) {
            if (nextLeft > 0) {
                _timerEndMs = Date.now() + nextLeft * 1000;
            } else {
                timerRunning = false;
                _timerEndMs = 0;
            }
        }
    }

    function togglePrimaryRun() {
        if (activeMode === "POMO") {
            if (!timerRunning) {
                if (timerLeft <= 0) {
                    timerLeft = timerTotal;
                    triggerHourglassFlip();
                }
                _timerEndMs = Date.now() + timerLeft * 1000;
                timerRunning = true;
            } else {
                timerLeft = Math.max(0, Math.ceil((_timerEndMs - Date.now()) / 1000));
                timerRunning = false;
            }
        } else if (activeMode === "STOPWATCH") {
            if (!swRunning) {
                _swStartMs = Date.now();
                _swAccumulatedDs = swDeciseconds;
                swRunning = true;
            } else {
                swDeciseconds = _swAccumulatedDs + Math.floor((Date.now() - _swStartMs) / 100);
                _swAccumulatedDs = swDeciseconds;
                swRunning = false;
            }
        } else {
            breathRunning = !breathRunning;
            if (breathRunning) {
                breathPhaseIdx = 0;
                breathSecLeft = 4;
            }
        }
    }

    function resetPrimary() {
        if (activeMode === "POMO") {
            timerRunning = false;
            _timerEndMs = 0;
            timerLeft = timerTotal;
            triggerHourglassFlip();
        } else if (activeMode === "STOPWATCH") {
            swRunning = false;
            _swStartMs = 0;
            _swAccumulatedDs = 0;
            swDeciseconds = 0;
            triggerHourglassFlip();
        } else {
            breathRunning = false;
            breathPhaseIdx = 0;
            breathSecLeft = 4;
        }
    }

    function scheduleSave() {
        _dirtyState = true;
        saveDebounceTimer.restart();
    }

    function flushStateToDisk() {
        if (!root.stateLoaded || !root._dirtyState) return;
        root._dirtyState = false;
        pomoStateFile.setText(JSON.stringify({
            sessions: root.completedSessions,
            todos: root.todoList,
            note: root.scratchNote
        }));
    }

    function addTodo(text) {
        let clean = (text || "").trim();
        if (clean === "") return;
        let next = todoList.slice();
        next.unshift({ text: clean, done: false });
        todoList = next;
        syncVisibleTodos();
        scheduleSave();
    }

    function toggleTodo(idx) {
        if (idx < 0 || idx >= todoList.length) return;
        let next = todoList.slice();
        let nextDone = !next[idx].done;
        next[idx] = { text: next[idx].text, done: nextDone };
        todoList = next;
        if (idx < visibleTodosModel.count) {
            visibleTodosModel.setProperty(idx, "done", nextDone);
        }
        scheduleSave();
    }

    function removeTodo(idx) {
        if (idx < 0 || idx >= todoList.length) return;
        let next = todoList.slice();
        next.splice(idx, 1);
        todoList = next;
        syncVisibleTodos();
        scheduleSave();
    }

    function clearDoneTodos() {
        let next = todoList.filter(item => !item.done);
        if (next.length === todoList.length) return;
        todoList = next;
        syncVisibleTodos();
        scheduleSave();
        root.requestBurst("󰃢", "DONE CLEARED", Theme.accentPrimary, 2000, "");
    }

    function onMiddleAction() {
        togglePrimaryRun();
    }

    Component.onDestruction: flushStateToDisk()

    // =========================================================================
    // ТАЙМЕРЫ ПОМОДОРО, ДЫХАНИЯ И СЕКУНДОМЕРА
    // =========================================================================
    Timer {
        interval: 1000
        running: root.timerRunning || root.breathRunning
        repeat: true
        onTriggered: {
            if (root.timerRunning) {
                let rem = Math.ceil((root._timerEndMs - Date.now()) / 1000);
                if (rem > 0) {
                    root.timerLeft = rem;
                } else {
                    root.timerRunning = false;
                    root._timerEndMs = 0;
                    root.timerLeft = 0;
                    root.completedSessions += 1;
                    root.triggerHourglassFlip();
                    root.scheduleSave();
                    root.requestBurst("󰔟", "SESSION DONE!", "#22C55E", 4500, "");
                    SystemState.showHwOsd("󰔟", "POMODORO", "SESSION COMPLETE!", false);
                }
            }
            if (root.breathRunning) {
                if (root.breathSecLeft > 1) {
                    root.breathSecLeft -= 1;
                } else {
                    root.breathPhaseIdx = (root.breathPhaseIdx + 1) % root.breathPhases.length;
                    root.breathSecLeft = 4;
                }
            }
        }
    }

    Timer {
        interval: 100
        running: root.swRunning
        repeat: true
        onTriggered: {
            root.swDeciseconds = root._swAccumulatedDs + Math.floor((Date.now() - root._swStartMs) / 100);
        }
    }

    Timer {
        id: saveDebounceTimer
        interval: 600
        onTriggered: root.flushStateToDisk()
    }

    // =========================================================================
    // НАТИВНОЕ ЧТЕНИЕ И СОХРАНЕНИЕ БЕЗ СПАВНА PYTHON (~/.cache/devx-pomo.json)
    // =========================================================================
    FileView {
        id: pomoStateFile
        path: Quickshell.env("HOME") + "/.cache/devx-pomo.json"
        blockLoading: false

        onLoaded: {
            try {
                let d = JSON.parse(text());
                if (typeof d.sessions === "number") root.completedSessions = Math.max(0, Math.floor(d.sessions));
                if (Array.isArray(d.todos)) {
                    root.todoList = d.todos;
                    root.syncVisibleTodos();
                }
                if (typeof d.note === "string") root.scratchNote = d.note;
            } catch (e) {}
            root.stateLoaded = true;
        }

        onLoadFailed: {
            root.stateLoaded = true;
        }
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (ТАЙМЕР / СЕКУНДОМЕР + СЧЁТЧИК СЕССИЙ)
    // =========================================================================
    property Component compactView: Row {
        spacing: root.gridGap

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.activeMode === "STOPWATCH"
                  ? root.fmtStopwatch(root.swDeciseconds)
                  : (root.activeMode === "BREATH" ? (root.breathPhases[root.breathPhaseIdx] + " " + root.breathSecLeft + "s") : root.fmtMMSS(root.timerLeft))
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.isAnyRunning ? Theme.accentPrimary : Theme.textPrimary
            Behavior on color { ColorAnimation { duration: root.animFast } }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 14
            width: sesTxt.implicitWidth + 6
            radius: 4
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault

            Text {
                id: sesTxt
                anchors.centerIn: parent
                text: "󰄬 " + root.completedSessions
                font.family: Theme.fontMono
                font.pixelSize: 7
                font.bold: true
                color: Theme.textSecondary
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (LIQUID ПЕРЕХОДЫ + ПЕСОЧНЫЕ ЧАСЫ + ПЛАЗМЕННЫЙ ФИЛАМЕНТ)
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + (root.gridGap * 2)
        focus: root.isCurrentTab && !root.hasActiveInput
        Keys.onPressed: (event) => {
            if (root.hasActiveInput) return;
            if (event.key === Qt.Key_Space) { root.togglePrimaryRun(); event.accepted = true; }
            else if (event.key === Qt.Key_R) { root.resetPrimary(); event.accepted = true; }
            else if (event.key === Qt.Key_1) { root.activeMode = "POMO"; event.accepted = true; }
            else if (event.key === Qt.Key_2) { root.activeMode = "STOPWATCH"; event.accepted = true; }
            else if (event.key === Qt.Key_3) { root.activeMode = "BREATH"; event.accepted = true; }
        }

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.gridGap
            spacing: root.gridGap

            // =================================================================
            // РЯД 1: ПЕРЕКЛЮЧАТЕЛЬ РЕЖИМОВ С LIQUID-ПЕРЕТЕКАНИЕМ ПЛАШКИ
            // =================================================================
            PomoModeBar {
                pomoRoot: root
            }

            // =================================================================
            // РЯД 2: ОРБИТАЛЬНЫЕ ПЕСОЧНЫЕ ЧАСЫ + ДИСПЛЕЙ ВРЕМЕНИ + КНОПКИ
            // =================================================================
            PomoTimerStage {
                pomoRoot: root
            }

            // =================================================================
            // РЯД 3: МАГНИТНЫЙ ПЛАЗМЕННЫЙ ФИЛАМЕНТ И GLYPH-ГОРИЗОНТ (КАК В MEDIA)
            // =================================================================
            PomoWaveformBar {
                pomoRoot: root
            }

            // =================================================================
            // РЯД 4: КНОПКИ TODO ЗАДАЧ, ЗАМЕТОК И СЧЁТЧИК СЕССИЙ (ИСХОДНЫЕ ЦВЕТА)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: todoBtnTxt.implicitWidth + 10
                    radius: 5
                    readonly property bool isOpen: root.activeDrawer === "tasks"
                    color: isOpen ? Theme.accentPrimary : (tasksHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
                    border.width: 1
                    border.color: (isOpen || tasksHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
                    scale: tasksMa.pressed ? 0.93 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: todoBtnTxt
                        anchors.centerIn: parent
                        text: "󰄲 TASKS (" + root.todoList.length + ")"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: parent.isOpen ? Theme.bgBase : Theme.textPrimary
                        Behavior on color { ColorAnimation { duration: root.animFast } }
                    }

                    HoverHandler { id: tasksHover }
                    MouseArea {
                        id: tasksMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.hasActiveInput = false;
                            root.activeDrawer = (root.activeDrawer === "tasks" ? "" : "tasks");
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: noteBtnTxt.implicitWidth + 10
                    radius: 5
                    readonly property bool isOpen: root.activeDrawer === "notes"
                    color: isOpen ? Theme.accentPrimary : (notesHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
                    border.width: 1
                    border.color: (isOpen || notesHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
                    scale: notesMa.pressed ? 0.93 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: noteBtnTxt
                        anchors.centerIn: parent
                        text: "󰎚 SCRATCHPAD"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: parent.isOpen ? Theme.bgBase : Theme.textPrimary
                        Behavior on color { ColorAnimation { duration: root.animFast } }
                    }

                    HoverHandler { id: notesHover }
                    MouseArea {
                        id: notesMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.hasActiveInput = false;
                            root.activeDrawer = (root.activeDrawer === "notes" ? "" : "notes");
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "SESSIONS: " + root.completedSessions
                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                    color: Theme.accentPrimary
                }
            }

            // =================================================================
            // ВЫДВИЖНОЙ БЛОК: TODO-СПИСОК ИЛИ ЗАМЕТКИ БЕЗ ПЕРЕЗАПИСИ КУРСОРА
            // =================================================================
            PomoDrawer {
                pomoRoot: root
            }
        }
    }
}
