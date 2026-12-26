pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../theme"

Item {
    id: root
    property var sty: Theme.resolveStyle("island")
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
    readonly property int animFast: root.sty.dur(145)
    readonly property int animSmooth: root.sty.dur(235)

    // --- Состояние UI ---
    property string activeDrawer: "" // "", "world", "alarm"
    readonly property real expandedHeight: activeDrawer !== "" ? 156 : 104

    // --- Режимы циферблата (0: ANALOG, 1: MATRIX BCD, 2: RADIAL ARC, 3: GLYPH RING) ---
    property int clockFaceMode: 0
    readonly property var clockFaceNames: ["ANALOG", "MATRIX BCD", "RADIAL ARC", "GLYPH RING"]
    readonly property var alarmPresets: [15, 30, 60]

    function cycleClockFace(step: int): void {
        let len = clockFaceNames.length;
        clockFaceMode = (clockFaceMode + step + len) % len;
        saveCacheNow();
        root.requestBurst("󰥔", clockFaceNames[clockFaceMode], root.sty.accent, 1600, "");
    }

    onExpandedChanged: {
        if (!expanded && activeDrawer !== "") {
            activeDrawer = "";
        }
    }

    // --- Кэшированные дискретные ключи ---
    readonly property int currentHour: now.getHours()
    readonly property int currentMinuteKey: currentHour * 60 + now.getMinutes()
    readonly property string timeStr: Qt.formatDateTime(root.now, "HH:mm:ss")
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
        if (h >= 5 && h < 8)   return { name: "DAWN",   icon: "󰖜", color: root.sty.warning };
        if (h >= 8 && h < 17)  return { name: "DAY",    icon: "󰖙", color: root.sty.accent };
        if (h >= 17 && h < 20) return { name: "GOLDEN", icon: "󰖛", color: root.sty.isDark ? "#FB923C" : "#C2410C" };
        return                        { name: "NIGHT",  icon: "󰖔", color: root.sty.info };
    }

    // --- Номер недели ---
    readonly property int isoWeek: {
        let _trigger = root.currentDayKey;
        let d = new Date(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()));
        let dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        let yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d.getTime() - yearStart.getTime()) / 86400000) + 1) / 7);
    }

    // --- Мировые пояса ---
    readonly property var worldZones: [
        { city: "TASHKENT", tz: "Asia/Tashkent", offset: 300 },
        { city: "SEOUL",    tz: "Asia/Seoul",    offset: 540 },
        { city: "UTC",      tz: "UTC",           offset: 0   },
        { city: "LONDON",   tz: "Europe/London", offset: 0   }
    ]
    property var _tzFormatters: ({})

    function getWorldTime(tzName: string, fallbackOffsetMin: int): string {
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

    function pad2(n: int): string {
        return n < 10 ? ("0" + n) : String(n);
    }

    function fmtScreenTime(sec: int): string {
        let h = Math.floor(sec / 3600);
        let m = Math.floor((sec % 3600) / 60);
        return h + "h " + pad2(m) + "m";
    }

    function saveCacheNow(): void {
        if (!root.cacheLoaded) return;
        let payload = JSON.stringify({
            date: root.savedDateStr,
            screenSec: root.screenTimeSec,
            chime: root.hourlyChime,
            faceMode: root.clockFaceMode
        });
        cacheFile.setText(payload);
    }

    function onMiddleAction(): void {
        let stamp = Qt.formatDateTime(now, "yyyy-MM-dd HH:mm:ss");
        Quickshell.execDetached(["wl-copy", "--", stamp]);
        root.requestBurst("󰆏", "TIME COPIED", root.sty.successSolid, 2200, "");
    }

    function startQuickAlarm(minutes: int): void {
        alarmEndMs = Date.now() + minutes * 60000;
        alarmLeftSec = minutes * 60;
        root.requestBurst("󰀠", "ALARM +" + minutes + "M", root.sty.warningSolid, 2400, "");
    }

    function stopQuickAlarm(): void {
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
            root.requestBurst("󰂚", pad2(root.currentHour) + ":00", root.sty.accent, 3000, "");
        }

        if (root.alarmEndMs > 0) {
            let rem = Math.ceil((root.alarmEndMs - now.getTime()) / 1000);
            if (rem > 0) {
                root.alarmLeftSec = rem;
            } else {
                root.stopQuickAlarm();
                root.requestBurst("󰀠", "ALARM DONE", root.sty.dangerSolid, 4500, "");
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
    // КОМПАКТНЫЙ ВИД
    // =========================================================================
    property Component compactView: Row {
        spacing: root.gridGap

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.timeStr
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            font.bold: true
            font.features: ({ "tnum": 1 })
            color: root.sty.text
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "·"
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            color: root.sty.textDim
            opacity: 0.65
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.compactDateStr
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 9
            color: root.sty.textDim
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.alarmActive
            text: "󰀠 " + Math.ceil(root.alarmLeftSec / 60) + "m"
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 8
            font.bold: true
            color: root.sty.warning
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (ЛЕНИВЫЙ ЦИФЕРБЛАТ + ЛЕНИВЫЕ ДРОВЕРЫ WORLD / ALARM)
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
            // РЯД 1: ЛЕНИВЫЙ ЦИФЕРБЛАТ (1 ИЗ 4) + ЦИФРОВЫЕ ЧАСЫ + POMO
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                Item {
                    id: dialBox
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    scale: dialMouse.pressed ? 0.94 : (dialHover.hovered ? 1.03 : 1.0)
                    Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    // Один ленивый Loader вместо одновременного рендера всех 4 циферблатов (~75% экономия узлов)
                    Loader {
                        anchors.fill: parent
                        active: root.isCurrentTab
                        sourceComponent: root.clockFaceMode === 0
                                         ? analogFaceComp
                                         : (root.clockFaceMode === 1
                                            ? bcdFaceComp
                                            : (root.clockFaceMode === 2 ? radialFaceComp : glyphFaceComp))
                    }

                    // 0: ANALOG
                    Component {
                        id: analogFaceComp
                        Rectangle {
                            anchors.fill: parent
                            radius: 22
                            color: root.sty.card
                            border.width: 1
                            border.color: dialHover.hovered ? root.sty.borderActive : root.sty.border
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 1
                                radius: 21
                                color: "transparent"
                                border.width: 1
                                border.color: root.sty.specTop
                                opacity: 0.45
                            }

                            Repeater {
                                model: 12
                                delegate: Item {
                                    required property int index
                                    anchors.fill: parent
                                    rotation: index * 30
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 3.5
                                        width: (parent.index % 3 === 0) ? 1.5 : 0.9
                                        height: (parent.index % 3 === 0) ? 3.8 : 2.1
                                        radius: 0.6
                                        color: (parent.index % 3 === 0) ? root.sty.accent : root.sty.textDim
                                        opacity: (parent.index % 3 === 0) ? 1.0 : 0.65
                                    }
                                }
                            }

                            Rectangle {
                                width: 2; height: 11; radius: 1
                                color: root.sty.text
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.verticalCenter
                                transform: Rotation {
                                    origin.x: 1; origin.y: 11
                                    angle: ((root.now.getHours() % 12) + root.now.getMinutes() / 60) * 30
                                }
                            }

                            Rectangle {
                                width: 1.5; height: 15; radius: 0.75
                                color: root.sty.accent
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.verticalCenter
                                transform: Rotation {
                                    origin.x: 0.75; origin.y: 15
                                    angle: (root.now.getMinutes() + root.now.getSeconds() / 60) * 6
                                }
                            }

                            Rectangle {
                                width: 1; height: 16; radius: 0.5
                                color: root.sty.dangerSolid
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
                                color: root.sty.accent
                                opacity: 0.18
                            }

                            Rectangle {
                                width: 3.6; height: 3.6; radius: 1.8
                                anchors.centerIn: parent
                                color: root.sty.accent
                            }
                        }
                    }

                    // 1: MATRIX BCD
                    Component {
                        id: bcdFaceComp
                        Rectangle {
                            id: bcdFace
                            anchors.fill: parent
                            radius: root.sty.rad(11)
                            color: root.sty.card
                            border.width: 1
                            border.color: dialHover.hovered ? root.sty.borderActive : root.sty.border
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }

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
                                        required property int index
                                        readonly property int colIdx: index
                                        readonly property int digitVal: bcdFace.bcdDigits[colIdx]
                                        spacing: 2.5

                                        Repeater {
                                            model: 4
                                            delegate: Rectangle {
                                                required property int index
                                                readonly property int bitMask: 1 << (3 - index)
                                                readonly property bool bitOn: (bcdCol.digitVal & bitMask) !== 0
                                                width: 4
                                                height: 4
                                                radius: 2
                                                color: bitOn
                                                       ? (bcdCol.colIdx >= 4 ? root.sty.dangerSolid : (bcdCol.colIdx >= 2 ? root.sty.accent : root.sty.text))
                                                       : root.sty.matrixOff
                                                Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.sty.dur(140) } }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 2: RADIAL ARC
                    Component {
                        id: radialFaceComp
                        Rectangle {
                            id: radialFace
                            anchors.fill: parent
                            radius: 22
                            color: root.sty.card
                            border.width: 1
                            border.color: dialHover.hovered ? root.sty.borderActive : root.sty.border
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }

                            readonly property real hProg: ((root.now.getHours() % 12) + root.now.getMinutes() / 60) / 12
                            readonly property real mProg: (root.now.getMinutes() + root.now.getSeconds() / 60) / 60
                            readonly property real sProg: root.now.getSeconds() / 60

                            Shape {
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer
                                antialiasing: true

                                ShapePath {
                                    strokeWidth: 2.2; strokeColor: root.sty.matrixOff; fillColor: "transparent"
                                    PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
                                }
                                ShapePath {
                                    strokeWidth: 2.2; strokeColor: root.sty.matrixOff; fillColor: "transparent"
                                    PathAngleArc { centerX: 22; centerY: 22; radiusX: 13; radiusY: 13; startAngle: -90; sweepAngle: 360 }
                                }
                                ShapePath {
                                    strokeWidth: 2.2; strokeColor: root.sty.matrixOff; fillColor: "transparent"
                                    PathAngleArc { centerX: 22; centerY: 22; radiusX: 9; radiusY: 9; startAngle: -90; sweepAngle: 360 }
                                }

                                ShapePath {
                                    strokeWidth: 2.2
                                    strokeColor: root.sty.dangerSolid
                                    fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                    PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: radialFace.sProg * 360 }
                                }
                                ShapePath {
                                    strokeWidth: 2.2; strokeColor: root.sty.accent; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                    PathAngleArc { centerX: 22; centerY: 22; radiusX: 13; radiusY: 13; startAngle: -90; sweepAngle: radialFace.mProg * 360 }
                                }
                                ShapePath {
                                    strokeWidth: 2.2; strokeColor: root.sty.text; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                    PathAngleArc { centerX: 22; centerY: 22; radiusX: 9; radiusY: 9; startAngle: -90; sweepAngle: radialFace.hProg * 360 }
                                }
                            }
                        }
                    }

                    // 3: GLYPH RING
                    Component {
                        id: glyphFaceComp
                        Rectangle {
                            id: glyphFace
                            anchors.fill: parent
                            radius: 22
                            color: root.sty.card
                            border.width: 1
                            border.color: dialHover.hovered ? root.sty.borderActive : root.sty.border
                            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }

                            readonly property int curStep: Math.floor(root.now.getSeconds() / 2.5)

                            Repeater {
                                model: 24
                                delegate: Item {
                                    id: tickDel
                                    required property int index
                                    anchors.fill: parent
                                    rotation: index * 15
                                    readonly property bool lit: index <= glyphFace.curStep

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 3
                                        width: (tickDel.index % 6 === 0) ? 2.4 : 1.6
                                        height: (tickDel.index % 6 === 0) ? 3.2 : 2.0
                                        radius: 1
                                        color: tickDel.lit
                                               ? (tickDel.index === glyphFace.curStep ? root.sty.dangerSolid : root.sty.accent)
                                               : root.sty.matrixOff
                                        Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.sty.dur(140) } }
                                    }
                                }
                            }

                            Rectangle {
                                width: 24; height: 24; radius: 12
                                anchors.centerIn: parent
                                color: root.sty.elevated
                                border.width: 1
                                border.color: root.sty.border

                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: root.pad2(root.currentHour)
                                    textFormat: Text.PlainText
                                    font.family: root.sty.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: root.sty.text
                                }
                            }
                        }
                    }

                    HoverHandler { id: dialHover; enabled: root.isCurrentTab }
                    WheelHandler {
                        enabled: root.isCurrentTab
                        onWheel: (wheel) => root.cycleClockFace(wheel.angleDelta.y > 0 ? -1 : 1)
                    }
                    MouseArea {
                        id: dialMouse
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (mouse) => root.cycleClockFace(mouse.button === Qt.RightButton ? -1 : 1)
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
                            text: root.timeStr
                            textFormat: Text.PlainText
                            font.family: root.sty.fontMono
                            font.pixelSize: 19
                            font.bold: true
                            font.letterSpacing: 0.4
                            font.features: ({ "tnum": 1 })
                            color: root.sty.text
                        }

                        Rectangle {
                            Layout.preferredHeight: 17
                            Layout.preferredWidth: phaseLbl.implicitWidth + 11
                            radius: root.sty.rad(6)
                            color: Qt.alpha(root.sunPhase.color, root.sty.isDark ? 0.16 : 0.12)
                            border.width: 1
                            border.color: Qt.alpha(root.sunPhase.color, root.sty.isDark ? 0.28 : 0.24)

                            Text {
                                id: phaseLbl
                                anchors.centerIn: parent
                                text: root.sunPhase.icon + " " + root.sunPhase.name
                                textFormat: Text.PlainText
                                font.family: root.sty.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: root.sunPhase.color
                            }
                        }
                    }

                    Text {
                        text: root.fullDateStr + "  ·  W" + root.isoWeek
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono
                        font.pixelSize: 8
                        font.letterSpacing: 0.3
                        color: root.sty.textDim
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Кнопка быстрого перехода в Pomodoro
                Rectangle {
                    Layout.preferredWidth: 50
                    Layout.preferredHeight: 44
                    radius: root.sty.rad(10)
                    color: pomoBtnHover.hovered ? Qt.alpha(root.sty.accent, root.sty.isDark ? 0.16 : 0.12) : root.sty.card
                    border.width: 1
                    border.color: pomoBtnHover.hovered ? root.sty.accent : root.sty.border
                    scale: pomoBtnMouse.pressed ? 0.94 : 1.0

                    Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "󰔟"
                            textFormat: Text.PlainText
                            font.family: root.sty.fontMono
                            font.pixelSize: 12
                            color: root.sty.accent
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "POMO"
                            textFormat: Text.PlainText
                            font.family: root.sty.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: root.sty.text
                        }
                    }
                    HoverHandler { id: pomoBtnHover; enabled: root.isCurrentTab }
                    MouseArea {
                        id: pomoBtnMouse
                        anchors.fill: parent
                        hoverEnabled: false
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
                    radius: root.sty.rad(8)
                    color: root.sty.card
                    border.width: 1
                    border.color: root.sty.border

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "󰍹 " + root.fmtScreenTime(root.screenTimeSec)
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.sty.text
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 68
                    Layout.preferredHeight: 25
                    radius: root.sty.rad(8)
                    color: root.hourlyChime ? root.sty.accent : root.sty.card
                    border.width: 1
                    border.color: root.hourlyChime ? root.sty.accent : root.sty.border
                    scale: chimeMouse.pressed ? 0.95 : 1.0

                    Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.hourlyChime ? "󰂚 CHIME" : "󰂛 MUTE"
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.hourlyChime ? root.sty.onAccent : root.sty.textDim
                    }
                    MouseArea {
                        id: chimeMouse
                        anchors.fill: parent
                        hoverEnabled: false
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
                    radius: root.sty.rad(8)
                    color: root.activeDrawer === "world" ? root.sty.accent : root.sty.card
                    border.width: 1
                    border.color: root.activeDrawer === "world" ? root.sty.accent : root.sty.border
                    scale: worldMouse.pressed ? 0.95 : 1.0

                    Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "󰖈 WORLD"
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.activeDrawer === "world" ? root.sty.onAccent : root.sty.text
                    }
                    MouseArea {
                        id: worldMouse
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "world" ? "" : "world")
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 70
                    Layout.preferredHeight: 25
                    radius: root.sty.rad(8)
                    color: root.activeDrawer === "alarm" ? root.sty.accent : (root.alarmActive ? root.sty.warningSolid : root.sty.card)
                    border.width: 1
                    border.color: root.activeDrawer === "alarm" ? root.sty.accent : (root.alarmActive ? root.sty.warningSolid : root.sty.border)
                    scale: alarmBtnMouse.pressed ? 0.95 : 1.0

                    Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.alarmActive ? ("󰀠 " + Math.ceil(root.alarmLeftSec / 60) + "m") : "󰀠 ALARM"
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: (root.activeDrawer === "alarm" || root.alarmActive) ? root.sty.onAccent : root.sty.text
                    }
                    MouseArea {
                        id: alarmBtnMouse
                        anchors.fill: parent
                        hoverEnabled: false
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "alarm" ? "" : "alarm")
                    }
                }
            }

            // =================================================================
            // ЛЕНИВАЯ ВЫДВИЖНАЯ ПАНЕЛЬ: МИРОВОЕ ВРЕМЯ ИЛИ БЫСТРЫЙ БУДИЛЬНИК
            // =================================================================
            Loader {
                id: drawerLoader
                Layout.fillWidth: true
                Layout.preferredHeight: active ? 46 : 0
                active: root.isCurrentTab && root.activeDrawer !== ""
                visible: active
                sourceComponent: root.activeDrawer === "world"
                                 ? worldDrawerComp
                                 : (root.activeDrawer === "alarm" ? alarmDrawerComp : null)
            }

            Component {
                id: worldDrawerComp
                Rectangle {
                    radius: root.sty.rad(10)
                    color: root.sty.trackBg
                    border.width: 1
                    border.color: root.sty.borderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.gridGap
                        spacing: root.gridGap

                        Repeater {
                            model: root.worldZones
                            delegate: Rectangle {
                                id: wzCard
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: root.sty.rad(7)
                                color: root.sty.card
                                border.width: 1
                                border.color: root.sty.borderSubtle

                                readonly property string zoneTime: root.getWorldTime(modelData.tz, modelData.offset)

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 1.5

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: wzCard.modelData.city
                                        textFormat: Text.PlainText
                                        font.family: root.sty.fontMono
                                        font.pixelSize: 7
                                        color: root.sty.textDim
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: wzCard.zoneTime
                                        textFormat: Text.PlainText
                                        font.family: root.sty.fontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.features: ({ "tnum": 1 })
                                        color: root.sty.text
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Component {
                id: alarmDrawerComp
                Rectangle {
                    radius: root.sty.rad(10)
                    color: root.sty.trackBg
                    border.width: 1
                    border.color: root.sty.borderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.gridGap
                        spacing: root.gridGap

                        Text {
                            Layout.leftMargin: 4
                            Layout.rightMargin: 2
                            text: root.alarmActive
                                  ? (Math.floor(root.alarmLeftSec / 60) + ":" + root.pad2(root.alarmLeftSec % 60))
                                  : "TIMER"
                            textFormat: Text.PlainText
                            font.family: root.sty.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: root.alarmActive ? root.sty.warning : root.sty.textDim
                        }

                        Repeater {
                            model: root.alarmPresets
                            delegate: Rectangle {
                                id: presetBtn
                                required property int modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: root.sty.rad(7)
                                color: presetHover.hovered ? Qt.alpha(root.sty.accent, root.sty.isDark ? 0.18 : 0.13) : root.sty.card
                                border.width: 1
                                border.color: presetHover.hovered ? root.sty.accent : root.sty.borderSubtle
                                scale: presetMouse.pressed ? 0.95 : 1.0

                                Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                                Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: "+" + presetBtn.modelData + "m"
                                    textFormat: Text.PlainText
                                    font.family: root.sty.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: root.sty.accent
                                }
                                HoverHandler { id: presetHover; enabled: root.isCurrentTab }
                                MouseArea {
                                    id: presetMouse
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.startQuickAlarm(presetBtn.modelData)
                                }
                            }
                        }

                        Rectangle {
                            visible: root.alarmActive
                            Layout.preferredWidth: 54
                            Layout.fillHeight: true
                            radius: root.sty.rad(7)
                            color: root.sty.dangerSolid
                            scale: stopMouse.pressed ? 0.95 : 1.0
                            Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: root.sty.easeStd } }

                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "STOP"
                                textFormat: Text.PlainText
                                font.family: root.sty.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: "#FFFFFF"
                            }
                            MouseArea {
                                id: stopMouse
                                anchors.fill: parent
                                hoverEnabled: false
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.stopQuickAlarm()
                            }
                        }
                    }
                }
            }
        }
    }
}
