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

    // --- Единая сетка отступов и длительностей ---
    readonly property int gridGap: 6
    readonly property int animFast: 150
    readonly property int animSmooth: 240

    // --- Состояние UI ---
    property string activeDrawer: "" // "", "world", "alarm"
    readonly property real expandedHeight: activeDrawer !== "" ? 156 : 104

    // --- Режимы циферблата (0: ANALOG, 1: MATRIX BCD, 2: RADIAL ARC, 3: GLYPH RING) ---
    property int clockFaceMode: 0
    readonly property var clockFaceNames: ["ANALOG", "MATRIX BCD", "RADIAL ARC", "GLYPH RING"]

    function cycleClockFace(step) {
        let len = clockFaceNames.length;
        clockFaceMode = (clockFaceMode + step + len) % len;
        saveCacheNow();
        root.requestBurst("󰥔", clockFaceNames[clockFaceMode], Theme.accentPrimary, 1600, "");
    }

    onExpandedChanged: {
        if (!expanded && activeDrawer !== "") {
            activeDrawer = "";
        }
    }

    // --- Кэшированные дискретные ключи ---
    readonly property int currentHour: now.getHours()
    readonly property int currentMinuteKey: currentHour * 60 + now.getMinutes()
    readonly property string currentDayKey: {
        let m = now.getMonth() + 1;
        let d = now.getDate();
        return now.getFullYear() + "-" + (m < 10 ? "0" + m : m) + "-" + (d < 10 ? "0" + d : d);
    }

    readonly property string compactDateStr: {
        let _d = root.currentDayKey;
        return Qt.formatDateTime(root.now, "ddd, dd MMM").toUpperCase();
    }
    readonly property string fullDateStr: {
        let _d = root.currentDayKey;
        return Qt.formatDateTime(root.now, "dddd, dd MMM yyyy").toUpperCase();
    }

    // --- Экранное время и настройки ---
    property bool cacheLoaded: false
    property string savedDateStr: ""
    property int screenTimeSec: 0
    property bool hourlyChime: false
    property int _lastChimeHour: -1

    // --- Быстрый будильник ---
    property double alarmEndMs: 0
    property int alarmLeftSec: 0
    readonly property bool alarmActive: alarmEndMs > 0

    // --- Фаза суток ---
    readonly property var sunPhase: {
        let h = root.currentHour;
        if (h >= 5 && h < 8)   return { name: "DAWN",   icon: "󰖜", color: "#F59E0B" };
        if (h >= 8 && h < 17)  return { name: "DAY",    icon: "󰖙", color: Theme.accentPrimary };
        if (h >= 17 && h < 20) return { name: "GOLDEN", icon: "󰖛", color: "#FB923C" };
        return                        { name: "NIGHT",  icon: "󰖔", color: "#93C5FD" };
    }

    // --- Номер недели ---
    readonly property int isoWeek: {
        let _trigger = root.currentDayKey;
        let d = new Date(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()));
        let dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        let yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }

    // --- Мировые пояса ---
    readonly property var worldZones: [
        { city: "TASHKENT", tz: "Asia/Tashkent", offset: 300 },
        { city: "SEOUL",    tz: "Asia/Seoul",    offset: 540 },
        { city: "UTC",      tz: "UTC",           offset: 0   },
        { city: "LONDON",   tz: "Europe/London", offset: 0   }
    ]
    property var _tzFormatters: ({})

    function getWorldTime(tzName, fallbackOffsetMin) {
        let _min = root.currentMinuteKey;
        try {
            if (!root._tzFormatters[tzName]) {
                root._tzFormatters[tzName] = new Intl.DateTimeFormat("en-GB", {
                    timeZone: tzName,
                    hour: "2-digit",
                    minute: "2-digit",
                    hour12: false
                });
            }
            let formatted = root._tzFormatters[tzName].format(root.now);
            if (formatted && formatted.indexOf(":") !== -1) {
                return formatted;
            }
        } catch (e) {}

        let utcMs = root.now.getTime() + (root.now.getTimezoneOffset() * 60000);
        let target = new Date(utcMs + fallbackOffsetMin * 60000);
        return pad2(target.getHours()) + ":" + pad2(target.getMinutes());
    }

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
        root.requestBurst("󰆏", "TIME COPIED", "#22C55E", 2200, "");
    }

    function startQuickAlarm(minutes) {
        alarmEndMs = Date.now() + minutes * 60000;
        alarmLeftSec = minutes * 60;
        root.requestBurst("󰀠", "ALARM +" + minutes + "M", "#F59E0B", 2400, "");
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

        if (root.hourlyChime && now.getMinutes() === 0 && now.getSeconds() === 0 && root._lastChimeHour !== root.currentHour) {
            root._lastChimeHour = root.currentHour;
            root.requestBurst("󰂚", pad2(root.currentHour) + ":00", Theme.accentPrimary, 3000, "");
        }

        if (root.alarmEndMs > 0) {
            let rem = Math.ceil((root.alarmEndMs - now.getTime()) / 1000);
            if (rem > 0) {
                root.alarmLeftSec = rem;
            } else {
                root.stopQuickAlarm();
                root.requestBurst("󰀠", "ALARM DONE", "#F43F5E", 4500, "");
            }
        }
    }

    // =========================================================================
    // НЕБЛОКИРУЮЩЕЕ ХРАНИЛИЩЕ СОСТОЯНИЯ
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
                if (typeof d.chime === "boolean") root.hourlyChime = d.chime;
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
    // КОМПАКТНЫЙ ВИД (БЕЗ ЛИШНЕГО ШУМА, С НЕОНОВЫМ ВРЕМЕНЕМ)
    // =========================================================================
    property Component compactView: Row {
        spacing: root.gridGap

        Item {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: cmpTimeCore.implicitWidth
            implicitHeight: cmpTimeCore.implicitHeight

            readonly property string timeStr: Qt.formatDateTime(root.now, "HH:mm:ss")

            Text {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -0.7
                anchors.verticalCenterOffset: 0.7
                text: parent.timeStr
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.24)
            }
            Text {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: 0.7
                anchors.verticalCenterOffset: -0.7
                text: parent.timeStr
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.32)
            }
            Text {
                id: cmpTimeCore
                anchors.centerIn: parent
                text: parent.timeStr
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Theme.textPrimary
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.compactDateStr
            font.family: Theme.fontMono
            font.pixelSize: 9
            color: Theme.textSecondary
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.alarmActive
            text: "󰀠 " + Math.ceil(root.alarmLeftSec / 60) + "m"
            font.family: Theme.fontMono
            font.pixelSize: 8
            font.bold: true
            color: "#FBBF24"
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (СТРОГАЯ СЕТКА 6PX, НЕОН, МИКРО-АНИМАЦИИ)
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + (root.gridGap * 2)

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.gridGap
            spacing: root.gridGap

            // =================================================================
            // РЯД 1: ЦИФЕРБЛАТ + НЕОНОВЫЕ ЧАСЫ + POMO
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                // Контейнер 4 стилей циферблата с плавным переключением
                Item {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    scale: dialMouse.pressed ? 0.94 : (dialMouse.containsMouse ? 1.03 : 1.0)
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    // 0: ANALOG
                    Rectangle {
                        anchors.fill: parent
                        radius: 22
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: Theme.borderDefault
                        visible: opacity > 0.01
                        opacity: root.clockFaceMode === 0 ? 1.0 : 0.0
                        scale: root.clockFaceMode === 0 ? 1.0 : 0.90
                        Behavior on opacity { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }

                        Repeater {
                            model: 12
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 30
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 3
                                    width: (index % 3 === 0) ? 1.4 : 0.8
                                    height: (index % 3 === 0) ? 3.5 : 2
                                    radius: 0.5
                                    color: (index % 3 === 0) ? Theme.accentPrimary : Theme.textSecondary
                                }
                            }
                        }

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

                        Rectangle {
                            width: 1; height: 16; radius: 0.5
                            color: "#F43F5E"
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.verticalCenter
                            transform: Rotation {
                                origin.x: 0.5; origin.y: 16
                                angle: root.now.getSeconds() * 6
                            }
                        }

                        Rectangle {
                            width: 3.5; height: 3.5; radius: 1.75
                            anchors.centerIn: parent
                            color: Theme.accentPrimary
                        }
                    }

                    // 1: MATRIX BCD
                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: Theme.borderDefault
                        visible: opacity > 0.01
                        opacity: root.clockFaceMode === 1 ? 1.0 : 0.0
                        scale: root.clockFaceMode === 1 ? 1.0 : 0.90
                        Behavior on opacity { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }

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

                                    Repeater {
                                        model: 4
                                        delegate: Rectangle {
                                            readonly property int bitMask: 1 << (3 - index)
                                            readonly property bool bitOn: (bcdCol.digitVal & bitMask) !== 0
                                            width: 4
                                            height: 4
                                            radius: 2
                                            color: bitOn
                                                   ? (bcdCol.colIdx >= 4 ? "#F43F5E" : (bcdCol.colIdx >= 2 ? Theme.accentPrimary : Theme.textPrimary))
                                                   : Theme.matrixOff
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 2: RADIAL ARC
                    Rectangle {
                        anchors.fill: parent
                        radius: 22
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: Theme.borderDefault
                        visible: opacity > 0.01
                        opacity: root.clockFaceMode === 2 ? 1.0 : 0.0
                        scale: root.clockFaceMode === 2 ? 1.0 : 0.90
                        Behavior on opacity { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }

                        readonly property real hProg: ((root.now.getHours() % 12) + root.now.getMinutes() / 60) / 12
                        readonly property real mProg: (root.now.getMinutes() + root.now.getSeconds() / 60) / 60
                        readonly property real sProg: root.now.getSeconds() / 60

                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            antialiasing: true

                            ShapePath {
                                strokeWidth: 2.2; strokeColor: Theme.matrixOff; fillColor: "transparent"
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2; strokeColor: Theme.matrixOff; fillColor: "transparent"
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 13; radiusY: 13; startAngle: -90; sweepAngle: 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2; strokeColor: Theme.matrixOff; fillColor: "transparent"
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 9; radiusY: 9; startAngle: -90; sweepAngle: 360 }
                            }

                            ShapePath {
                                strokeWidth: 2.2; strokeColor: "#F43F5E"; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: parent.parent.sProg * 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2; strokeColor: Theme.accentPrimary; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 13; radiusY: 13; startAngle: -90; sweepAngle: parent.parent.mProg * 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2; strokeColor: Theme.textPrimary; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 9; radiusY: 9; startAngle: -90; sweepAngle: parent.parent.hProg * 360 }
                            }
                        }
                    }

                    // 3: GLYPH RING
                    Rectangle {
                        anchors.fill: parent
                        radius: 22
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: Theme.borderDefault
                        visible: opacity > 0.01
                        opacity: root.clockFaceMode === 3 ? 1.0 : 0.0
                        scale: root.clockFaceMode === 3 ? 1.0 : 0.90
                        Behavior on opacity { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }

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
                                    width: (index % 6 === 0) ? 2.4 : 1.6
                                    height: (index % 6 === 0) ? 3.2 : 2.0
                                    radius: 1
                                    color: lit
                                           ? (index === curStep ? "#F43F5E" : Theme.accentPrimary)
                                           : Theme.matrixOff
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                }
                            }
                        }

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

                    MouseArea {
                        id: dialMouse
                        anchors.fill: parent
                        hoverEnabled: true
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

                // Неоновые цифровые часы и чистая строка даты
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 2
                    spacing: 2

                    RowLayout {
                        spacing: root.gridGap

                        Item {
                            implicitWidth: mainTimeCore.implicitWidth
                            implicitHeight: mainTimeCore.implicitHeight
                            readonly property string mainTimeStr: Qt.formatDateTime(root.now, "HH:mm:ss")

                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: -0.8
                                anchors.verticalCenterOffset: 0.8
                                text: parent.mainTimeStr
                                font.family: Theme.fontMono
                                font.pixelSize: 18
                                font.bold: true
                                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.30)
                            }
                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: 0.8
                                anchors.verticalCenterOffset: -0.8
                                text: parent.mainTimeStr
                                font.family: Theme.fontMono
                                font.pixelSize: 18
                                font.bold: true
                                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.42)
                            }
                            Text {
                                id: mainTimeCore
                                anchors.centerIn: parent
                                text: parent.mainTimeStr
                                font.family: Theme.fontMono
                                font.pixelSize: 18
                                font.bold: true
                                color: Theme.textPrimary
                            }
                        }

                        Rectangle {
                            height: 16
                            width: phaseLbl.implicitWidth + 10
                            radius: 4
                            color: Qt.alpha(root.sunPhase.color, 0.14)

                            Text {
                                id: phaseLbl
                                anchors.centerIn: parent
                                text: root.sunPhase.icon + " " + root.sunPhase.name
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: root.sunPhase.color
                            }
                        }
                    }

                    Text {
                        text: root.fullDateStr + " • W" + root.isoWeek
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: Theme.textSecondary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Кнопка быстрого перехода в Pomodoro
                Rectangle {
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 44
                    radius: 8
                    color: pomoBtnMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated
                    border.width: 1
                    border.color: pomoBtnMouse.containsMouse ? Theme.accentPrimary : Theme.borderDefault
                    scale: pomoBtnMouse.pressed ? 0.95 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰔟"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: Theme.accentPrimary
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "POMO"
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }
                    MouseArea {
                        id: pomoBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.requestSwitchFilter("pomo")
                    }
                }
            }

            // =================================================================
            // РЯД 2: 4 СБАЛАНСИРОВАННЫЕ КНОПКИ С РАВНЫМИ ОТСТУПАМИ (6PX)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    radius: 6
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        anchors.centerIn: parent
                        text: "󰍹 " + root.fmtScreenTime(root.screenTimeSec)
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 66
                    Layout.preferredHeight: 24
                    radius: 6
                    color: root.hourlyChime ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: root.hourlyChime ? Theme.accentPrimary : Theme.borderDefault
                    scale: chimeMouse.pressed ? 0.95 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: root.hourlyChime ? "󰂚 CHIME" : "󰂛 MUTE"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.hourlyChime ? Theme.bgBase : Theme.textSecondary
                    }
                    MouseArea {
                        id: chimeMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.hourlyChime = !root.hourlyChime;
                            root.saveCacheNow();
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 66
                    Layout.preferredHeight: 24
                    radius: 6
                    color: root.activeDrawer === "world" ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: root.activeDrawer === "world" ? Theme.accentPrimary : Theme.borderDefault
                    scale: worldMouse.pressed ? 0.95 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰖈 WORLD"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.activeDrawer === "world" ? Theme.bgBase : Theme.textPrimary
                    }
                    MouseArea {
                        id: worldMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "world" ? "" : "world")
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 68
                    Layout.preferredHeight: 24
                    radius: 6
                    color: root.activeDrawer === "alarm" ? Theme.accentPrimary : (root.alarmActive ? "#F59E0B" : Theme.bgElevated)
                    border.width: 1
                    border.color: root.activeDrawer === "alarm" ? Theme.accentPrimary : (root.alarmActive ? "#FBBF24" : Theme.borderDefault)
                    scale: alarmBtnMouse.pressed ? 0.95 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: root.alarmActive ? ("󰀠 " + Math.ceil(root.alarmLeftSec / 60) + "m") : "󰀠 ALARM"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: (root.activeDrawer === "alarm" || root.alarmActive) ? Theme.bgBase : Theme.textPrimary
                    }
                    MouseArea {
                        id: alarmBtnMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "alarm" ? "" : "alarm")
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНАЯ ПАНЕЛЬ: МИРОВОЕ ВРЕМЯ ИЛИ БЫСТРЫЙ БУДИЛЬНИК
            // =================================================================
            Rectangle {
                id: drawerBox
                readonly property bool isOpen: root.activeDrawer !== ""
                Layout.fillWidth: true
                Layout.preferredHeight: isOpen ? 46 : 0
                visible: opacity > 0.01
                opacity: isOpen ? 1.0 : 0.0
                radius: 8
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.borderDefault
                clip: true

                Behavior on Layout.preferredHeight { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                // 1. Мировые часовые пояса (4 равные карточки, отступ 6px со всех сторон)
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: root.gridGap
                    spacing: root.gridGap
                    visible: opacity > 0.01
                    opacity: root.activeDrawer === "world" ? 1.0 : 0.0
                    y: root.activeDrawer === "world" ? root.gridGap : root.gridGap + 4

                    Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }

                    Repeater {
                        model: root.worldZones
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 6
                            color: Theme.bgCard

                            readonly property string zoneTime: root.getWorldTime(modelData.tz, modelData.offset)

                            Column {
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.city
                                    font.family: Theme.fontMono
                                    font.pixelSize: 7
                                    color: Theme.textSecondary
                                }

                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    implicitWidth: wzCore.implicitWidth
                                    implicitHeight: wzCore.implicitHeight

                                    Text {
                                        anchors.centerIn: parent
                                        anchors.horizontalCenterOffset: -0.6
                                        anchors.verticalCenterOffset: 0.6
                                        text: zoneTime
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.28)
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        anchors.horizontalCenterOffset: 0.6
                                        anchors.verticalCenterOffset: -0.6
                                        text: zoneTime
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.38)
                                    }
                                    Text {
                                        id: wzCore
                                        anchors.centerIn: parent
                                        text: zoneTime
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                }
                            }
                        }
                    }
                }

                // 2. Быстрый будильник (равные отступы 6px и плавный переход)
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: root.gridGap
                    spacing: root.gridGap
                    visible: opacity > 0.01
                    opacity: root.activeDrawer === "alarm" ? 1.0 : 0.0
                    y: root.activeDrawer === "alarm" ? root.gridGap : root.gridGap + 4

                    Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }

                    Text {
                        Layout.leftMargin: 4
                        Layout.rightMargin: 2
                        text: root.alarmActive
                              ? (Math.floor(root.alarmLeftSec / 60) + ":" + root.pad2(root.alarmLeftSec % 60))
                              : "TIMER"
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: root.alarmActive ? "#FBBF24" : Theme.textSecondary
                    }

                    Repeater {
                        model: [15, 30, 60]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 6
                            color: presetMouse.containsMouse ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgCard
                            scale: presetMouse.pressed ? 0.95 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                            Text {
                                anchors.centerIn: parent
                                text: "+" + modelData + "m"
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: Theme.accentPrimary
                            }
                            MouseArea {
                                id: presetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.startQuickAlarm(modelData)
                            }
                        }
                    }

                    Rectangle {
                        visible: root.alarmActive
                        Layout.preferredWidth: 52
                        Layout.fillHeight: true
                        radius: 6
                        color: "#F43F5E"
                        scale: stopMouse.pressed ? 0.95 : 1.0
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Text {
                            anchors.centerIn: parent
                            text: "STOP"
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            id: stopMouse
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