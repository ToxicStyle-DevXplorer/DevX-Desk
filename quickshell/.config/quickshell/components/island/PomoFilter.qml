import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "pomo"
    property string icon: "󰔟"
    property string label: "POMO"
    property bool expanded: false
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Флаг фокуса ввода для Wayland (MainIsland.qml) ---
    property bool hasActiveInput: false

    // --- Динамическая высота: 118 базовый -> 178 с панелью задач и заметок ---
    property string activeDrawer: "" // "", "tasks", "notes"
    readonly property real expandedHeight: activeDrawer !== "" ? 178 : 118

    // Сброс дровера, клавиатурного фокуса и сброс кэша на диск при сворачивании острова
    onExpandedChanged: {
        if (!expanded) {
            if (activeDrawer !== "") activeDrawer = "";
            if (hasActiveInput) hasActiveInput = false;
            flushStateToDisk();
        }
    }

    // --- Режимы: "POMO", "STOPWATCH", "BREATH" ---
    property string activeMode: "POMO"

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

    function setPomoPreset(minutes) {
        let clamped = Math.max(1, Math.min(120, minutes));
        timerRunning = false;
        _timerEndMs = 0;
        timerTotal = clamped * 60;
        timerLeft = clamped * 60;
    }

    function togglePrimaryRun() {
        if (activeMode === "POMO") {
            if (!timerRunning) {
                if (timerLeft <= 0) timerLeft = timerTotal;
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
        } else if (activeMode === "STOPWATCH") {
            swRunning = false;
            _swStartMs = 0;
            _swAccumulatedDs = 0;
            swDeciseconds = 0;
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
    // КОМПАКТНЫЙ ВИД (ТАЙМЕР / СЕКУНДОМЕР / СЧЁТЧИК СЕССИЙ)
    // =========================================================================
    property Component compactView: Row {
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.activeMode === "STOPWATCH"
                  ? root.fmtStopwatch(root.swDeciseconds)
                  : (root.activeMode === "BREATH" ? (root.breathPhases[root.breathPhaseIdx] + " " + root.breathSecLeft + "s") : root.fmtMMSS(root.timerLeft))
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: (root.timerRunning || root.swRunning || root.breathRunning) ? Theme.accentPrimary : Theme.textPrimary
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
    // РАСКРЫТЫЙ ВИД (ТАЙМЕР + ПРЕСЕТЫ + ЗАДАЧИ TODO + ЗАМЕТКИ БЕЗ СБРОСА КУРСОРА)
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + 8

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 4
            spacing: 5

            // =================================================================
            // РЯД 1: ПЕРЕКЛЮЧАТЕЛЬ РЕЖИМОВ (POMO / STOPWATCH / BREATH)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: ["POMO", "STOPWATCH", "BREATH"]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 19
                        radius: 5
                        color: root.activeMode === modelData ? Theme.accentPrimary : Theme.bgElevated
                        border.width: 1
                        border.color: root.activeMode === modelData ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                            color: root.activeMode === modelData ? Theme.bgBase : Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeMode = modelData
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 2: КРУПНЫЙ ДИСПЛЕЙ ВРЕМЕНИ + УПРАВЛЕНИЕ START / RESET
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: timeReadout.implicitHeight

                        Text {
                            id: timeReadout
                            text: root.activeMode === "STOPWATCH"
                                  ? root.fmtStopwatch(root.swDeciseconds)
                                  : (root.activeMode === "BREATH"
                                     ? (root.breathPhases[root.breathPhaseIdx] + " • " + root.breathSecLeft + "s")
                                     : root.fmtMMSS(root.timerLeft))
                            font.family: Theme.fontMono
                            font.pixelSize: 20
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        WheelHandler {
                            enabled: root.activeMode === "POMO" && !root.timerRunning
                            onWheel: (event) => {
                                let step = event.angleDelta.y > 0 ? 1 : -1;
                                root.setPomoPreset(Math.round(root.timerTotal / 60) + step);
                            }
                        }
                    }

                    Rectangle {
                        visible: root.activeMode === "POMO" || root.activeMode === "BREATH"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 3
                        radius: 1.5
                        color: Theme.bgElevated
                        Rectangle {
                            width: parent.width * (root.activeMode === "POMO" ? root.timerProgress : root.breathProgress)
                            height: parent.height
                            radius: 1.5
                            color: Theme.accentPrimary
                            Behavior on width { NumberAnimation { duration: 150 } }
                        }
                    }

                    Row {
                        visible: root.activeMode === "POMO"
                        spacing: 4
                        Repeater {
                            model: [25, 5, 15, 45]
                            delegate: Rectangle {
                                width: 28; height: 14; radius: 4
                                color: root.timerTotal === modelData * 60 ? Theme.accentPrimary : Theme.bgElevated
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData + "m"
                                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                    color: root.timerTotal === modelData * 60 ? Theme.bgBase : Theme.textSecondary
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setPomoPreset(modelData)
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 58
                    Layout.preferredHeight: 36
                    radius: 8
                    property bool runningNow: root.activeMode === "POMO" ? root.timerRunning : (root.activeMode === "STOPWATCH" ? root.swRunning : root.breathRunning)
                    color: runningNow ? "#F59E0B" : Theme.accentPrimary

                    Text {
                        anchors.centerIn: parent
                        text: parent.runningNow ? "PAUSE" : "START"
                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                        color: Theme.bgBase
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePrimaryRun()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 36
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        anchors.centerIn: parent
                        text: "RESET"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: Theme.textPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.resetPrimary()
                    }
                }
            }

            // =================================================================
            // РЯД 3: КНОПКИ TODO ЗАДАЧ, ЗАМЕТОК И СЧЁТЧИК СЕССИЙ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: todoBtnTxt.implicitWidth + 10
                    radius: 5
                    color: root.activeDrawer === "tasks" ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        id: todoBtnTxt
                        anchors.centerIn: parent
                        text: "󰄲 TASKS (" + root.todoList.length + ")"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.activeDrawer === "tasks" ? Theme.bgBase : Theme.textPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.hasActiveInput = false;
                            root.activeDrawer = (root.activeDrawer === "tasks" ? "" : "tasks");
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 19
                    Layout.preferredWidth: noteBtnTxt.implicitWidth + 10
                    radius: 5
                    color: root.activeDrawer === "notes" ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        id: noteBtnTxt
                        anchors.centerIn: parent
                        text: "󰎚 SCRATCHPAD"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.activeDrawer === "notes" ? Theme.bgBase : Theme.textPrimary
                    }
                    MouseArea {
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
            Rectangle {
                visible: root.activeDrawer !== ""
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary

                // --- 1. Todo список ---
                ColumnLayout {
                    visible: root.activeDrawer === "tasks"
                    anchors.fill: parent
                    anchors.margins: 5
                    spacing: 3

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 18
                        radius: 4
                        color: Theme.bgCard
                        border.width: 1
                        border.color: todoInput.activeFocus ? Theme.accentPrimary : Theme.borderDefault

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6; anchors.rightMargin: 4
                            TextInput {
                                id: todoInput
                                Layout.fillWidth: true
                                font.family: Theme.fontMono; font.pixelSize: 8
                                color: Theme.textPrimary
                                clip: true
                                onActiveFocusChanged: root.hasActiveInput = activeFocus
                                Keys.onReturnPressed: {
                                    root.addTodo(text);
                                    text = "";
                                }
                                Keys.onEscapePressed: focus = false

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: todoInput.text.length === 0
                                    text: "+ Add task (LMB done, RMB del)..."
                                    font.family: Theme.fontMono; font.pixelSize: 7
                                    color: Theme.textSecondary
                                }
                            }
                        }
                    }

                    Row {
                        spacing: 4
                        Repeater {
                            model: visibleTodosModel
                            delegate: Rectangle {
                                height: 17
                                width: Math.min(118, tTxt.implicitWidth + 10)
                                radius: 4
                                clip: true
                                color: Theme.bgCard
                                border.width: 1
                                border.color: model.done ? "#22C55E" : Theme.borderDefault

                                Text {
                                    id: tTxt
                                    anchors.centerIn: parent
                                    width: Math.min(108, implicitWidth)
                                    elide: Text.ElideRight
                                    text: (model.done ? "✓ " : "○ ") + model.text
                                    font.family: Theme.fontMono; font.pixelSize: 7
                                    font.strikeout: model.done
                                    color: model.done ? Theme.textSecondary : Theme.textPrimary
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.RightButton) root.removeTodo(index);
                                        else root.toggleTodo(index);
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: root.todoList.length > 3
                            height: 17
                            width: moreTxt.implicitWidth + 8
                            radius: 4
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.accentPrimary
                            Text {
                                id: moreTxt
                                anchors.centerIn: parent
                                text: "+" + (root.todoList.length - 3)
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: Theme.accentPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.clearDoneTodos()
                            }
                        }
                    }
                }

                // --- 2. Scratchpad (текст задаётся императивно, курсор никогда не прыгает) ---
                Item {
                    visible: root.activeDrawer === "notes"
                    anchors.fill: parent
                    anchors.margins: 6

                    TextEdit {
                        id: scratchEdit
                        anchors.fill: parent
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textPrimary
                        wrapMode: TextEdit.Wrap
                        clip: true

                        onActiveFocusChanged: root.hasActiveInput = activeFocus
                        Keys.onEscapePressed: focus = false
                        onTextChanged: {
                            if (root.stateLoaded && text !== root.scratchNote) {
                                root.scratchNote = text;
                                root.scheduleSave();
                            }
                        }

                        Component.onCompleted: {
                            if (root.stateLoaded && text !== root.scratchNote) {
                                text = root.scratchNote;
                            }
                        }

                        Connections {
                            target: root
                            function onStateLoadedChanged() {
                                if (root.stateLoaded && !scratchEdit.activeFocus && scratchEdit.text !== root.scratchNote) {
                                    scratchEdit.text = root.scratchNote;
                                }
                            }
                        }

                        Text {
                            visible: scratchEdit.text.length === 0
                            text: "Quick scratchpad (Esc to unfocus, auto-saved)..."
                            font.family: Theme.fontMono; font.pixelSize: 8
                            color: Theme.textSecondary
                        }
                    }
                }
            }
        }
    }
}