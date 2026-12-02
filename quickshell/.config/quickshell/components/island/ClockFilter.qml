import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "clock"
    property string icon: sunPhase.icon
    property string label: "CLOCK"
    property date now: new Date()
    property bool expanded: false
    signal requestCollapse()
    signal requestSwitchFilter(string targetId)
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs)

    // --- Динамическая высота: 118 базовый -> 168 с мировыми часами / будильником ---
    property string activeDrawer: "" // "", "world", "alarm"
    readonly property real expandedHeight: activeDrawer !== "" ? 168 : 118

    // --- Защита от гонки чтения кэша экранного времени ---
    property bool cacheLoaded: false
    property string savedDateStr: ""
    property int screenTimeSec: 0
    property bool hourlyChime: false
    property int _lastChimeHour: -1

    // --- Быстрый будильник (обратный отсчёт в секундах) ---
    property int alarmLeftSec: 0
    property bool alarmActive: false

    // --- Фаза суток (без неиспользуемых переменных) ---
    readonly property var sunPhase: {
        let h = now.getHours();
        if (h >= 5 && h < 8)   return { name: "DAWN",   icon: "󰖜", color: "#F59E0B" };
        if (h >= 8 && h < 17)  return { name: "DAY",    icon: "󰖙", color: Theme.accentPrimary };
        if (h >= 17 && h < 20) return { name: "GOLDEN", icon: "󰖛", color: "#FB923C" };
        return                        { name: "NIGHT",  icon: "󰖔", color: "#93C5FD" };
    }

    readonly property int weekNumber: {
        let d = new Date(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()));
        let dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        let yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }

    readonly property int dayOfYear: {
        let start = new Date(now.getFullYear(), 0, 0);
        let diff = now - start;
        return Math.floor(diff / 86400000);
    }

    function pad2(n) {
        return n < 10 ? ("0" + n) : String(n);
    }

    function todayKey(d) {
        return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate());
    }

    function fmtScreenTime(sec) {
        let h = Math.floor(sec / 3600);
        let m = Math.floor((sec % 3600) / 60);
        return h + "h " + pad2(m) + "m";
    }

    function tzTime(offsetHours) {
        let utcMs = now.getTime() + (now.getTimezoneOffset() * 60000);
        let target = new Date(utcMs + offsetHours * 3600000);
        return pad2(target.getHours()) + ":" + pad2(target.getMinutes());
    }

    function onMiddleAction() {
        let stamp = Qt.formatDateTime(now, "yyyy-MM-dd HH:mm:ss");
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", stamp]);
        root.requestBurst("󰆏", "TIME COPIED", "#22C55E", 2500);
    }

    function startQuickAlarm(minutes) {
        alarmLeftSec = minutes * 60;
        alarmActive = true;
        root.requestBurst("󰀠", "ALARM +" + minutes + "M", "#F59E0B", 2800);
    }

    // Тик каждую секунду от внешнего `now` (строго после загрузки кэша)
    onNowChanged: {
        if (root.cacheLoaded) {
            let tk = todayKey(now);
            if (root.savedDateStr !== tk) {
                root.savedDateStr = tk;
                root.screenTimeSec = 1;
            } else {
                root.screenTimeSec += 1;
            }
            if (root.screenTimeSec % 30 === 0 && !saveCacheProc.running) {
                saveCacheProc.dateStr = root.savedDateStr;
                saveCacheProc.secVal = root.screenTimeSec;
                saveCacheProc.running = true;
            }
        }

        // Почасовой сигнал
        if (root.hourlyChime && now.getMinutes() === 0 && now.getSeconds() === 0 && root._lastChimeHour !== now.getHours()) {
            root._lastChimeHour = now.getHours();
            root.requestBurst("󰂚", pad2(now.getHours()) + ":00 CHIME", Theme.accentPrimary, 3500);
        }

        // Быстрый будильник
        if (root.alarmActive) {
            if (root.alarmLeftSec > 1) {
                root.alarmLeftSec -= 1;
            } else {
                root.alarmActive = false;
                root.alarmLeftSec = 0;
                root.requestBurst("󰀠", "ALARM DONE!", "#F43F5E", 5000);
            }
        }
    }

    // =========================================================================
    // ЧТЕНИЕ И СОХРАНЕНИЕ КЭША (~/.cache/devx-clock.json)
    // =========================================================================
    Process {
        id: loadCacheProc
        running: true
        command: ["python3", "-c",
            "import os, json\n" +
            "p = os.path.expanduser('~/.cache/devx-clock.json')\n" +
            "if os.path.isfile(p):\n" +
            "    try:\n" +
            "        print(open(p).read())\n" +
            "    except Exception:\n" +
            "        print('{}')\n" +
            "else:\n" +
            "    print('{}')\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    let tk = root.todayKey(new Date());
                    if (d.date === tk && typeof d.screenSec === "number") {
                        root.savedDateStr = d.date;
                        root.screenTimeSec = Math.max(0, Math.floor(d.screenSec));
                    } else {
                        root.savedDateStr = tk;
                        root.screenTimeSec = 0;
                    }
                } catch (e) {
                    root.savedDateStr = root.todayKey(new Date());
                    root.screenTimeSec = 0;
                }
                root.cacheLoaded = true;
            }
        }
    }

    Process {
        id: saveCacheProc
        property string dateStr: ""
        property int secVal: 0
        command: ["python3", "-c",
            "import sys, os, json\n" +
            "p = os.path.expanduser('~/.cache/devx-clock.json')\n" +
            "os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
            "open(p, 'w').write(json.dumps({'date': sys.argv[1], 'screenSec': int(sys.argv[2])}))\n",
            saveCacheProc.dateStr, String(saveCacheProc.secVal)
        ]
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (ВРЕМЯ + ДАТА + ИНДИКАТОР БУДИЛЬНИКА)
    // =========================================================================
    property Component compactView: Row {
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(root.now, "HH:mm:ss")
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: Theme.textPrimary
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(root.now, "ddd, dd MMM").toUpperCase()
            font.family: Theme.fontMono
            font.pixelSize: 9
            color: Theme.textSecondary
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.alarmActive
            height: 14
            width: cmpAlmTxt.implicitWidth + 6
            radius: 4
            color: Qt.rgba(0.96, 0.62, 0.04, 0.22)
            border.width: 1
            border.color: "#F59E0B"

            Text {
                id: cmpAlmTxt
                anchors.centerIn: parent
                text: "󰀠 " + Math.ceil(root.alarmLeftSec / 60) + "m"
                font.family: Theme.fontMono
                font.pixelSize: 7
                font.bold: true
                color: "#FCD34D"
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (АНАЛОГОВЫЙ ЦИФЕРБЛАТ + ЦИФРОВЫЕ ЧАСЫ + SCREEN TIME + МИР)
    // =========================================================================
    property Component expandedView: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 5

            // =================================================================
            // РЯД 1: АНАЛОГОВЫЙ CANVAS-ЦИФЕРБЛАТ + ЦИФРОВЫЕ ЧАСЫ + ФАЗА ДНЯ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // Аналоговый циферблат на Canvas
                Canvas {
                    id: analogClockCanvas
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    property int secTick: root.now.getSeconds()
                    onSecTickChanged: if (visible) requestPaint()
                    onVisibleChanged: if (visible) requestPaint()

                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        let cx = width / 2;
                        let cy = height / 2;
                        let r = Math.min(cx, cy) - 2;

                        ctx.fillStyle = Theme.bgElevated;
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.fill();

                        ctx.strokeStyle = Theme.borderActive;
                        ctx.lineWidth = 1.2;
                        ctx.stroke();

                        // 12 часовых меток
                        for (let i = 0; i < 12; i++) {
                            let ang = (i * Math.PI) / 6;
                            let inner = (i % 3 === 0) ? r - 4 : r - 2.5;
                            ctx.strokeStyle = (i % 3 === 0) ? Theme.accentPrimary : Theme.textSecondary;
                            ctx.lineWidth = (i % 3 === 0) ? 1.4 : 0.8;
                            ctx.beginPath();
                            ctx.moveTo(cx + Math.sin(ang) * inner, cy - Math.cos(ang) * inner);
                            ctx.lineTo(cx + Math.sin(ang) * (r - 1), cy - Math.cos(ang) * (r - 1));
                            ctx.stroke();
                        }

                        let h = root.now.getHours() % 12;
                        let m = root.now.getMinutes();
                        let s = root.now.getSeconds();

                        // Часовая стрелка
                        let hAng = ((h + m / 60) * Math.PI) / 6;
                        ctx.strokeStyle = Theme.textPrimary;
                        ctx.lineWidth = 2;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.moveTo(cx, cy);
                        ctx.lineTo(cx + Math.sin(hAng) * (r * 0.52), cy - Math.cos(hAng) * (r * 0.52));
                        ctx.stroke();

                        // Минутная стрелка
                        let mAng = ((m + s / 60) * Math.PI) / 30;
                        ctx.strokeStyle = Theme.accentPrimary;
                        ctx.lineWidth = 1.5;
                        ctx.beginPath();
                        ctx.moveTo(cx, cy);
                        ctx.lineTo(cx + Math.sin(mAng) * (r * 0.76), cy - Math.cos(mAng) * (r * 0.76));
                        ctx.stroke();

                        // Секундная стрелка
                        let sAng = (s * Math.PI) / 30;
                        ctx.strokeStyle = "#F43F5E";
                        ctx.lineWidth = 0.9;
                        ctx.beginPath();
                        ctx.moveTo(cx, cy);
                        ctx.lineTo(cx + Math.sin(sAng) * (r * 0.84), cy - Math.cos(sAng) * (r * 0.84));
                        ctx.stroke();

                        ctx.fillStyle = Theme.accentPrimary;
                        ctx.beginPath();
                        ctx.arc(cx, cy, 1.8, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }

                // Крупные цифровые часы и дата
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    RowLayout {
                        spacing: 6
                        Text {
                            text: Qt.formatDateTime(root.now, "HH:mm:ss")
                            font.family: Theme.fontMono
                            font.pixelSize: 18
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        Rectangle {
                            height: 15
                            width: phaseLbl.implicitWidth + 8
                            radius: 4
                            color: Qt.rgba(root.sunPhase.color.r, root.sunPhase.color.g, root.sunPhase.color.b, 0.18)
                            border.width: 1
                            border.color: root.sunPhase.color

                            Text {
                                id: phaseLbl
                                anchors.centerIn: parent
                                text: root.sunPhase.icon + " " + root.sunPhase.name
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: root.sunPhase.color
                            }
                        }
                    }

                    Text {
                        text: Qt.formatDateTime(root.now, "dddd, dd MMMM yyyy").toUpperCase() + " • W" + root.weekNumber + " (D" + root.dayOfYear + ")"
                        font.family: Theme.fontMono
                        font.pixelSize: 7
                        color: Theme.textSecondary
                    }
                }

                // Кнопка быстрого перехода в Pomodoro
                Rectangle {
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 38
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.accentPrimary

                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰔟"; font.family: Theme.fontMono; font.pixelSize: 12; color: Theme.accentPrimary }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "POMO"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.requestSwitchFilter("pomo")
                    }
                }
            }

            // =================================================================
            // РЯД 2: ЭКРАННОЕ ВРЕМЯ ЗА ДЕНЬ + ЧАСОВОЙ СИГНАЛ + WORLD / ALARM
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                // Screen Time Today
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    radius: 5
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        anchors.centerIn: parent
                        text: "󰍹 TODAY: " + root.fmtScreenTime(root.screenTimeSec)
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: Theme.accentPrimary
                    }
                }

                // Почасовой сигнал (Chime)
                Rectangle {
                    Layout.preferredWidth: 58
                    Layout.preferredHeight: 20
                    radius: 5
                    color: root.hourlyChime ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: root.hourlyChime ? Theme.accentPrimary : Theme.borderDefault

                    Text {
                        anchors.centerIn: parent
                        text: root.hourlyChime ? "󰂚 CHIME" : "󰂛 MUTE"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.hourlyChime ? Theme.bgBase : Theme.textSecondary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.hourlyChime = !root.hourlyChime
                    }
                }

                // Кнопка мировых поясов
                Rectangle {
                    Layout.preferredWidth: 52
                    Layout.preferredHeight: 20
                    radius: 5
                    color: root.activeDrawer === "world" ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        anchors.centerIn: parent
                        text: "󰖈 WORLD"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.activeDrawer === "world" ? Theme.bgBase : Theme.textPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "world" ? "" : "world")
                    }
                }

                // Кнопка быстрого будильника
                Rectangle {
                    Layout.preferredWidth: 54
                    Layout.preferredHeight: 20
                    radius: 5
                    color: root.activeDrawer === "alarm" ? Theme.accentPrimary : (root.alarmActive ? "#F59E0B" : Theme.bgElevated)
                    border.width: 1
                    border.color: root.alarmActive ? "#FBBF24" : Theme.borderDefault

                    Text {
                        anchors.centerIn: parent
                        text: root.alarmActive ? ("󰀠 " + Math.ceil(root.alarmLeftSec / 60) + "m") : "󰀠 ALARM"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: (root.activeDrawer === "alarm" || root.alarmActive) ? Theme.bgBase : Theme.textPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "alarm" ? "" : "alarm")
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНЫЕ ПАНЕЛИ: МИРОВЫЕ ПОЯСА ИЛИ БЫСТРЫЙ БУДИЛЬНИК
            // =================================================================
            Rectangle {
                visible: root.activeDrawer !== ""
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary

                // 1. Мировые часовые пояса
                RowLayout {
                    visible: root.activeDrawer === "world"
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 6

                    Repeater {
                        model: [
                            { city: "TASHKENT", off: 5 },
                            { city: "SEOUL",    off: 9 },
                            { city: "UTC",      off: 0 },
                            { city: "LONDON",   off: 0 }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 5
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.city; font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.tzTime(modelData.off); font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; color: Theme.accentPrimary }
                            }
                        }
                    }
                }

                // 2. Быстрый будильник (+15m / +30m / +60m / STOP)
                RowLayout {
                    visible: root.activeDrawer === "alarm"
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 6

                    Text {
                        text: root.alarmActive ? ("LEFT: " + Math.floor(root.alarmLeftSec / 60) + ":" + root.pad2(root.alarmLeftSec % 60)) : "QUICK ALARM:"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: root.alarmActive ? "#FCD34D" : Theme.textPrimary
                    }

                    Repeater {
                        model: [15, 30, 60]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            radius: 5
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.accentPrimary
                            Text {
                                anchors.centerIn: parent
                                text: "+" + modelData + "m"
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.accentPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.startQuickAlarm(modelData)
                            }
                        }
                    }

                    Rectangle {
                        visible: root.alarmActive
                        Layout.preferredWidth: 46
                        Layout.preferredHeight: 24
                        radius: 5
                        color: "#F43F5E"
                        Text { anchors.centerIn: parent; text: "STOP"; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#FFFFFF" }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { root.alarmActive = false; root.alarmLeftSec = 0; }
                        }
                    }
                }
            }
        }
    }
}