import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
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
            Item {
                id: modeSwitchBar
                Layout.fillWidth: true
                Layout.preferredHeight: 20
                property int hoveredIdx: -1

                // Фоновые слоты кнопок (исходный тёмный фон Theme.bgElevated)
                RowLayout {
                    anchors.fill: parent
                    spacing: 4

                    Repeater {
                        model: root.modesList
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 6
                            readonly property bool isSelected: root.activeMode === modelData
                            readonly property bool isHovered: modeSwitchBar.hoveredIdx === index
                            color: (!isSelected && isHovered) ? Qt.alpha(Theme.accentPrimary, 0.12) : Theme.bgElevated
                            border.width: 1
                            border.color: (isSelected || isHovered) ? Theme.accentPrimary : Theme.borderDefault
                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        }
                    }
                }

                // Сплошная плашка цвета Theme.accentPrimary с упругой жидкой физикой перетекания
                Rectangle {
                    id: liquidIndicator
                    readonly property real gapW: 4
                    readonly property real itemW: (modeSwitchBar.width - gapW * 2) / 3
                    x: root.activeModeIdx * (itemW + gapW)
                    y: 0
                    width: itemW
                    height: modeSwitchBar.height
                    radius: 6
                    color: Theme.accentPrimary
                    border.width: 1
                    border.color: Theme.accentPrimary

                    property real stretchX: 1.0
                    property real stretchY: 1.0
                    transform: Scale {
                        origin.x: liquidIndicator.width / 2
                        origin.y: liquidIndicator.height / 2
                        xScale: liquidIndicator.stretchX
                        yScale: liquidIndicator.stretchY
                    }

                    Behavior on x {
                        NumberAnimation { duration: 360; easing.type: Easing.OutBack; easing.overshoot: 1.18 }
                    }

                    Connections {
                        target: root
                        function onActiveModeChanged() {
                            liquidFlowAnim.restart();
                            modeLiquidTransition.restart();
                        }
                    }

                    SequentialAnimation {
                        id: liquidFlowAnim
                        ParallelAnimation {
                            NumberAnimation { target: liquidIndicator; property: "stretchX"; to: 1.16; duration: 115; easing.type: Easing.OutQuad }
                            NumberAnimation { target: liquidIndicator; property: "stretchY"; to: 0.85; duration: 115; easing.type: Easing.OutQuad }
                        }
                        ParallelAnimation {
                            NumberAnimation { target: liquidIndicator; property: "stretchX"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                            NumberAnimation { target: liquidIndicator; property: "stretchY"; to: 1.0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                        }
                    }
                }

                // Интерактивный слой текста и кликов поверх перетекающей плашки
                RowLayout {
                    anchors.fill: parent
                    spacing: 4

                    Repeater {
                        model: root.modesList
                        delegate: Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            readonly property bool isSelected: root.activeMode === modelData

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                font.bold: true
                                color: parent.isSelected ? Theme.bgBase : Theme.textPrimary
                                scale: modeMa.pressed ? 0.92 : (parent.isSelected ? 1.03 : 1.0)
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                                Behavior on scale { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutBack } }
                            }

                            HoverHandler {
                                onHoveredChanged: {
                                    if (hovered) modeSwitchBar.hoveredIdx = index;
                                    else if (modeSwitchBar.hoveredIdx === index) modeSwitchBar.hoveredIdx = -1;
                                }
                            }
                            MouseArea {
                                id: modeMa
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activeMode = modelData
                            }
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 2: ОРБИТАЛЬНЫЕ ПЕСОЧНЫЕ ЧАСЫ + ДИСПЛЕЙ ВРЕМЕНИ + КНОПКИ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Орбитальный реактор с живыми песочными часами (44x44)
                Item {
                    id: hgReactor
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44

                    property real morphPulse: 1.0
                    scale: (hgMouse.pressed ? 0.90 : (hgMouse.containsMouse ? 1.05 : 1.0)) * morphPulse
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutBack } }

                    readonly property real arcRatio: root.activeMode === "POMO"
                                                   ? (1.0 - root.timerProgress)
                                                   : (root.activeMode === "BREATH"
                                                      ? root.breathProgress
                                                      : ((root.swDeciseconds % 600) / 600.0))

                    // Пульсирующий ореол активности
                    Rectangle {
                        anchors.centerIn: parent
                        width: 44
                        height: 44
                        radius: 22
                        color: Qt.alpha(root.modeAccent, root.isAnyRunning ? 0.14 : 0.04)
                        border.width: 1
                        border.color: root.modeAccent
                        opacity: root.isAnyRunning ? 0.65 : 0.22
                        scale: root.isAnyRunning ? 1.04 : 0.94
                        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuad } }
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                    }

                    // Внешняя орбита маркеров
                    Item {
                        anchors.fill: parent
                        RotationAnimator on rotation {
                            running: root.isCurrentTab && root.isAnyRunning
                            from: 0; to: 360
                            duration: root.activeMode === "STOPWATCH" ? 2400 : 12000
                            loops: Animation.Infinite
                        }

                        Repeater {
                            model: 6
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 60
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 1.5
                                    width: root.isAnyRunning ? 3.2 : 2.0
                                    height: 1.5
                                    radius: 0.75
                                    color: (hgMouse.containsMouse || root.isAnyRunning) ? root.modeAccent : Theme.matrixOff
                                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                                }
                            }
                        }
                    }

                    // Внутренняя встречная орбита
                    Item {
                        anchors.fill: parent
                        anchors.margins: 4
                        RotationAnimator on rotation {
                            running: root.isCurrentTab && root.isAnyRunning
                            from: 360; to: 0
                            duration: root.activeMode === "STOPWATCH" ? 1800 : 8500
                            loops: Animation.Infinite
                        }

                        Repeater {
                            model: 4
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 90 + 45
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    width: 1.5
                                    height: 1.5
                                    radius: 0.75
                                    color: Theme.textSecondary
                                    opacity: 0.6
                                }
                            }
                        }
                    }

                    // Векторная дуга оставшегося времени
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        antialiasing: true

                        ShapePath {
                            strokeWidth: 2.0
                            strokeColor: Theme.matrixOff
                            fillColor: "transparent"
                            PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
                        }

                        ShapePath {
                            strokeWidth: 2.0
                            strokeColor: root.modeAccent
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            PathAngleArc {
                                centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                                startAngle: -90; sweepAngle: Math.max(6, parent.parent.arcRatio * 360)
                            }
                        }
                    }

                    // Центральная капсула с песочными часами (статичный Canvas + GPU-струйка)
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        anchors.centerIn: parent
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: hgMouse.containsMouse ? root.modeAccent : Theme.borderDefault
                        Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

                        Item {
                            id: hourglassHolder
                            anchors.centerIn: parent
                            width: 20
                            height: 22
                            rotation: root.hourglassFlipAngle

                            readonly property real topFill: {
                                if (root.activeMode === "POMO") return Math.max(0, Math.min(1, 1.0 - root.timerProgress));
                                if (root.activeMode === "BREATH") return Math.max(0, Math.min(1, root.breathProgress));
                                return 1.0 - ((root.swDeciseconds % 600) / 600.0);
                            }
                            readonly property real botFill: 1.0 - topFill
                            readonly property bool flowing: root.isAnyRunning && (root.activeMode !== "POMO" || root.timerLeft > 0)
                            readonly property real streamEndY: Math.min(height - 3.0, (height - 2.5) - ((height * 0.5 - 2.5) * Math.pow(botFill, 0.68)) + 0.5)

                            Canvas {
                                id: hourglassCanvas
                                anchors.fill: parent
                                antialiasing: true

                                readonly property real topFill: hourglassHolder.topFill
                                readonly property real botFill: hourglassHolder.botFill
                                readonly property bool flowing: hourglassHolder.flowing
                                readonly property color accentCol: root.modeAccent

                                onTopFillChanged: if (root.isCurrentTab) requestPaint()
                                onFlowingChanged: if (root.isCurrentTab) requestPaint()
                                onAccentColChanged: if (root.isCurrentTab) requestPaint()
                                onVisibleChanged: if (visible && root.isCurrentTab) requestPaint()

                                onPaint: {
                                    let ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);

                                    let cx = width / 2;
                                    let cy = height / 2;
                                    let topY = 2.5;
                                    let botY = height - 2.5;
                                    let halfW = 6.2;
                                    let neckW = 1.1;
                                    let bulbH = cy - topY;

                                    // 1. Верхний песок
                                    if (topFill > 0.01) {
                                        ctx.save();
                                        ctx.beginPath();
                                        ctx.moveTo(cx - halfW, topY);
                                        ctx.lineTo(cx + halfW, topY);
                                        ctx.lineTo(cx + neckW, cy);
                                        ctx.lineTo(cx - neckW, cy);
                                        ctx.closePath();
                                        ctx.clip();

                                        let sandTopY = cy - bulbH * Math.pow(topFill, 0.62);
                                        let dip = flowing ? 1.6 : 0.0;
                                        ctx.fillStyle = accentCol;
                                        ctx.beginPath();
                                        ctx.moveTo(cx - halfW - 1, sandTopY);
                                        ctx.quadraticCurveTo(cx, sandTopY + dip, cx + halfW + 1, sandTopY);
                                        ctx.lineTo(cx + halfW + 1, cy + 1);
                                        ctx.lineTo(cx - halfW - 1, cy + 1);
                                        ctx.closePath();
                                        ctx.fill();
                                        ctx.restore();
                                    }

                                    // 2. Нижний песок — коническая горка
                                    if (botFill > 0.01) {
                                        ctx.save();
                                        ctx.beginPath();
                                        ctx.moveTo(cx - neckW, cy);
                                        ctx.lineTo(cx + neckW, cy);
                                        ctx.lineTo(cx + halfW, botY);
                                        ctx.lineTo(cx - halfW, botY);
                                        ctx.closePath();
                                        ctx.clip();

                                        let moundH = bulbH * Math.pow(botFill, 0.68);
                                        let baseSandY = botY - moundH;
                                        let peakY = Math.max(cy + 1.5, baseSandY - (flowing ? 2.0 : 0.8));

                                        ctx.fillStyle = accentCol;
                                        ctx.beginPath();
                                        ctx.moveTo(cx - halfW - 1, botY + 1);
                                        ctx.lineTo(cx - halfW - 1, baseSandY + 1.2);
                                        ctx.quadraticCurveTo(cx, peakY, cx + halfW + 1, baseSandY + 1.2);
                                        ctx.lineTo(cx + halfW + 1, botY + 1);
                                        ctx.closePath();
                                        ctx.fill();
                                        ctx.restore();
                                    }

                                    // 3. Стеклянный контур колб
                                    ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.55);
                                    ctx.lineWidth = 1.15;
                                    ctx.lineJoin = "round";
                                    ctx.beginPath();
                                    ctx.moveTo(cx - halfW, topY);
                                    ctx.lineTo(cx + halfW, topY);
                                    ctx.lineTo(cx + neckW, cy);
                                    ctx.lineTo(cx + halfW, botY);
                                    ctx.lineTo(cx - halfW, botY);
                                    ctx.lineTo(cx - neckW, cy);
                                    ctx.closePath();
                                    ctx.stroke();

                                    // 4. Верхняя и нижняя крышки корпуса часов
                                    ctx.strokeStyle = accentCol;
                                    ctx.lineWidth = 1.8;
                                    ctx.lineCap = "round";
                                    ctx.beginPath();
                                    ctx.moveTo(cx - halfW - 1.2, topY - 0.6);
                                    ctx.lineTo(cx + halfW + 1.2, topY - 0.6);
                                    ctx.moveTo(cx - halfW - 1.2, botY + 0.6);
                                    ctx.lineTo(cx + halfW + 1.2, botY + 0.6);
                                    ctx.stroke();
                                }
                            }

                            // Аппаратная GPU-струйка падающего песка и микро-песчинки
                            Rectangle {
                                visible: hourglassHolder.flowing
                                x: hourglassHolder.width * 0.5 - 0.6
                                y: hourglassHolder.height * 0.5 - 0.5
                                width: 1.2
                                height: Math.max(1, hourglassHolder.streamEndY - y)
                                color: root.modeAccent
                            }

                            Rectangle {
                                visible: hourglassHolder.flowing
                                x: hourglassHolder.width * 0.5 - 0.7
                                width: 1.4
                                height: 1.4
                                color: Theme.textPrimary
                                NumberAnimation on y {
                                    running: root.isCurrentTab && hourglassHolder.flowing
                                    from: hourglassHolder.height * 0.5
                                    to: Math.max(hourglassHolder.height * 0.5 + 1.5, hourglassHolder.streamEndY)
                                    duration: 600
                                    loops: Animation.Infinite
                                }
                            }

                            Rectangle {
                                visible: hourglassHolder.flowing
                                x: hourglassHolder.width * 0.5 - 0.7
                                width: 1.4
                                height: 1.4
                                color: Theme.textPrimary
                                SequentialAnimation on y {
                                    running: root.isCurrentTab && hourglassHolder.flowing
                                    loops: Animation.Infinite
                                    PauseAnimation { duration: 300 }
                                    NumberAnimation {
                                        from: hourglassHolder.height * 0.5
                                        to: Math.max(hourglassHolder.height * 0.5 + 1.5, hourglassHolder.streamEndY)
                                        duration: 600
                                    }
                                }
                            }
                        }
                    }

                    WheelHandler {
                        enabled: root.activeMode === "POMO" && !root.timerRunning
                        onWheel: (event) => {
                            let step = event.angleDelta.y > 0 ? 1 : -1;
                            root.setPomoPreset(Math.round(root.timerTotal / 60) + step);
                        }
                    }

                    MouseArea {
                        id: hgMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) root.resetPrimary();
                            else root.togglePrimaryRun();
                        }
                    }
                }

                // Дисплей времени + пресеты с упругой liquid-анимацией перехода между режимами
                ColumnLayout {
                    id: timeMetaBox
                    Layout.fillWidth: true
                    spacing: 3

                    property real liquidShiftX: 0
                    property real liquidScaleX: 1.0
                    property real liquidScaleY: 1.0
                    property real liquidOpacity: 1.0

                    opacity: liquidOpacity
                    transform: [
                        Translate { x: timeMetaBox.liquidShiftX },
                        Scale {
                            origin.x: timeMetaBox.width * 0.25
                            origin.y: timeMetaBox.height * 0.5
                            xScale: timeMetaBox.liquidScaleX
                            yScale: timeMetaBox.liquidScaleY
                        }
                    ]

                    ParallelAnimation {
                        id: modeLiquidTransition
                        NumberAnimation { target: timeMetaBox; property: "liquidShiftX"; from: 12; to: 0; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                        NumberAnimation { target: timeMetaBox; property: "liquidOpacity"; from: 0.15; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                        SequentialAnimation {
                            ParallelAnimation {
                                NumberAnimation { target: timeMetaBox; property: "liquidScaleX"; from: 0.90; to: 1.05; duration: 150; easing.type: Easing.OutQuad }
                                NumberAnimation { target: timeMetaBox; property: "liquidScaleY"; from: 1.08; to: 0.96; duration: 150; easing.type: Easing.OutQuad }
                            }
                            ParallelAnimation {
                                NumberAnimation { target: timeMetaBox; property: "liquidScaleX"; to: 1.0; duration: 210; easing.type: Easing.OutBack }
                                NumberAnimation { target: timeMetaBox; property: "liquidScaleY"; to: 1.0; duration: 210; easing.type: Easing.OutBack }
                            }
                        }
                        SequentialAnimation {
                            NumberAnimation { target: hgReactor; property: "morphPulse"; to: 0.88; duration: 110; easing.type: Easing.OutQuad }
                            NumberAnimation { target: hgReactor; property: "morphPulse"; to: 1.0; duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
                        }
                    }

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
                            color: (root.activeMode === "BREATH" && root.breathRunning) ? root.breathColor : Theme.textPrimary
                            Behavior on color { ColorAnimation { duration: root.animSmooth } }
                        }

                        WheelHandler {
                            enabled: root.activeMode === "POMO" && !root.timerRunning
                            onWheel: (event) => {
                                let step = event.angleDelta.y > 0 ? 1 : -1;
                                root.setPomoPreset(Math.round(root.timerTotal / 60) + step);
                            }
                        }
                    }

                    // Пресеты времени
                    Row {
                        visible: root.activeMode === "POMO"
                        spacing: 4
                        Repeater {
                            model: [25, 5, 15, 45]
                            delegate: Rectangle {
                                width: 30; height: 15; radius: 4
                                readonly property bool isActivePreset: root.timerTotal === modelData * 60
                                color: isActivePreset ? Theme.accentPrimary : (presetHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
                                border.width: 1
                                border.color: (isActivePreset || presetHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
                                scale: presetMa.pressed ? 0.92 : 1.0

                                Behavior on color { ColorAnimation { duration: root.animFast } }
                                Behavior on border.color { ColorAnimation { duration: root.animFast } }
                                Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData + "m"
                                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                    color: parent.isActivePreset ? Theme.bgBase : Theme.textSecondary
                                    Behavior on color { ColorAnimation { duration: root.animFast } }
                                }

                                HoverHandler { id: presetHover }
                                MouseArea {
                                    id: presetMa
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setPomoPreset(modelData)
                                }
                            }
                        }
                    }

                    // Индикатор фаз дыхания
                    Row {
                        visible: root.activeMode === "BREATH"
                        spacing: 4
                        Repeater {
                            model: ["IN", "HOLD", "OUT", "WAIT"]
                            delegate: Rectangle {
                                width: 30; height: 15; radius: 4
                                readonly property bool isPhaseNow: root.breathPhaseIdx === index
                                color: isPhaseNow ? Theme.accentPrimary : Theme.bgElevated
                                border.width: 1
                                border.color: isPhaseNow ? Theme.accentPrimary : Theme.borderDefault
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                                Behavior on border.color { ColorAnimation { duration: root.animFast } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                    color: parent.isPhaseNow ? Theme.bgBase : Theme.textSecondary
                                }
                            }
                        }
                    }

                    // Подпись для секундомера
                    Text {
                        visible: root.activeMode === "STOPWATCH"
                        text: root.swRunning ? "RUNNING • 0.1s" : "CHRONOGRAPH • 0.1s"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.swRunning ? Theme.accentPrimary : Theme.textSecondary
                    }
                }

                // Кнопки START/PAUSE и RESET (исходные цвета и стиль)
                Rectangle {
                    Layout.preferredWidth: 60
                    Layout.preferredHeight: 38
                    radius: 8
                    property bool runningNow: root.activeMode === "POMO" ? root.timerRunning : (root.activeMode === "STOPWATCH" ? root.swRunning : root.breathRunning)
                    color: runningNow ? "#F59E0B" : Theme.accentPrimary
                    border.width: 1
                    border.color: startHover.hovered ? "#FFFFFF" : (runningNow ? "#FBBF24" : Theme.accentPrimary)
                    opacity: startHover.hovered ? 0.92 : 1.0
                    scale: startMa.pressed ? 0.93 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on opacity { NumberAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: parent.runningNow ? "PAUSE" : "START"
                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                        color: Theme.bgBase
                    }

                    HoverHandler { id: startHover }
                    MouseArea {
                        id: startMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePrimaryRun()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 38
                    radius: 8
                    color: resetHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.12) : Theme.bgElevated
                    border.width: 1
                    border.color: resetHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                    scale: resetMa.pressed ? 0.93 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: "RESET"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: resetHover.hovered ? Theme.accentPrimary : Theme.textPrimary
                        Behavior on color { ColorAnimation { duration: root.animFast } }
                    }

                    HoverHandler { id: resetHover }
                    MouseArea {
                        id: resetMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.resetPrimary()
                    }
                }
            }

            // =================================================================
            // РЯД 3: МАГНИТНЫЙ ПЛАЗМЕННЫЙ ФИЛАМЕНТ И GLYPH-ГОРИЗОНТ (КАК В MEDIA)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                readonly property real barRatio: {
                    if (root.activeMode === "POMO") return root.timerProgress;
                    if (root.activeMode === "BREATH") return root.breathProgress;
                    return (root.swDeciseconds % 600) / 600.0;
                }

                Text {
                    Layout.preferredWidth: 28
                    text: (waveMa.containsMouse && root.activeMode === "POMO" && root.timerTotal > 0)
                          ? root.fmtMMSS(Math.round((waveMa.mouseX / Math.max(1, waveMa.width)) * root.timerTotal))
                          : (root.activeMode === "POMO"
                             ? root.fmtMMSS(Math.max(0, root.timerTotal - root.timerLeft))
                             : (root.activeMode === "BREATH"
                                ? root.breathPhases[root.breathPhaseIdx]
                                : root.fmtMMSS(Math.floor(root.swDeciseconds / 10))))
                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                    color: (waveMa.containsMouse && root.activeMode === "POMO") ? Theme.accentPrimary : Theme.textSecondary
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                Item {
                    id: waveContainer
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24

                    property real flowPhase: 0.0
                    property real energySmooth: root.isAnyRunning ? 1.0 : 0.0
                    property real hoverSmooth: waveMa.containsMouse ? 1.0 : 0.0
                    property real smoothProgress: parent.barRatio

                    Behavior on energySmooth { NumberAnimation { duration: 360; easing.type: Easing.OutExpo } }
                    Behavior on hoverSmooth { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on smoothProgress {
                        enabled: !waveMa.pressed
                        NumberAnimation {
                            duration: root.activeMode === "BREATH" ? 900 : 140
                            easing.type: root.activeMode === "BREATH" ? Easing.InOutSine : Easing.OutQuad
                        }
                    }

                    onSmoothProgressChanged: if (root.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
                    onEnergySmoothChanged: if (root.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
                    onHoverSmoothChanged: if (root.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
                    onWidthChanged: if (root.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()

                    Timer {
                        interval: 33 // ~30 FPS плавный поток волны как в MediaFilter
                        running: root.isCurrentTab && (waveContainer.energySmooth > 0.01 || waveContainer.hoverSmooth > 0.01)
                        repeat: true
                        onTriggered: {
                            waveContainer.flowPhase += root.activeMode === "STOPWATCH" ? 0.24 : 0.18;
                            waveCanvas.requestPaint();
                        }
                    }

                    Canvas {
                        id: waveCanvas
                        anchors.fill: parent
                        antialiasing: true

                        property var _cachedGrad: null
                        property real _gradHeadX: -1
                        property color _gradAcc: "transparent"

                        onPaint: {
                            let ctx = getContext("2d");
                            let w = width;
                            let h = height;
                            ctx.clearRect(0, 0, w, h);
                            if (w <= 4 || h <= 4) return;

                            let midY = h * 0.5;
                            let prog = Math.max(0, Math.min(1, waveContainer.smoothProgress));
                            let headX = prog * w;
                            let energy = waveContainer.energySmooth;
                            let hover = waveContainer.hoverSmooth;
                            let mx = waveMa.mouseX;
                            let my = waveMa.mouseY;
                            let acc = root.modeAccent;
                            let offCol = Theme.matrixOff;

                            function sampleY(x, phaseShift, ampScale) {
                                let ratio = x / w;
                                let edgeEnv = Math.sin(Math.PI * Math.min(1, Math.max(0, ratio)));
                                let harmonic = 0.35 + 0.22 * Math.sin(ratio * 14.0 - waveContainer.flowPhase * 0.7);
                                let wave = Math.sin(x * 0.085 - waveContainer.flowPhase + phaseShift) * 0.65
                                         + Math.cos(x * 0.17 + waveContainer.flowPhase * 1.3 - phaseShift) * 0.35;
                                let disp = wave * (2.0 + harmonic * 7.5) * edgeEnv * energy * ampScale;

                                // Магнитное притяжение струны к курсору мыши
                                if (hover > 0.01) {
                                    let dx = x - mx;
                                    let dist = Math.abs(dx);
                                    if (dist < 42) {
                                        let pull = Math.pow(1.0 - dist / 42.0, 2) * hover;
                                        let targetPullY = Math.max(-7, Math.min(7, (my - midY) * 0.75));
                                        disp += targetPullY * pull;
                                    }
                                }
                                return midY + disp;
                            }

                            function drawSmoothCurve(maxX, phaseShift, ampScale) {
                                let step = 8;
                                let prevX = 0;
                                let prevY = sampleY(0, phaseShift, ampScale);
                                ctx.beginPath();
                                ctx.moveTo(prevX, prevY);
                                for (let x = step; x < maxX; x += step) {
                                    let curY = sampleY(x, phaseShift, ampScale);
                                    let midX = (prevX + x) * 0.5;
                                    ctx.quadraticCurveTo(prevX, prevY, midX, (prevY + curY) * 0.5);
                                    prevX = x;
                                    prevY = curY;
                                }
                                let endY = sampleY(maxX, phaseShift, ampScale);
                                ctx.quadraticCurveTo(prevX, prevY, maxX, endY);
                                return endY;
                            }

                            // 1. Будущий отрезок: минималистичный Glyph-горизонт из микроточек
                            let dotStep = 8;
                            for (let dx = Math.ceil((headX + 5) / dotStep) * dotStep; dx < w - 2; dx += dotStep) {
                                let ripple = Math.sin(dx * 0.12 - waveContainer.flowPhase * 0.8) * 1.2 * energy;
                                let distCursor = hover > 0.01 ? Math.abs(dx - mx) : 999;
                                let nearCursor = distCursor < 28 ? (1.0 - distCursor / 28.0) * hover : 0;

                                ctx.beginPath();
                                ctx.arc(dx, midY + ripple, 1.0 + nearCursor * 0.9, 0, Math.PI * 2);
                                ctx.fillStyle = nearCursor > 0.1
                                    ? Qt.rgba(acc.r, acc.g, acc.b, 0.35 + nearCursor * 0.55)
                                    : Qt.rgba(offCol.r, offCol.g, offCol.b, 0.55);
                                ctx.fill();
                            }

                            // 2. Пройденный отрезок: двухфазный плазменный филамент (без save/clip/restore)
                            let orbY = midY;
                            if (headX > 1) {
                                if (energy > 0.04) {
                                    drawSmoothCurve(headX, 1.8, 0.72);
                                    ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.28 * energy);
                                    ctx.lineWidth = 1.2;
                                    ctx.stroke();
                                }

                                if (!_cachedGrad || Math.abs(headX - _gradHeadX) > 4 || _gradAcc !== acc) {
                                    let grad = ctx.createLinearGradient(0, 0, Math.max(12, headX), 0);
                                    grad.addColorStop(0.0, Qt.rgba(acc.r, acc.g, acc.b, 0.28));
                                    grad.addColorStop(0.65, Qt.rgba(acc.r, acc.g, acc.b, 0.82));
                                    grad.addColorStop(1.0, Qt.rgba(acc.r, acc.g, acc.b, 1.0));
                                    _cachedGrad = grad;
                                    _gradHeadX = headX;
                                    _gradAcc = acc;
                                }

                                orbY = drawSmoothCurve(headX, 0.0, 1.0);
                                ctx.strokeStyle = _cachedGrad;
                                ctx.lineWidth = 2.0 + hover * 0.4;
                                ctx.lineCap = "round";
                                ctx.stroke();

                                // Шлейф из 3 кинетических микро-искр позади головки
                                if (energy > 0.1) {
                                    for (let k = 1; k <= 3; k++) {
                                        let tx = headX - k * 6.5;
                                        if (tx > 2) {
                                            let ty = sampleY(tx, 0.0, 1.0);
                                            ctx.beginPath();
                                            ctx.arc(tx, ty, 1.5 - k * 0.3, 0, Math.PI * 2);
                                            ctx.fillStyle = Qt.rgba(1, 1, 1, (0.55 - k * 0.14) * energy);
                                            ctx.fill();
                                        }
                                    }
                                }
                            } else {
                                orbY = sampleY(headX, 0.0, 1.0);
                            }
                            let pulse = 0.5 + 0.5 * Math.sin(waveContainer.flowPhase * 0.8);
                            let orbR = 3.4 + hover * 1.6 + (pulse * 0.9 * energy);

                            // Мягкое внешнее гало
                            ctx.beginPath();
                            ctx.arc(headX, orbY, orbR + 3.0, 0, Math.PI * 2);
                            ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.16 + hover * 0.14);
                            ctx.fill();

                            // Корпус кольца
                            ctx.beginPath();
                            ctx.arc(headX, orbY, orbR, 0, Math.PI * 2);
                            ctx.fillStyle = Theme.bgElevated;
                            ctx.fill();
                            ctx.lineWidth = 1.6;
                            ctx.strokeStyle = acc;
                            ctx.stroke();

                            // Яркое ядро внутри кольца
                            ctx.beginPath();
                            ctx.arc(headX, orbY, 1.3 + hover * 0.4, 0, Math.PI * 2);
                            ctx.fillStyle = Theme.textPrimary;
                            ctx.fill();
                        }
                    }

                    // Тонкий вертикальный прицел при наведении мышью для точной перемотки (POMO)
                    Rectangle {
                        visible: waveMa.containsMouse && root.activeMode === "POMO" && root.timerTotal > 0
                        x: Math.max(0, Math.min(parent.width - 1, waveMa.mouseX))
                        y: 2
                        width: 1
                        height: parent.height - 4
                        color: Theme.accentPrimary
                        opacity: 0.45
                    }

                    MouseArea {
                        id: waveMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: root.activeMode === "POMO" ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onPositionChanged: (mouse) => {
                            waveCanvas.requestPaint();
                            if (pressed && root.activeMode === "POMO") {
                                root.scrubPomoRatio(mouse.x / Math.max(1, width));
                            }
                        }
                        onPressed: (mouse) => {
                            if (root.activeMode === "POMO") {
                                root.scrubPomoRatio(mouse.x / Math.max(1, width));
                            }
                        }
                        onExited: waveCanvas.requestPaint()
                    }
                }

                Text {
                    Layout.preferredWidth: 28
                    horizontalAlignment: Text.AlignRight
                    text: root.activeMode === "POMO"
                          ? root.fmtMMSS(root.timerTotal)
                          : (root.activeMode === "BREATH" ? (root.breathSecLeft + "s") : "1:00")
                    font.family: Theme.fontMono; font.pixelSize: 8
                    color: Theme.textSecondary
                }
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
            Rectangle {
                id: drawerContainer
                Layout.fillWidth: true
                Layout.preferredHeight: root.activeDrawer !== "" ? 52 : 0
                visible: root.activeDrawer !== ""
                enabled: root.activeDrawer !== ""
                opacity: root.activeDrawer !== "" ? 1.0 : 0.0
                radius: 8
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary
                clip: true

                Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                Connections {
                    target: root
                    function onActiveDrawerChanged() {
                        if (root.activeDrawer !== "tasks") todoInput.focus = false;
                        if (root.activeDrawer !== "notes") scratchEdit.focus = false;
                        if (root.activeDrawer === "") root.hasActiveInput = false;
                    }
                }

                // --- 1. Todo список ---
                ColumnLayout {
                    visible: root.activeDrawer === "tasks"
                    enabled: root.activeDrawer === "tasks"
                    anchors.fill: parent
                    anchors.margins: 5
                    spacing: 4

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 19
                        radius: 5
                        color: Theme.bgCard
                        border.width: 1
                        border.color: todoInput.activeFocus ? Theme.accentPrimary : Theme.borderDefault
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6; anchors.rightMargin: 4
                            spacing: 4

                            TextInput {
                                id: todoInput
                                Layout.fillWidth: true
                                font.family: Theme.fontMono; font.pixelSize: 8
                                color: Theme.textPrimary
                                selectionColor: Theme.accentPrimary
                                selectedTextColor: Theme.bgBase
                                clip: true
                                enabled: root.activeDrawer === "tasks"
                                onVisibleChanged: if (!visible) focus = false
                                onActiveFocusChanged: root.hasActiveInput = activeFocus
                                Keys.onReturnPressed: {
                                    root.addTodo(text);
                                    text = "";
                                }
                                Keys.onEscapePressed: focus = false

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: todoInput.text.length === 0
                                    text: "+ Add task (Enter to add, LMB done, RMB del)..."
                                    font.family: Theme.fontMono; font.pixelSize: 7
                                    color: Theme.textSecondary
                                }
                            }

                            Text {
                                visible: todoInput.text.length > 0
                                text: "×"
                                font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                color: clearInputHover.hovered ? "#F43F5E" : Theme.textSecondary
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                                HoverHandler { id: clearInputHover }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: todoInput.text = ""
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
                                color: todoChipHover.hovered ? Qt.alpha(model.done ? "#22C55E" : Theme.accentPrimary, 0.12) : Theme.bgCard
                                border.width: 1
                                border.color: model.done ? "#22C55E" : (todoChipHover.hovered ? Theme.accentPrimary : Theme.borderDefault)
                                scale: todoChipMa.pressed ? 0.94 : 1.0

                                Behavior on color { ColorAnimation { duration: root.animFast } }
                                Behavior on border.color { ColorAnimation { duration: root.animFast } }
                                Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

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

                                HoverHandler { id: todoChipHover }
                                MouseArea {
                                    id: todoChipMa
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
                            color: moreHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgCard
                            border.width: 1
                            border.color: Theme.accentPrimary
                            scale: moreMa.pressed ? 0.92 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                            Text {
                                id: moreTxt
                                anchors.centerIn: parent
                                text: "+" + (root.todoList.length - 3)
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: Theme.accentPrimary
                            }

                            HoverHandler { id: moreHover }
                            MouseArea {
                                id: moreMa
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.clearDoneTodos()
                            }
                        }
                    }
                }

                // --- 2. Scratchpad (текст задаётся императивно, курсор никогда не прыгает) ---
                Rectangle {
                    visible: root.activeDrawer === "notes"
                    enabled: root.activeDrawer === "notes"
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: 5
                    color: Theme.bgCard
                    border.width: 1
                    border.color: scratchEdit.activeFocus ? Theme.accentPrimary : Theme.borderDefault
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }

                    TextEdit {
                        id: scratchEdit
                        anchors.fill: parent
                        anchors.margins: 4
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textPrimary
                        selectionColor: Theme.accentPrimary
                        selectedTextColor: Theme.bgBase
                        wrapMode: TextEdit.Wrap
                        clip: true

                        enabled: root.activeDrawer === "notes"
                        onVisibleChanged: if (!visible) focus = false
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
