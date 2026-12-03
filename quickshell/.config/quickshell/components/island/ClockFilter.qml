import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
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
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Состояние UI ---
    property string activeDrawer: "" // "", "world", "alarm"
    readonly property real expandedHeight: activeDrawer !== "" ? 168 : 118

    // --- Режимы циферблата (0: ANALOG, 1: BINARY BCD, 2: RADIAL, 3: GLYPH) ---
    property int clockFaceMode: 0
    readonly property var clockFaceNames: ["ANALOG", "MATRIX BCD", "RADIAL ARC", "GLYPH RING"]

    function cycleClockFace(step) {
        let len = clockFaceNames.length;
        clockFaceMode = (clockFaceMode + step + len) % len;
        saveCacheNow();
        root.requestBurst("󰥔", "FACE: " + clockFaceNames[clockFaceMode], Theme.accentPrimary, 1800, "");
    }

    // Сброс открытого дровера при сворачивании острова
    onExpandedChanged: {
        if (!expanded && activeDrawer !== "") {
            activeDrawer = "";
        }
    }

    // --- Кэшированные дискретные ключи (обновляются только при смене минуты/часа/дня) ---
    readonly property int currentHour: now.getHours()
    readonly property int currentMinuteKey: currentHour * 60 + now.getMinutes()
    readonly property string currentDayKey: {
        let m = now.getMonth() + 1;
        let d = now.getDate();
        return now.getFullYear() + "-" + (m < 10 ? "0" + m : m) + "-" + (d < 10 ? "0" + d : d);
    }

    // Кэшированные строки дат (пересчитываются 1 раз в сутки, а не каждую секунду)
    readonly property string compactDateStr: {
        let _d = root.currentDayKey;
        return Qt.formatDateTime(root.now, "ddd, dd MMM").toUpperCase();
    }
    readonly property string fullDateStr: {
        let _d = root.currentDayKey;
        return Qt.formatDateTime(root.now, "dddd, dd MMMM yyyy").toUpperCase();
    }

    // --- Экранное время и настройки ---
    property bool cacheLoaded: false
    property string savedDateStr: ""
    property int screenTimeSec: 0
    property bool hourlyChime: false
    property int _lastChimeHour: -1

    // --- Будильник на основе timestamp (не отстаёт при нагрузке/сне) ---
    property double alarmEndMs: 0
    property int alarmLeftSec: 0
    readonly property bool alarmActive: alarmEndMs > 0

    // --- Фаза суток (пересчитывается 1 раз в час) ---
    readonly property var sunPhase: {
        let h = root.currentHour;
        if (h >= 5 && h < 8)   return { name: "DAWN",   icon: "󰖜", color: "#F59E0B" };
        if (h >= 8 && h < 17)  return { name: "DAY",    icon: "󰖙", color: Theme.accentPrimary };
        if (h >= 17 && h < 20) return { name: "GOLDEN", icon: "󰖛", color: "#FB923C" };
        return                        { name: "NIGHT",  icon: "󰖔", color: "#93C5FD" };
    }

    // --- Номер недели и дня года (пересчитываются 1 раз в сутки) ---
    readonly property var calendarMeta: {
        let _trigger = root.currentDayKey;
        let d = new Date(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()));
        let dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        let yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        let week = Math.ceil((((d - yearStart) / 86400000) + 1) / 7);

        let startOfYear = new Date(now.getFullYear(), 0, 0);
        let doy = Math.floor((now - startOfYear) / 86400000);
        return { week: week, doy: doy };
    }

    // --- Кэшированные форматы для IANA таймзон (обновляются раз в минуту только при открытом WORLD) ---
    readonly property var worldZones: [
        { city: "TASHKENT", fmt: new Intl.DateTimeFormat("en-GB", { timeZone: "Asia/Tashkent", hour: "2-digit", minute: "2-digit", hour12: false }) },
        { city: "SEOUL",    fmt: new Intl.DateTimeFormat("en-GB", { timeZone: "Asia/Seoul",    hour: "2-digit", minute: "2-digit", hour12: false }) },
        { city: "UTC",      fmt: new Intl.DateTimeFormat("en-GB", { timeZone: "UTC",           hour: "2-digit", minute: "2-digit", hour12: false }) },
        { city: "LONDON",   fmt: new Intl.DateTimeFormat("en-GB", { timeZone: "Europe/London", hour: "2-digit", minute: "2-digit", hour12: false }) }
    ]

    function pad2(n) {
        return n < 10 ? ("0" + n) : String(n);
    }

    function fmtScreenTime(sec) {
        let h = Math.floor(sec / 3600);
        let m = Math.floor((sec % 3600) / 60);
        return h + "h " + pad2(m) + "m";
    }

    function saveCacheNow() {
        if (!root.cacheLoaded) return;
        let payload = JSON.stringify({
            date: root.savedDateStr,
            screenSec: root.screenTimeSec,
            chime: root.hourlyChime,
            faceMode: root.clockFaceMode
        });
        cacheFile.setText(payload);
    }

    function onMiddleAction() {
        let stamp = Qt.formatDateTime(now, "yyyy-MM-dd HH:mm:ss");
        Quickshell.execDetached(["wl-copy", stamp]);
        root.requestBurst("󰆏", "TIME COPIED", "#22C55E", 2500, "");
    }

    function startQuickAlarm(minutes) {
        alarmEndMs = Date.now() + minutes * 60000;
        alarmLeftSec = minutes * 60;
        root.requestBurst("󰀠", "ALARM +" + minutes + "M", "#F59E0B", 2800, "");
    }

    function stopQuickAlarm() {
        alarmEndMs = 0;
        alarmLeftSec = 0;
    }

    Component.onDestruction: saveCacheNow()

    // =========================================================================
    // ТИК РАЗ В СЕКУНДУ
    // =========================================================================
    onNowChanged: {
        if (root.cacheLoaded) {
            let tk = root.currentDayKey;
            if (root.savedDateStr !== tk) {
                root.savedDateStr = tk;
                root.screenTimeSec = 1;
                root.saveCacheNow();
            } else {
                root.screenTimeSec += 1;
                if (root.screenTimeSec % 60 === 0) {
                    root.saveCacheNow();
                }
            }
        }

        // Почасовой сигнал
        if (root.hourlyChime && now.getMinutes() === 0 && now.getSeconds() === 0 && root._lastChimeHour !== root.currentHour) {
            root._lastChimeHour = root.currentHour;
            root.requestBurst("󰂚", pad2(root.currentHour) + ":00 CHIME", Theme.accentPrimary, 3500, "");
        }

        // Быстрый будильник по реальному времени
        if (root.alarmEndMs > 0) {
            let rem = Math.ceil((root.alarmEndMs - now.getTime()) / 1000);
            if (rem > 0) {
                root.alarmLeftSec = rem;
            } else {
                root.stopQuickAlarm();
                root.requestBurst("󰀠", "ALARM DONE!", "#F43F5E", 5000, "");
            }
        }
    }

    // =========================================================================
    // НАТИВНЫЙ НЕБЛОКИРУЮЩИЙ I/O БЕЗ PYTHON (Quickshell.Io FileView)
    // =========================================================================
    FileView {
        id: cacheFile
        path: Quickshell.env("HOME") + "/.cache/devx-clock.json"
        blockLoading: false

        onLoaded: {
            try {
                let d = JSON.parse(text());
                let tk = root.currentDayKey;
                if (d.date === tk && typeof d.screenSec === "number") {
                    root.savedDateStr = d.date;
                    root.screenTimeSec = Math.max(0, Math.floor(d.screenSec));
                } else {
                    root.savedDateStr = tk;
                    root.screenTimeSec = 0;
                }
                if (typeof d.chime === "boolean") {
                    root.hourlyChime = d.chime;
                }
                if (typeof d.faceMode === "number" && d.faceMode >= 0 && d.faceMode < root.clockFaceNames.length) {
                    root.clockFaceMode = Math.floor(d.faceMode);
                }
            } catch (e) {
                root.savedDateStr = root.currentDayKey;
                root.screenTimeSec = 0;
            }
            root.cacheLoaded = true;
        }

        onLoadFailed: {
            root.savedDateStr = root.currentDayKey;
            root.screenTimeSec = 0;
            root.cacheLoaded = true;
            root.saveCacheNow();
        }
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД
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
            text: root.compactDateStr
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
    // РАСКРЫТЫЙ ВИД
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
            // РЯД 1: ПЕРЕКЛЮЧАЕМЫЙ ЦИФЕРБЛАТ (4 СТИЛЯ) + ЦИФРОВЫЕ ЧАСЫ + POMO
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // Контейнер сменных циферблатов (клик или колесо мыши меняют стиль)
                Item {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44

                    // ---------------------------------------------------------
                    // ВАРИАНТ 0: ANALOG (Аппаратный стрелочный циферблат)
                    // ---------------------------------------------------------
                    Rectangle {
                        visible: root.clockFaceMode === 0
                        anchors.fill: parent
                        radius: 22
                        color: Theme.bgElevated
                        border.width: 1.2
                        border.color: Theme.borderActive

                        Repeater {
                            model: 12
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 30
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 2.5
                                    width: (index % 3 === 0) ? 1.4 : 0.8
                                    height: (index % 3 === 0) ? 4 : 2.5
                                    radius: 0.5
                                    color: (index % 3 === 0) ? Theme.accentPrimary : Theme.textSecondary
                                }
                            }
                        }

                        // Часовая стрелка
                        Rectangle {
                            width: 2; height: 11; radius: 1
                            color: Theme.textPrimary
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.verticalCenter
                            transform: Rotation {
                                origin.x: 1; origin.y: 11
                                angle: ((root.now.getHours() % 12) + root.now.getMinutes() / 60) * 30
                            }
                        }

                        // Минутная стрелка
                        Rectangle {
                            width: 1.5; height: 15; radius: 0.75
                            color: Theme.accentPrimary
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.verticalCenter
                            transform: Rotation {
                                origin.x: 0.75; origin.y: 15
                                angle: (root.now.getMinutes() + root.now.getSeconds() / 60) * 6
                            }
                        }

                        // Секундная стрелка
                        Rectangle {
                            width: 1; height: 17; radius: 0.5
                            color: "#F43F5E"
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.verticalCenter
                            transform: Rotation {
                                origin.x: 0.5; origin.y: 17
                                angle: root.now.getSeconds() * 6
                            }
                        }

                        Rectangle {
                            width: 4; height: 4; radius: 2
                            anchors.centerIn: parent
                            color: Theme.accentPrimary
                        }
                    }

                    // ---------------------------------------------------------
                    // ВАРИАНТ 1: BINARY BCD (Dot-Matrix двоичные часы HH:MM:SS)
                    // ---------------------------------------------------------
                    Rectangle {
                        visible: root.clockFaceMode === 1
                        anchors.fill: parent
                        radius: 10
                        color: Theme.bgElevated
                        border.width: 1.2
                        border.color: Theme.borderActive

                        readonly property var bcdDigits: [
                            Math.floor(root.now.getHours() / 10),
                            root.now.getHours() % 10,
                            Math.floor(root.now.getMinutes() / 10),
                            root.now.getMinutes() % 10,
                            Math.floor(root.now.getSeconds() / 10),
                            root.now.getSeconds() % 10
                        ]

                        Row {
                            anchors.centerIn: parent
                            spacing: 2.5

                            Repeater {
                                model: 6
                                delegate: Column {
                                    id: bcdCol
                                    readonly property int colIdx: index
                                    readonly property int digitVal: parent.parent.bcdDigits[colIdx]
                                    spacing: 2.5

                                    // 4 бита сверху вниз: 8, 4, 2, 1
                                    Repeater {
                                        model: 4
                                        delegate: Rectangle {
                                            readonly property int bitMask: 1 << (3 - index)
                                            readonly property bool bitOn: (bcdCol.digitVal & bitMask) !== 0
                                            width: 4.5
                                            height: 4.5
                                            radius: 2.25
                                            color: bitOn
                                                   ? (bcdCol.colIdx >= 4 ? "#F43F5E" : (bcdCol.colIdx >= 2 ? Theme.accentPrimary : Theme.textPrimary))
                                                   : Theme.matrixOff
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // ВАРИАНТ 2: RADIAL ARC (GPU QtQuick.Shapes кольца H/M/S)
                    // ---------------------------------------------------------
                    Rectangle {
                        visible: root.clockFaceMode === 2
                        anchors.fill: parent
                        radius: 22
                        color: Theme.bgElevated
                        border.width: 1.2
                        border.color: Theme.borderActive

                        readonly property real hProg: ((root.now.getHours() % 12) + root.now.getMinutes() / 60) / 12
                        readonly property real mProg: (root.now.getMinutes() + root.now.getSeconds() / 60) / 60
                        readonly property real sProg: root.now.getSeconds() / 60

                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            antialiasing: true

                            // Треки всех 3 колец
                            ShapePath {
                                strokeWidth: 2.2
                                strokeColor: Theme.matrixOff
                                fillColor: "transparent"
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17.5; radiusY: 17.5; startAngle: -90; sweepAngle: 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2
                                strokeColor: Theme.matrixOff
                                fillColor: "transparent"
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 13.5; radiusY: 13.5; startAngle: -90; sweepAngle: 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2
                                strokeColor: Theme.matrixOff
                                fillColor: "transparent"
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 9.5; radiusY: 9.5; startAngle: -90; sweepAngle: 360 }
                            }

                            // Активные дуги: секунды, минуты, часы
                            ShapePath {
                                strokeWidth: 2.2
                                strokeColor: "#F43F5E"
                                fillColor: "transparent"
                                capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17.5; radiusY: 17.5; startAngle: -90; sweepAngle: parent.parent.sProg * 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2
                                strokeColor: Theme.accentPrimary
                                fillColor: "transparent"
                                capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 13.5; radiusY: 13.5; startAngle: -90; sweepAngle: parent.parent.mProg * 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2
                                strokeColor: Theme.textPrimary
                                fillColor: "transparent"
                                capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 9.5; radiusY: 9.5; startAngle: -90; sweepAngle: parent.parent.hProg * 360 }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: root.pad2(root.now.getSeconds())
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: Theme.textSecondary
                        }
                    }

                    // ---------------------------------------------------------
                    // ВАРИАНТ 3: GLYPH RING (Nothing OS сегментное кольцо LED-точек)
                    // ---------------------------------------------------------
                    Rectangle {
                        visible: root.clockFaceMode === 3
                        anchors.fill: parent
                        radius: 22
                        color: Theme.bgElevated
                        border.width: 1.2
                        border.color: Theme.borderActive

                        // 24 светодиодные точки по окружности (шаг 2.5 сек)
                        Repeater {
                            model: 24
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 15
                                readonly property int curStep: Math.floor(root.now.getSeconds() / 2.5)
                                readonly property bool lit: index <= curStep

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 3
                                    width: (index % 6 === 0) ? 2.6 : 1.8
                                    height: (index % 6 === 0) ? 3.5 : 2.2
                                    radius: 1
                                    color: lit
                                           ? (index === curStep ? "#F43F5E" : Theme.accentPrimary)
                                           : Theme.matrixOff
                                }
                            }
                        }

                        // Внутренний dot-matrix круг с текущим часом
                        Rectangle {
                            width: 24; height: 24; radius: 12
                            anchors.centerIn: parent
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderDefault

                            Text {
                                anchors.centerIn: parent
                                text: root.pad2(root.currentHour)
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.textPrimary
                            }
                        }
                    }

                    // Мини-индикатор активного режима внизу циферблата (4 точки Nothing style)
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: -4
                        spacing: 2

                        Repeater {
                            model: 4
                            delegate: Rectangle {
                                width: root.clockFaceMode === index ? 5 : 2
                                height: 2
                                radius: 1
                                color: root.clockFaceMode === index ? Theme.accentPrimary : Theme.matrixOff
                            }
                        }
                    }

                    // Интерактивная область смены стиля циферблата
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: function(mouse) {
                            root.cycleClockFace(mouse.button === Qt.RightButton ? -1 : 1);
                        }
                        onWheel: function(wheel) {
                            root.cycleClockFace(wheel.angleDelta.y > 0 ? -1 : 1);
                        }
                    }
                }

                // Цифровые часы и дата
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
                            color: Qt.alpha(root.sunPhase.color, 0.18)
                            border.width: 1
                            border.color: root.sunPhase.color

                            Text {
                                id: phaseLbl
                                anchors.centerIn: parent
                                text: root.sunPhase.icon + " " + root.sunPhase.name
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                font.bold: true
                                color: root.sunPhase.color
                            }
                        }
                    }

                    Text {
                        text: root.fullDateStr + " • W" + root.calendarMeta.week + " (D" + root.calendarMeta.doy + ")"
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
            // РЯД 2: SCREEN TIME + CHIME + WORLD / ALARM
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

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
                        onClicked: {
                            root.hourlyChime = !root.hourlyChime;
                            root.saveCacheNow();
                        }
                    }
                }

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
                Layout.preferredHeight: 42
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary

                // 1. Мировые часовые пояса (обновляются раз в минуту только при открытой панели)
                RowLayout {
                    visible: root.activeDrawer === "world"
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 6

                    Repeater {
                        model: root.worldZones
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
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.city
                                    font.family: Theme.fontMono; font.pixelSize: 7
                                    color: Theme.textSecondary
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: {
                                        if (root.activeDrawer !== "world") return "--:--";
                                        let _min = root.currentMinuteKey;
                                        return modelData.fmt.format(root.now);
                                    }
                                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                    color: Theme.accentPrimary
                                }
                            }
                        }
                    }
                }

                // 2. Быстрый будильник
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
                            onClicked: root.stopQuickAlarm()
                        }
                    }
                }
            }
        }
    }
}