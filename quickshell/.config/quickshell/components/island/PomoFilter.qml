import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property bool expanded: false
    property string filterId: "pomo"
    property string icon: "󰔟"
    property string label: "FOCUS"
    signal requestCollapse()

    // Подвкладки: "timer" | "time" | "tasks" | "health"
    property string subTab: "timer"

    // --- 1. Таймер с пресетами (1m, 5m, 15m, 30m, 25m) ---
    property int timerDuration: 1500
    property int timerLeft: 1500
    property bool timerRunning: false

    // --- 2. Секундомер с кругами (Laps) ---
    property int swDeciseconds: 0
    property bool swRunning: false
    property var swLaps: []

    // --- 3. Box Breathing 4-4-4-4 ---
    property bool breathRunning: false
    property int breathTick: 0 // 0..15 (по 4 сек на фазу)
    readonly property int breathPhase: Math.floor(breathTick / 4) // 0: Inhale, 1: Hold, 2: Exhale, 3: Hold
    readonly property int breathSecLeft: 4 - (breathTick % 4)
    readonly property string breathLabel: breathPhase === 0 ? "INHALE" : (breathPhase === 1 ? "HOLD" : (breathPhase === 2 ? "EXHALE" : "HOLD"))

    // --- 4. Мировые часы + Календарь + Дедлайн ---
    property string tzTashkent: "--:--"
    property string tzSeoul: "--:--"
    property string tzUtc: "--:--"
    property string nextCalEvent: "NO UPCOMING EVENTS"
    property string deadlineTitle: "KAIST / TARGET"
    property string deadlineDate: "2027-10-01"
    property int deadlineDays: 0

    // --- 5. Блокнот и Todo ---
    property string scratchNote: ""
    property var todoItems: []

    // --- 6. Трекер воды и 20-20-20 для глаз ---
    property int waterMl: 0
    property int waterGoalMl: 2000
    property bool eye20Running: false
    property int eye20Left: 1200 // 20 минут = 1200 сек

    readonly property string storePath: Quickshell.env("HOME") + "/.cache/devx-prod.json"

    function fmtMMSS(sec) {
        let s = Math.max(0, Math.floor(sec));
        let m = Math.floor(s / 60);
        let r = s % 60;
        return (m < 10 ? "0" + m : "" + m) + ":" + (r < 10 ? "0" + r : "" + r);
    }

    function fmtStopwatch(ds) {
        let totalSec = Math.floor(ds / 10);
        let d = ds % 10;
        let m = Math.floor(totalSec / 60);
        let s = totalSec % 60;
        return (m < 10 ? "0" + m : "" + m) + ":" + (s < 10 ? "0" + s : "" + s) + "." + d;
    }

    function setPresetMinutes(mins) {
        root.timerRunning = false;
        root.timerDuration = mins * 60;
        root.timerLeft = mins * 60;
    }

    function addLap() {
        let list = root.swLaps.slice(0, 4);
        list.unshift("#" + (root.swLaps.length + 1) + "  " + fmtStopwatch(root.swDeciseconds));
        root.swLaps = list;
    }

    function calcDeadlineDays() {
        let target = Date.parse(root.deadlineDate + "T00:00:00");
        if (isNaN(target)) {
            root.deadlineDays = 0;
            return;
        }
        let diff = Math.ceil((target - Date.now()) / 86400000);
        root.deadlineDays = Math.max(0, diff);
    }

    function saveState() {
        let payload = JSON.stringify({
            scratchNote: root.scratchNote,
            todoItems: root.todoItems,
            waterMl: root.waterMl,
            waterDate: Qt.formatDate(new Date(), "yyyy-MM-dd"),
            deadlineTitle: root.deadlineTitle,
            deadlineDate: root.deadlineDate
        });
        Quickshell.execDetached(["python3", "-c",
            "import sys, os; p = os.path.expanduser('~/.cache/devx-prod.json'); open(p, 'w').write(sys.argv[1])",
            payload
        ]);
    }

    function addTodo(txt) {
        let clean = (txt || "").trim();
        if (!clean) return;
        let list = root.todoItems.slice();
        list.push({ text: clean, done: false });
        root.todoItems = list;
        saveState();
    }

    function toggleTodo(idx) {
        let list = root.todoItems.slice();
        if (idx >= 0 && idx < list.length) {
            list[idx] = { text: list[idx].text, done: !list[idx].done };
            root.todoItems = list;
            saveState();
        }
    }

    function removeTodo(idx) {
        let list = root.todoItems.slice();
        if (idx >= 0 && idx < list.length) {
            list.splice(idx, 1);
            root.todoItems = list;
            saveState();
        }
    }

    function onMiddleAction() {
        root.timerRunning = !root.timerRunning;
    }

    // Загрузка сохранённых заметок, задач, воды и дедлайна
    Process {
        id: loadProdProc
        command: ["sh", "-c", "cat '$1' 2>/dev/null || echo '{}'", "sh", Quickshell.env("HOME") + "/.cache/devx-prod.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    if (d.scratchNote !== undefined) root.scratchNote = d.scratchNote;
                    if (Array.isArray(d.todoItems)) root.todoItems = d.todoItems;
                    let today = Qt.formatDate(new Date(), "yyyy-MM-dd");
                    if (d.waterDate === today && d.waterMl !== undefined) root.waterMl = Number(d.waterMl);
                    if (d.deadlineTitle) root.deadlineTitle = d.deadlineTitle;
                    if (d.deadlineDate) root.deadlineDate = d.deadlineDate;
                } catch (e) {}
                root.calcDeadlineDays();
            }
        }
    }

    // Обновление мировых часов и ближайшего события календаря (khal / .ics)
    Process {
        id: worldCalProc
        command: ["sh", "-c",
            "TAS=$(TZ=Asia/Tashkent date +%H:%M); " +
            "SEL=$(TZ=Asia/Seoul date +%H:%M); " +
            "UTC=$(TZ=UTC date +%H:%M); " +
            "EV=\"NO UPCOMING EVENTS\"; " +
            "if command -v khal >/dev/null 2>&1; then " +
            "  K=$(khal list now 7d --format \"{start-time} {title}\" 2>/dev/null | grep -v \":$\" | head -n1 | cut -c1-34); " +
            "  [ -n \"$K\" ] && EV=\"$K\"; " +
            "fi; " +
            "printf \"%s|%s|%s|%s\\n\" \"$TAS\" \"$SEL\" \"$UTC\" \"$EV\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = text.trim().split("|");
                if (p.length >= 4) {
                    root.tzTashkent = p[0];
                    root.tzSeoul = p[1];
                    root.tzUtc = p[2];
                    root.nextCalEvent = p[3];
                }
            }
        }
    }

    // Секундный тик: Таймер + Дыхание + Трекер глаз 20-20-20
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            if (root.timerRunning) {
                if (root.timerLeft > 0) {
                    root.timerLeft--;
                } else {
                    root.timerRunning = false;
                    root.timerLeft = root.timerDuration;
                    SystemState.showHwOsd("󰔟", "TIMER COMPLETE", "SESSION FINISHED", false);
                }
            }
            if (root.breathRunning) {
                root.breathTick = (root.breathTick + 1) % 16;
            }
            if (root.eye20Running) {
                if (root.eye20Left > 0) {
                    root.eye20Left--;
                } else {
                    root.eye20Left = 1200;
                    SystemState.showHwOsd("󰈈", "20-20-20 EYE BREAK", "LOOK 20 FT AWAY FOR 20 SEC", false);
                }
            }
        }
    }

    // Десятые доли секунды для секундомера
    Timer {
        interval: 100
        running: root.swRunning
        repeat: true
        onTriggered: root.swDeciseconds++
    }

    // Обновление мировых часов и календаря раз в минуту
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!worldCalProc.running) worldCalProc.running = true;
            root.calcDeadlineDays();
        }
    }

    Component.onCompleted: {
        loadProdProc.running = true;
    }

    // --- КОМПАКТНЫЙ ВИД ---
    property Component compactView: Item {
        RowLayout {
            anchors.centerIn: parent
            spacing: 7

            Text {
                text: root.swRunning ? "󰅐" : (root.breathRunning ? "󰌪" : "󰔟")
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: (root.timerRunning || root.swRunning || root.breathRunning) ? Theme.accentPrimary : Theme.textSecondary
            }

            Text {
                text: root.timerRunning
                      ? ("TIMER " + root.fmtMMSS(root.timerLeft))
                      : (root.swRunning
                         ? ("SW " + root.fmtStopwatch(root.swDeciseconds))
                         : (root.breathRunning
                            ? (root.breathLabel + " " + root.breathSecLeft + "s")
                            : (root.fmtMMSS(root.timerLeft) + " • " + root.waterMl + "ML")))
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Theme.textPrimary
            }
        }
    }

    // --- РАСКРЫТЫЙ ВИД (4 подвкладки, 9 инструментов) ---
    property Component expandedView: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 5

            // Переключатель 4 подвкладок
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: [
                        { id: "timer", lbl: "TIMER / BREATH" },
                        { id: "time",  lbl: "WORLD / CAL" },
                        { id: "tasks", lbl: "TODO / NOTE" },
                        { id: "health", lbl: "WATER / EYES" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 18
                        radius: 5
                        color: root.subTab === modelData.id ? Theme.accentPrimary : Theme.bgElevated
                        border.width: 1
                        border.color: root.subTab === modelData.id ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            anchors.centerIn: parent
                            text: modelData.lbl
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: root.subTab === modelData.id ? Theme.bgBase : Theme.textSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.subTab = modelData.id
                        }
                    }
                }
            }

            // ==========================================
            // ВКЛАДКА 1: Таймер (1/5/15/30m) + Секундомер + Box Breathing 4-4-4-4
            // ==========================================
            RowLayout {
                visible: root.subTab === "timer"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                // Левая карточка: Таймер с пресетами
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1; border.color: Theme.borderDefault

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 4

                        Text {
                            text: "COUNTDOWN"
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                            color: Theme.textSecondary
                        }

                        Text {
                            text: root.fmtMMSS(root.timerLeft)
                            font.family: Theme.fontMono; font.pixelSize: 18; font.bold: true
                            color: root.timerRunning ? Theme.accentPrimary : Theme.textPrimary
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            Repeater {
                                model: [1, 5, 15, 30]
                                delegate: Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 16; radius: 4
                                    color: Theme.bgCard; border.width: 1; border.color: Theme.borderDefault
                                    Text {
                                        anchors.centerIn: parent; text: modelData + "m"
                                        font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textPrimary
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.setPresetMinutes(modelData)
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 18; radius: 5
                                color: Theme.accentPrimary
                                Text {
                                    anchors.centerIn: parent
                                    text: root.timerRunning ? "PAUSE" : "START"
                                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.bgBase
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.timerRunning = !root.timerRunning
                                }
                            }
                            Rectangle {
                                Layout.preferredWidth: 36; Layout.preferredHeight: 18; radius: 5
                                color: Theme.bgCard; border.width: 1; border.color: Theme.borderDefault
                                Text {
                                    anchors.centerIn: parent; text: "RST"
                                    font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textSecondary
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.timerRunning = false; root.timerLeft = root.timerDuration; }
                                }
                            }
                        }
                    }
                }

                // Средняя карточка: Секундомер с кругами
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1; border.color: Theme.borderDefault

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 3

                        Text {
                            text: "STOPWATCH"
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                            color: Theme.textSecondary
                        }

                        Text {
                            text: root.fmtStopwatch(root.swDeciseconds)
                            font.family: Theme.fontMono; font.pixelSize: 15; font.bold: true
                            color: root.swRunning ? Theme.accentPrimary : Theme.textPrimary
                        }

                        Text {
                            text: root.swLaps.length > 0 ? root.swLaps.slice(0, 2).join(" | ") : "NO LAPS"
                            font.family: Theme.fontMono; font.pixelSize: 7
                            color: Theme.textSecondary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Item { Layout.fillHeight: true }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 18; radius: 5
                                color: root.swRunning ? "#F59E0B" : Theme.accentPrimary
                                Text {
                                    anchors.centerIn: parent
                                    text: root.swRunning ? "STOP" : "GO"
                                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.bgBase
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.swRunning = !root.swRunning
                                }
                            }
                            Rectangle {
                                Layout.preferredWidth: 32; Layout.preferredHeight: 18; radius: 5
                                color: Theme.bgCard; border.width: 1; border.color: Theme.borderDefault
                                Text {
                                    anchors.centerIn: parent
                                    text: root.swRunning ? "LAP" : "CLR"
                                    font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textPrimary
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.swRunning) root.addLap();
                                        else { root.swDeciseconds = 0; root.swLaps = []; }
                                    }
                                }
                            }
                        }
                    }
                }

                // Правая карточка: Box Breathing 4-4-4-4
                Rectangle {
                    Layout.preferredWidth: 112
                    Layout.fillHeight: true
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1; border.color: root.breathRunning ? Theme.accentPrimary : Theme.borderDefault

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 3

                        Text {
                            text: "BOX 4-4-4-4"
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                            color: Theme.textSecondary
                            Layout.alignment: Qt.AlignHCenter
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Rectangle {
                                anchors.centerIn: parent
                                width: !root.breathRunning ? 34 : (root.breathPhase === 0 ? 44 : (root.breathPhase === 1 ? 44 : (root.breathPhase === 2 ? 26 : 26)))
                                height: width
                                radius: width / 2
                                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.25)
                                border.width: 2
                                border.color: Theme.accentPrimary
                                Behavior on width { NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }

                                Text {
                                    anchors.centerIn: parent
                                    text: root.breathRunning ? (root.breathSecLeft + "s") : "4s"
                                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                    color: Theme.textPrimary
                                }
                            }
                        }

                        Text {
                            text: root.breathRunning ? root.breathLabel : "READY"
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                            color: Theme.accentPrimary
                            Layout.alignment: Qt.AlignHCenter
                        }

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 18; radius: 5
                            color: root.breathRunning ? "#F43F5E" : Theme.bgCard
                            border.width: 1; border.color: Theme.accentPrimary
                            Text {
                                anchors.centerIn: parent
                                text: root.breathRunning ? "STOP" : "BREATHE"
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: root.breathRunning ? "#FFFFFF" : Theme.accentPrimary
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.breathTick = 0;
                                    root.breathRunning = !root.breathRunning;
                                }
                            }
                        }
                    }
                }
            }

            // ==========================================
            // ВКЛАДКА 2: Мировые часы + Календарь + Дедлайн
            // ==========================================
            ColumnLayout {
                visible: root.subTab === "time"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 5

                // Мировые часы (3 города)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: [
                            { city: "TASHKENT (UTC+5)", time: root.tzTashkent },
                            { city: "SEOUL (UTC+9)",    time: root.tzSeoul },
                            { city: "LONDON / UTC",     time: root.tzUtc }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 38; radius: 7
                            color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                            Column {
                                anchors.centerIn: parent; spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.city
                                    font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textSecondary
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.time
                                    font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true; color: Theme.textPrimary
                                }
                            }
                        }
                    }
                }

                // Ближайшее событие из календаря + Счётчик дней до дедлайна
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 7
                        color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 7; spacing: 2
                            Text {
                                text: "󰃭 NEXT CALENDAR EVENT"
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.accentPrimary
                            }
                            Text {
                                text: root.nextCalEvent
                                font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: Theme.textPrimary
                                elide: Text.ElideRight; Layout.fillWidth: true
                            }
                            Text {
                                text: "SOURCE: KHAL / .ICS"
                                font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 135; Layout.fillHeight: true; radius: 7
                        color: Theme.bgElevated; border.width: 1; border.color: Theme.accentPrimary
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 7; spacing: 1
                            Text {
                                text: "󰀠 " + root.deadlineTitle
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textSecondary
                                elide: Text.ElideRight; Layout.fillWidth: true
                            }
                            Text {
                                text: root.deadlineDays + " DAYS"
                                font.family: Theme.fontMono; font.pixelSize: 16; font.bold: true; color: Theme.accentPrimary
                            }
                            Text {
                                text: root.deadlineDate
                                font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                            }
                        }
                    }
                }
            }

            // ==========================================
            // ВКЛАДКА 3: Todo-список + Мини-блокнот (Scratch Note)
            // ==========================================
            RowLayout {
                visible: root.subTab === "tasks"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                // Левая колонка: Чек-лист задач
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 8
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 6; spacing: 4

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 5
                            color: Theme.bgBase; border.width: 1; border.color: Theme.borderDefault

                            TextInput {
                                id: todoInput
                                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textPrimary
                                clip: true
                                Keys.onReturnPressed: {
                                    root.addTodo(text);
                                    text = "";
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: todoInput.text.length === 0
                                    text: "+ Add task & Enter..."
                                    font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textSecondary
                                }
                            }
                        }

                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            clip: true; spacing: 3
                            model: root.todoItems
                            delegate: RowLayout {
                                width: ListView.view.width
                                spacing: 5
                                Text {
                                    text: modelData.done ? "󰱒" : "󰄱"
                                    font.family: Theme.fontMono; font.pixelSize: 11
                                    color: modelData.done ? Theme.accentPrimary : Theme.textSecondary
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleTodo(index)
                                    }
                                }
                                Text {
                                    text: modelData.text
                                    font.family: Theme.fontMono; font.pixelSize: 9
                                    font.strikeout: modelData.done
                                    color: modelData.done ? Theme.textSecondary : Theme.textPrimary
                                    elide: Text.ElideRight; Layout.fillWidth: true
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleTodo(index)
                                    }
                                }
                                Text {
                                    text: "✕"
                                    font.family: Theme.fontMono; font.pixelSize: 8; color: "#F87171"
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.removeTodo(index)
                                    }
                                }
                            }
                        }
                    }
                }

                // Правая колонка: Мини-блокнот (Scratch Note)
                Rectangle {
                    Layout.preferredWidth: 165; Layout.fillHeight: true; radius: 8
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 6; spacing: 3
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "󰎞 SCRATCH NOTE"
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.accentPrimary
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "SAVE"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textSecondary
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.scratchNote = noteEdit.text;
                                        root.saveState();
                                        SystemState.showHwOsd("󰎞", "NOTE SAVED", "CACHED TO DEVX-PROD", false);
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true; Layout.fillHeight: true; radius: 5
                            color: Theme.bgBase; border.width: 1; border.color: Theme.borderDefault
                            TextEdit {
                                id: noteEdit
                                anchors.fill: parent; anchors.margins: 5
                                font.family: Theme.fontMono; font.pixelSize: 9; color: Theme.textPrimary
                                wrapMode: TextEdit.Wrap
                                clip: true
                                text: root.scratchNote
                                onTextChanged: {
                                    if (root.scratchNote !== text) {
                                        root.scratchNote = text;
                                        noteSaveDebounce.restart();
                                    }
                                }
                            }
                            Timer {
                                id: noteSaveDebounce
                                interval: 800
                                onTriggered: root.saveState()
                            }
                        }
                    }
                }
            }

            // ==========================================
            // ВКЛАДКА 4: Трекер воды + Перерывы для глаз 20-20-20
            // ==========================================
            RowLayout {
                visible: root.subTab === "health"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                // Трекер воды
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 8
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 7; spacing: 4
                        Text {
                            text: "󰖌 WATER HYDRATION"
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#38BDF8"
                        }
                        Text {
                            text: root.waterMl + " / " + root.waterGoalMl + " ML"
                            font.family: Theme.fontMono; font.pixelSize: 14; font.bold: true; color: Theme.textPrimary
                        }
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 3; color: Theme.bgBase
                            Rectangle {
                                width: parent.width * Math.min(1, root.waterMl / root.waterGoalMl)
                                height: parent.height; radius: 3; color: "#38BDF8"
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 5
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 5; color: "#0284C7"
                                Text {
                                    anchors.centerIn: parent; text: "+250 ML"
                                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#FFFFFF"
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.waterMl += 250; root.saveState(); }
                                }
                            }
                            Rectangle {
                                Layout.preferredWidth: 44; Layout.preferredHeight: 20; radius: 5
                                color: Theme.bgCard; border.width: 1; border.color: Theme.borderDefault
                                Text {
                                    anchors.centerIn: parent; text: "RESET"
                                    font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textSecondary
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.waterMl = 0; root.saveState(); }
                                }
                            }
                        }
                    }
                }

                // Трекер глаз 20-20-20
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 8
                    color: Theme.bgElevated; border.width: 1
                    border.color: root.eye20Running ? Theme.accentPrimary : Theme.borderDefault

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 7; spacing: 4
                        Text {
                            text: "󰈈 EYE CARE 20-20-20"
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.accentPrimary
                        }
                        Text {
                            text: root.fmtMMSS(root.eye20Left)
                            font.family: Theme.fontMono; font.pixelSize: 15; font.bold: true; color: Theme.textPrimary
                        }
                        Text {
                            text: "EVERY 20M LOOK 20FT FOR 20S"
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                        }
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 5
                            color: root.eye20Running ? "#F43F5E" : Theme.accentPrimary
                            Text {
                                anchors.centerIn: parent
                                text: root.eye20Running ? "STOP GUARD" : "START 20-20-20"
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: root.eye20Running ? "#FFFFFF" : Theme.bgBase
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.eye20Running = !root.eye20Running;
                                    if (root.eye20Running) root.eye20Left = 1200;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
