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

    // --- Флаг фокуса ввода для Wayland (MainIsland.qml) ---
    property bool hasActiveInput: false

    // --- Динамическая высота: 118 базовый -> 178 с панелью задач и заметок ---
    property string activeDrawer: "" // "", "tasks", "notes"
    readonly property real expandedHeight: activeDrawer !== "" ? 178 : 118

    // --- Режимы: "POMO", "STOPWATCH", "BREATH" ---
    property string activeMode: "POMO"

    // --- 1. Таймер Pomodoro ---
    property bool timerRunning: false
    property int timerTotal: 1500
    property int timerLeft: 1500
    property int completedSessions: 0
    readonly property real timerProgress: timerTotal > 0 ? Math.max(0, Math.min(1, (timerTotal - timerLeft) / timerTotal)) : 0

    // --- 2. Секундомер (десятые доли секунды) ---
    property bool swRunning: false
    property int swDeciseconds: 0
    property var swLaps: []

    // --- 3. Дыхательный тренажёр (Box Breathing 4-4-4-4) ---
    property bool breathRunning: false
    readonly property var breathPhases: ["INHALE", "HOLD", "EXHALE", "HOLD"]
    property int breathPhaseIdx: 0
    property int breathSecLeft: 4

    // --- 4. Задачи Todo и быстрые заметки (без двусторонней перезаписи TextEdit) ---
    property var todoList: []
    property string scratchNote: ""
    property bool stateLoaded: false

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
        timerRunning = false;
        timerTotal = minutes * 60;
        timerLeft = minutes * 60;
    }

    function togglePrimaryRun() {
        if (activeMode === "POMO") {
            timerRunning = !timerRunning;
        } else if (activeMode === "STOPWATCH") {
            swRunning = !swRunning;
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
            timerLeft = timerTotal;
        } else if (activeMode === "STOPWATCH") {
            swRunning = false;
            swDeciseconds = 0;
            swLaps = [];
        } else {
            breathRunning = false;
            breathPhaseIdx = 0;
            breathSecLeft = 4;
        }
    }

    function addTodo(text) {
        let clean = (text || "").trim();
        if (clean === "") return;
        let next = todoList.slice();
        next.push({ text: clean, done: false });
        todoList = next;
        saveDebounceTimer.restart();
    }

    function toggleTodo(idx) {
        let next = todoList.slice();
        if (idx >= 0 && idx < next.length) {
            next[idx] = { text: next[idx].text, done: !next[idx].done };
            todoList = next;
            saveDebounceTimer.restart();
        }
    }

    function removeTodo(idx) {
        let next = todoList.slice();
        if (idx >= 0 && idx < next.length) {
            next.splice(idx, 1);
            todoList = next;
            saveDebounceTimer.restart();
        }
    }

    function onMiddleAction() {
        togglePrimaryRun();
    }

    // =========================================================================
    // ТАЙМЕРЫ ПОМОДОРО, ДЫХАНИЯ И СЕКУНДОМЕРА
    // =========================================================================
    Timer {
        interval: 1000
        running: root.timerRunning || root.breathRunning
        repeat: true
        onTriggered: {
            if (root.timerRunning) {
                if (root.timerLeft > 1) {
                    root.timerLeft -= 1;
                } else {
                    root.timerRunning = false;
                    root.timerLeft = 0;
                    root.completedSessions += 1;
                    saveDebounceTimer.restart();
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
        onTriggered: root.swDeciseconds += 1
    }

    Timer {
        id: saveDebounceTimer
        interval: 600
        onTriggered: {
            if (!root.stateLoaded || saveStateProc.running) return;
            saveStateProc.payload = JSON.stringify({
                sessions: root.completedSessions,
                todos: root.todoList,
                note: root.scratchNote
            });
            saveStateProc.running = true;
        }
    }

    // =========================================================================
    // ЧТЕНИЕ И СОХРАНЕНИЕ ЗАДАЧ И ЗАМЕТОК (~/.cache/devx-pomo.json)
    // =========================================================================
    Process {
        id: loadStateProc
        running: true
        command: ["python3", "-c",
            "import os\n" +
            "p = os.path.expanduser('~/.cache/devx-pomo.json')\n" +
            "print(open(p).read() if os.path.isfile(p) else '{}')\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    if (typeof d.sessions === "number") root.completedSessions = d.sessions;
                    if (Array.isArray(d.todos)) root.todoList = d.todos;
                    if (typeof d.note === "string") root.scratchNote = d.note;
                } catch (e) {}
                root.stateLoaded = true;
            }
        }
    }

    Process {
        id: saveStateProc
        property string payload: "{}"
        command: ["python3", "-c",
            "import sys, os\n" +
            "p = os.path.expanduser('~/.cache/devx-pomo.json')\n" +
            "os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
            "open(p, 'w').write(sys.argv[1])\n",
            saveStateProc.payload
        ]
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
        ColumnLayout {
            anchors.fill: parent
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

                    Text {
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

                    // Полоса прогресса Pomodoro
                    Rectangle {
                        visible: root.activeMode === "POMO"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 3
                        radius: 1.5
                        color: Theme.bgElevated
                        Rectangle {
                            width: parent.width * root.timerProgress
                            height: parent.height
                            radius: 1.5
                            color: Theme.accentPrimary
                        }
                    }

                    // Пресеты времени для Pomodoro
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

                // Кнопка Start / Pause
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

                // Кнопка Reset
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
                Layout.fillHeight: true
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
                                onActiveFocusChanged: root.hasActiveInput = activeFocus || scratchEdit.activeFocus
                                Keys.onReturnPressed: {
                                    root.addTodo(text);
                                    text = "";
                                }
                                Keys.onEscapePressed: focus = false

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: todoInput.text.length === 0
                                    text: "+ Add task and press Enter..."
                                    font.family: Theme.fontMono; font.pixelSize: 7
                                    color: Theme.textSecondary
                                }
                            }
                        }
                    }

                    Row {
                        spacing: 4
                        Repeater {
                            model: root.todoList.slice(0, 3)
                            delegate: Rectangle {
                                height: 18
                                width: Math.min(130, tRow.implicitWidth + 10)
                                radius: 4
                                color: Theme.bgCard
                                border.width: 1
                                border.color: modelData.done ? "#22C55E" : Theme.borderDefault

                                Row {
                                    id: tRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        text: (modelData.done ? "✓ " : "○ ") + modelData.text
                                        font.family: Theme.fontMono; font.pixelSize: 7
                                        font.strikeout: modelData.done
                                        color: modelData.done ? Theme.textSecondary : Theme.textPrimary
                                    }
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

                        onActiveFocusChanged: root.hasActiveInput = activeFocus || todoInput.activeFocus
                        onTextChanged: {
                            if (root.stateLoaded && text !== root.scratchNote) {
                                root.scratchNote = text;
                                saveDebounceTimer.restart();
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
                            text: "Quick scratchpad (auto-saved)..."
                            font.family: Theme.fontMono; font.pixelSize: 8
                            color: Theme.textSecondary
                        }
                    }
                }
            }
        }
    }
}