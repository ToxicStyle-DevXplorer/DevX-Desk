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
    property bool isCurrentTab: false
    property bool isCompactTab: false
    readonly property bool hasActiveDrawer: activeDrawer !== ""

    signal requestCollapse()
    signal requestSwitchFilter(string targetId)
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Единая сетка отступов и длительностей ---
    readonly property int gridGap: 6
    readonly property int animFast: Theme.uiDur(145)
    readonly property int animSmooth: Theme.uiDur(235)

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
        root.requestBurst("󰥔", clockFaceNames[clockFaceMode], Theme.uiAccent, 1600, "");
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
        if (h >= 5 && h < 8)   return { name: "DAWN",   icon: "󰖜", color: Theme.uiWarning };
        if (h >= 8 && h < 17)  return { name: "DAY",    icon: "󰖙", color: Theme.uiAccent };
        if (h >= 17 && h < 20) return { name: "GOLDEN", icon: "󰖛", color: Theme.uiIsDark ? "#FB923C" : "#EA580C" };
        return                        { name: "NIGHT",  icon: "󰖔", color: Theme.uiInfo };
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

        Text {
            id: cmpTimeCore
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(root.now, "HH:mm:ss")
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
            font.features: ({ "tnum": 1 })
            color: Theme.uiText
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "·"
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            color: Theme.uiTextDim
            opacity: 0.65
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.compactDateStr
            font.family: Theme.uiFontMono
            font.pixelSize: 9
            color: Theme.uiTextDim
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.alarmActive
            text: "󰀠 " + Math.ceil(root.alarmLeftSec / 60) + "m"
            font.family: Theme.uiFontMono
            font.pixelSize: 8
            font.bold: true
            color: Theme.uiWarning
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
                        color: Theme.uiCard
                        border.width: 1
                        border.color: dialMouse.containsMouse ? Theme.uiBorderActive : Theme.uiBorder
                        visible: opacity > 0.01
                        opacity: root.clockFaceMode === 0 ? 1.0 : 0.0
                        scale: root.clockFaceMode === 0 ? 1.0 : 0.90
                        Behavior on opacity { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: root.animSmooth; easing.type: Theme.uiEaseStd } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: 21
                            color: "transparent"
                            border.width: 1
                            border.color: Theme.uiSpecTop
                            opacity: 0.45
                        }

                        Repeater {
                            model: 12
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 30
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 3.5
                                    width: (index % 3 === 0) ? 1.5 : 0.9
                                    height: (index % 3 === 0) ? 3.8 : 2.1
                                    radius: 0.6
                                    color: (index % 3 === 0) ? Theme.uiAccent : Theme.uiTextDim
                                    opacity: (index % 3 === 0) ? 1.0 : 0.65
                                }
                            }
                        }

                        Rectangle {
                            width: 2; height: 11; radius: 1
                            color: Theme.uiText
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.verticalCenter
                            transform: Rotation {
                                origin.x: 1; origin.y: 11
                                angle: ((root.now.getHours() % 12) + root.now.getMinutes() / 60) * 30
                            }
                        }

                        Rectangle {
                            width: 1.5; height: 15; radius: 0.75
                            color: Theme.uiAccent
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.verticalCenter
                            transform: Rotation {
                                origin.x: 0.75; origin.y: 15
                                angle: (root.now.getMinutes() + root.now.getSeconds() / 60) * 6
                            }
                        }

                        Rectangle {
                            width: 1; height: 16; radius: 0.5
                            color: Theme.uiDangerSolid
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.verticalCenter
                            transform: Rotation {
                                origin.x: 0.5; origin.y: 16
                                angle: root.now.getSeconds() * 6
                            }
                        }

                        Rectangle {
                            width: 8; height: 8; radius: 4
                            anchors.centerIn: parent
                            color: Theme.uiAccent
                            opacity: 0.18
                        }

                        Rectangle {
                            width: 3.6; height: 3.6; radius: 1.8
                            anchors.centerIn: parent
                            color: Theme.uiAccent
                        }
                    }

                    // 1: MATRIX BCD
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.uiRad(11)
                        color: Theme.uiCard
                        border.width: 1
                        border.color: dialMouse.containsMouse ? Theme.uiBorderActive : Theme.uiBorder
                        visible: opacity > 0.01
                        opacity: root.clockFaceMode === 1 ? 1.0 : 0.0
                        scale: root.clockFaceMode === 1 ? 1.0 : 0.90
                        Behavior on opacity { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: root.animSmooth; easing.type: Theme.uiEaseStd } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }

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
                                                   ? (bcdCol.colIdx >= 4 ? Theme.uiDangerSolid : (bcdCol.colIdx >= 2 ? Theme.uiAccent : Theme.uiText))
                                                   : Theme.uiMatrixOff
                                            Behavior on color { ColorAnimation { duration: Theme.uiDur(140) } }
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
                        color: Theme.uiCard
                        border.width: 1
                        border.color: dialMouse.containsMouse ? Theme.uiBorderActive : Theme.uiBorder
                        visible: opacity > 0.01
                        opacity: root.clockFaceMode === 2 ? 1.0 : 0.0
                        scale: root.clockFaceMode === 2 ? 1.0 : 0.90
                        Behavior on opacity { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: root.animSmooth; easing.type: Theme.uiEaseStd } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }

                        readonly property real hProg: ((root.now.getHours() % 12) + root.now.getMinutes() / 60) / 12
                        readonly property real mProg: (root.now.getMinutes() + root.now.getSeconds() / 60) / 60
                        readonly property real sProg: root.now.getSeconds() / 60

                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            antialiasing: true

                            ShapePath {
                                strokeWidth: 2.2; strokeColor: Theme.uiMatrixOff; fillColor: "transparent"
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2; strokeColor: Theme.uiMatrixOff; fillColor: "transparent"
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 13; radiusY: 13; startAngle: -90; sweepAngle: 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2; strokeColor: Theme.uiMatrixOff; fillColor: "transparent"
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 9; radiusY: 9; startAngle: -90; sweepAngle: 360 }
                            }

                            ShapePath {
                                strokeWidth: 2.2
                                strokeColor: Theme.uiDangerSolid
                                fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: parent.parent.sProg * 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2; strokeColor: Theme.uiAccent; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 13; radiusY: 13; startAngle: -90; sweepAngle: parent.parent.mProg * 360 }
                            }
                            ShapePath {
                                strokeWidth: 2.2; strokeColor: Theme.uiText; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 22; centerY: 22; radiusX: 9; radiusY: 9; startAngle: -90; sweepAngle: parent.parent.hProg * 360 }
                            }
                        }
                    }

                    // 3: GLYPH RING
                    Rectangle {
                        anchors.fill: parent
                        radius: 22
                        color: Theme.uiCard
                        border.width: 1
                        border.color: dialMouse.containsMouse ? Theme.uiBorderActive : Theme.uiBorder
                        visible: opacity > 0.01
                        opacity: root.clockFaceMode === 3 ? 1.0 : 0.0
                        scale: root.clockFaceMode === 3 ? 1.0 : 0.90
                        Behavior on opacity { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: root.animSmooth; easing.type: Theme.uiEaseStd } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }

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
                                           ? (index === curStep ? Theme.uiDangerSolid : Theme.uiAccent)
                                           : Theme.uiMatrixOff
                                    Behavior on color { ColorAnimation { duration: Theme.uiDur(140) } }
                                }
                            }
                        }

                        Rectangle {
                            width: 24; height: 24; radius: 12
                            anchors.centerIn: parent
                            color: Theme.uiElevated
                            border.width: 1
                            border.color: Theme.uiBorder

                            Text {
                                anchors.centerIn: parent
                                text: root.pad2(root.currentHour)
                                font.family: Theme.uiFontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.uiText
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

                // Крупные точные цифровые часы и чистая строка даты
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    spacing: 2

                    RowLayout {
                        spacing: root.gridGap

                        Text {
                            id: mainTimeCore
                            text: Qt.formatDateTime(root.now, "HH:mm:ss")
                            font.family: Theme.uiFontMono
                            font.pixelSize: 19
                            font.bold: true
                            font.letterSpacing: 0.4
                            font.features: ({ "tnum": 1 })
                            color: Theme.uiText
                        }

                        Rectangle {
                            height: 17
                            width: phaseLbl.implicitWidth + 11
                            radius: Theme.uiRad(6)
                            color: Qt.alpha(root.sunPhase.color, Theme.uiIsDark ? 0.16 : 0.12)
                            border.width: 1
                            border.color: Qt.alpha(root.sunPhase.color, Theme.uiIsDark ? 0.28 : 0.24)

                            Text {
                                id: phaseLbl
                                anchors.centerIn: parent
                                text: root.sunPhase.icon + " " + root.sunPhase.name
                                font.family: Theme.uiFontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: root.sunPhase.color
                            }
                        }
                    }

                    Text {
                        text: root.fullDateStr + "  ·  W" + root.isoWeek
                        font.family: Theme.uiFontMono
                        font.pixelSize: 8
                        font.letterSpacing: 0.3
                        color: Theme.uiTextDim
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Кнопка быстрого перехода в Pomodoro
                Rectangle {
                    Layout.preferredWidth: 50
                    Layout.preferredHeight: 44
                    radius: Theme.uiRad(10)
                    color: pomoBtnMouse.containsMouse ? Qt.alpha(Theme.uiAccent, Theme.uiIsDark ? 0.16 : 0.12) : Theme.uiCard
                    border.width: 1
                    border.color: pomoBtnMouse.containsMouse ? Theme.uiAccent : Theme.uiBorder
                    scale: pomoBtnMouse.pressed ? 0.94 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰔟"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 12
                            color: Theme.uiAccent
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "POMO"
                            font.family: Theme.uiFontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: Theme.uiText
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
                    Layout.preferredHeight: 25
                    radius: Theme.uiRad(8)
                    color: Theme.uiCard
                    border.width: 1
                    border.color: Theme.uiBorder

                    Text {
                        anchors.centerIn: parent
                        text: "󰍹 " + root.fmtScreenTime(root.screenTimeSec)
                        font.family: Theme.uiFontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.uiText
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 68
                    Layout.preferredHeight: 25
                    radius: Theme.uiRad(8)
                    color: root.hourlyChime ? Theme.uiAccent : Theme.uiCard
                    border.width: 1
                    border.color: root.hourlyChime ? Theme.uiAccent : Theme.uiBorder
                    scale: chimeMouse.pressed ? 0.95 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                    Text {
                        anchors.centerIn: parent
                        text: root.hourlyChime ? "󰂚 CHIME" : "󰂛 MUTE"
                        font.family: Theme.uiFontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.hourlyChime ? Theme.uiOnAccent : Theme.uiTextDim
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
                    Layout.preferredWidth: 68
                    Layout.preferredHeight: 25
                    radius: Theme.uiRad(8)
                    color: root.activeDrawer === "world" ? Theme.uiAccent : Theme.uiCard
                    border.width: 1
                    border.color: root.activeDrawer === "world" ? Theme.uiAccent : Theme.uiBorder
                    scale: worldMouse.pressed ? 0.95 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰖈 WORLD"
                        font.family: Theme.uiFontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.activeDrawer === "world" ? Theme.uiOnAccent : Theme.uiText
                    }
                    MouseArea {
                        id: worldMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "world" ? "" : "world")
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 70
                    Layout.preferredHeight: 25
                    radius: Theme.uiRad(8)
                    color: root.activeDrawer === "alarm" ? Theme.uiAccent : (root.alarmActive ? Theme.uiWarningSolid : Theme.uiCard)
                    border.width: 1
                    border.color: root.activeDrawer === "alarm" ? Theme.uiAccent : (root.alarmActive ? Theme.uiWarningSolid : Theme.uiBorder)
                    scale: alarmBtnMouse.pressed ? 0.95 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                    Text {
                        anchors.centerIn: parent
                        text: root.alarmActive ? ("󰀠 " + Math.ceil(root.alarmLeftSec / 60) + "m") : "󰀠 ALARM"
                        font.family: Theme.uiFontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: (root.activeDrawer === "alarm" || root.alarmActive) ? Theme.uiOnAccent : Theme.uiText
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
                visible: isOpen
                enabled: isOpen
                opacity: isOpen ? 1.0 : 0.0
                radius: Theme.uiRad(10)
                color: Theme.uiTrackBg
                border.width: 1
                border.color: Theme.uiBorderSubtle
                clip: true

                Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                // 1. Мировые часовые пояса
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: root.gridGap
                    spacing: root.gridGap
                    enabled: root.activeDrawer === "world"
                    visible: opacity > 0.01
                    opacity: root.activeDrawer === "world" ? 1.0 : 0.0
                    transform: Translate {
                        y: root.activeDrawer === "world" ? 0 : 6
                        Behavior on y { NumberAnimation { duration: root.animSmooth; easing.type: Theme.uiEaseStd } }
                    }

                    Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                    Repeater {
                        model: root.worldZones
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Theme.uiRad(7)
                            color: Theme.uiCard
                            border.width: 1
                            border.color: Theme.uiBorderSubtle

                            readonly property string zoneTime: root.getWorldTime(modelData.tz, modelData.offset)

                            Column {
                                anchors.centerIn: parent
                                spacing: 1.5

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.city
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 7
                                    color: Theme.uiTextDim
                                }

                                Text {
                                    id: wzCore
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: zoneTime
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.features: ({ "tnum": 1 })
                                    color: Theme.uiText
                                }
                            }
                        }
                    }
                }

                // 2. Быстрый будильник
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: root.gridGap
                    spacing: root.gridGap
                    enabled: root.activeDrawer === "alarm"
                    visible: opacity > 0.01
                    opacity: root.activeDrawer === "alarm" ? 1.0 : 0.0
                    transform: Translate {
                        y: root.activeDrawer === "alarm" ? 0 : 6
                        Behavior on y { NumberAnimation { duration: root.animSmooth; easing.type: Theme.uiEaseStd } }
                    }

                    Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                    Text {
                        Layout.leftMargin: 4
                        Layout.rightMargin: 2
                        text: root.alarmActive
                              ? (Math.floor(root.alarmLeftSec / 60) + ":" + root.pad2(root.alarmLeftSec % 60))
                              : "TIMER"
                        font.family: Theme.uiFontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: root.alarmActive ? Theme.uiWarning : Theme.uiTextDim
                    }

                    Repeater {
                        model: [15, 30, 60]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Theme.uiRad(7)
                            color: presetMouse.containsMouse ? Qt.alpha(Theme.uiAccent, Theme.uiIsDark ? 0.18 : 0.13) : Theme.uiCard
                            border.width: 1
                            border.color: presetMouse.containsMouse ? Theme.uiAccent : Theme.uiBorderSubtle
                            scale: presetMouse.pressed ? 0.95 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                            Text {
                                anchors.centerIn: parent
                                text: "+" + modelData + "m"
                                font.family: Theme.uiFontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: Theme.uiAccent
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
                        Layout.preferredWidth: 54
                        Layout.fillHeight: true
                        radius: Theme.uiRad(7)
                        color: Theme.uiDangerSolid
                        scale: stopMouse.pressed ? 0.95 : 1.0
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Theme.uiEaseStd } }

                        Text {
                            anchors.centerIn: parent
                            text: "STOP"
                            font.family: Theme.uiFontMono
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
