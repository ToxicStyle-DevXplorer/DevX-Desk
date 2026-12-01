import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "clock"
    property string icon: "󰥔"
    property string label: "CLOCK"
    property bool expanded: false
    property real expandedHeight: 164
    property date now: new Date()

    signal requestCollapse()
    signal requestSwitchFilter(string targetFilterId)
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs)

    // --- Настройки пользователя (можно привязать к SystemState при желании) ---
    property int bedtimeHour: 23
    property int bedtimeMinute: 30
    property string progressMode: "day" // "day" или "year"

    // --- Внутренние состояния ---
    property int screenTimeSec: 0
    property string screenTimeDate: ""
    property int postureSecCounter: 0
    property bool postureAlertActive: false
    property bool ntpSynced: true
    property bool moonHovered: false

    // --- Вычисляемые метрики ---
    readonly property int currentHour: now.getHours()
    readonly property int currentMin: now.getMinutes()
    readonly property int currentSec: now.getSeconds()

    // ISO-8601 номер недели
    readonly property int isoWeek: {
        let d = new Date(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()));
        let dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        let yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }

    // Прогресс суток (0.0 .. 1.0)
    readonly property real dayProgress: (currentHour * 3600 + currentMin * 60 + currentSec) / 86400.0

    // Прогресс года (0.0 .. 1.0)
    readonly property real yearProgress: {
        let start = new Date(now.getFullYear(), 0, 1);
        let end = new Date(now.getFullYear() + 1, 0, 1);
        return Math.max(0, Math.min(1, (now - start) / (end - start)));
    }

    // Астрономическая фаза дня (синхронизируется с WeatherFilter / SystemState)
    readonly property var sunPhase: {
        let cond = (SystemState.weatherCond || "").toLowerCase();
        let h = currentHour;
        if (h >= 5 && h < 8)   return { icon: "󰖜", name: "SUNRISE", isNight: false };
        if (h >= 8 && h < 17)  return { icon: "󰖙", name: "ZENITH",  isNight: false };
        if (h >= 17 && h < 20) return { icon: "󰖛", name: "SUNSET",  isNight: false };
        return { icon: "󰖔", name: "NIGHT", isNight: true };
    }

    // Проверка приближения ко сну (за 30 минут до bedtimeHour:bedtimeMinute)
    readonly property bool isBedtimeSoon: {
        let nowTotalMin = currentHour * 60 + currentMin;
        let bedTotalMin = bedtimeHour * 60 + bedtimeMinute;
        let diff = bedTotalMin - nowTotalMin;
        if (diff < -720) diff += 1440; // переход через полночь
        return diff >= 0 && diff <= 30;
    }

    // Акцентный цвет с учётом Bedtime Alert
    readonly property color clockAccentColor: isBedtimeSoon ? "#F59E0B" : Theme.accentPrimary

    // Критический разряд батареи (< 15% и не заряжается)
    readonly property bool isLowBattery: {
        let st = (SystemState.batteryStatus || "").toLowerCase();
        let charging = (st.indexOf("charg") !== -1 && st.indexOf("discharg") === -1);
        return SystemState.batteryPercent > 0 && SystemState.batteryPercent < 15 && !charging;
    }

    // Прогноз оставшихся минут при низком заряде (~3.2 мин на 1% как базовый профиль)
    readonly property int estimatedMinutesLeft: Math.max(1, Math.round(SystemState.batteryPercent * 3.2))

    // Форматирование Screen Time (Xh Ym)
    readonly property string formattedScreenTime: {
        let h = Math.floor(screenTimeSec / 3600);
        let m = Math.floor((screenTimeSec % 3600) / 60);
        return h + "h " + (m < 10 ? "0" + m : m) + "m";
    }

    // Расчёт 3 циклов сна (+15 мин на засыпание + 4.5ч / 6.0ч / 7.5ч)
    readonly property var sleepCycles: {
        let baseMs = now.getTime() + 15 * 60000;
        let c1 = new Date(baseMs + 270 * 60000); // 4.5ч (3 цикла)
        let c2 = new Date(baseMs + 360 * 60000); // 6.0ч (4 цикла)
        let c3 = new Date(baseMs + 450 * 60000); // 7.5ч (5 циклов)
        return [
            { label: "3 CYC", time: Qt.formatTime(c1, "HH:mm") },
            { label: "4 CYC", time: Qt.formatTime(c2, "HH:mm") },
            { label: "5 CYC", time: Qt.formatTime(c3, "HH:mm") }
        ];
    }

    function onMiddleAction() {
        SystemState.toggleControlCenter();
    }

    function saveClockCache() {
        let payload = JSON.stringify({
            date: root.screenTimeDate,
            screenTimeSec: root.screenTimeSec
        });
        Quickshell.execDetached(["python3", "-c",
            "import sys, os; p = os.path.expanduser('~/.cache/devx-clock.json'); open(p, 'w').write(sys.argv[1])",
            payload
        ]);
    }

    // Загрузка Screen Time за текущие сутки
    Process {
        id: loadClockProc
        command: ["sh", "-c", "cat '$1' 2>/dev/null || echo '{}'", "sh", Quickshell.env("HOME") + "/.cache/devx-clock.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let today = Qt.formatDate(new Date(), "yyyy-MM-dd");
                root.screenTimeDate = today;
                try {
                    let d = JSON.parse(text);
                    if (d.date === today && d.screenTimeSec !== undefined) {
                        root.screenTimeSec = Number(d.screenTimeSec);
                    }
                } catch (e) {}
            }
        }
    }

    // Проверка синхронизации NTP через timedatectl
    Process {
        id: ntpCheckProc
        command: ["sh", "-c", "timedatectl show -p NTPSynchronized --value 2>/dev/null || echo yes"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.ntpSynced = (text.trim() === "yes");
            }
        }
    }

    // Секундный тик для Screen Time и трекера осанки (45 мин = 2700 сек)
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            let today = Qt.formatDate(root.now, "yyyy-MM-dd");
            if (root.screenTimeDate !== "" && root.screenTimeDate !== today) {
                root.screenTimeDate = today;
                root.screenTimeSec = 0;
            }
            root.screenTimeSec++;
            root.postureSecCounter++;

            if (root.screenTimeSec % 60 === 0) {
                root.saveClockCache();
            }

            // Каждые 45 минут — импульс осанки
            if (root.postureSecCounter >= 2700) {
                root.postureSecCounter = 0;
                root.postureAlertActive = true;
                postureClearTimer.restart();
                root.requestBurst("󰞌", "POSTURE", "#38BDF8", 4500);
            }
        }
    }

    Timer {
        id: postureClearTimer
        interval: 10000
        onTriggered: root.postureAlertActive = false
    }

    Timer {
        interval: 600000 // раз в 10 минут
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!ntpCheckProc.running) ntpCheckProc.running = true;
        }
    }

    Component.onCompleted: {
        loadClockProc.running = true;
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (С КРУГОВЫМ ПРОГРЕССОМ МИНУТ И ПРИОРИТЕТОМ БАТАРЕИ)
    // =========================================================================
    property Component compactView: Row {
        spacing: 6

        // Круговой прогресс текущей минуты (клик -> PomoFilter)
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 14
            height: 14

            Canvas {
                id: miniRing
                anchors.fill: parent
                property real progress: root.currentSec / 60.0
                onProgressChanged: requestPaint()

                onPaint: {
                    let ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    let cx = width / 2, cy = height / 2, r = 5.5;

                    ctx.strokeStyle = Theme.bgElevated;
                    ctx.lineWidth = 2;
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                    ctx.stroke();

                    ctx.strokeStyle = root.clockAccentColor;
                    ctx.lineWidth = 2;
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * progress);
                    ctx.stroke();
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.requestSwitchFilter("pomo")
            }
        }

        // Время
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatTime(root.now, SystemState.cfgTime24h ? "HH:mm:ss" : "hh:mm AP")
            font.family: Theme.fontMono
            font.pixelSize: 11
            font.bold: true
            color: root.isBedtimeSoon ? "#FCD34D" : Theme.textPrimary
        }

        // Фаза солнца/луны (клик -> WeatherFilter)
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.sunPhase.icon
            font.family: Theme.fontMono
            font.pixelSize: 11
            color: root.clockAccentColor
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.requestSwitchFilter("weather")
            }
        }

        // Предупреждение NTP (если рассинхрон)
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.ntpSynced
            text: "󰀦"
            font.family: Theme.fontMono
            font.pixelSize: 11
            color: "#F43F5E"
        }

        // Приоритет при разряде батареи (< 15%)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.isLowBattery
            height: 15
            width: lowBatTxt.implicitWidth + 8
            radius: 4
            color: Qt.rgba(0.96, 0.25, 0.37, 0.22)
            border.width: 1
            border.color: "#F43F5E"

            Text {
                id: lowBatTxt
                anchors.centerIn: parent
                text: "󰂃 ~" + root.estimatedMinutesLeft + "m"
                font.family: Theme.fontMono
                font.pixelSize: 8
                font.bold: true
                color: "#FCA5A5"
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (ПОЛНЫЙ ДАШБОРД ВРЕМЕНИ И РИТМОВ)
    // =========================================================================
    property Component expandedView: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 6

            // Верхний блок: Крупные часы + Круговой прогресс минут + Кнопка Control Center
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // Интерактивное кольцо минут (клик -> переход в PomoFilter)
                Item {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 42

                    Canvas {
                        id: bigMinuteRing
                        anchors.fill: parent
                        property real progress: root.currentSec / 60.0
                        onProgressChanged: requestPaint()

                        onPaint: {
                            let ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            let cx = width / 2, cy = height / 2, r = 17;

                            ctx.strokeStyle = Theme.bgElevated;
                            ctx.lineWidth = 3;
                            ctx.beginPath();
                            ctx.arc(cx, cy, r, 0, Math.PI * 2);
                            ctx.stroke();

                            ctx.strokeStyle = root.clockAccentColor;
                            ctx.lineWidth = 3;
                            ctx.lineCap = "round";
                            ctx.beginPath();
                            ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * progress);
                            ctx.stroke();
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: root.currentSec < 10 ? ("0" + root.currentSec) : root.currentSec
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        color: root.clockAccentColor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.requestSwitchFilter("pomo")
                    }
                }

                // Время + Дата + ISO Week
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        spacing: 6
                        Text {
                            text: Qt.formatTime(root.now, SystemState.cfgTime24h ? "HH:mm:ss" : "hh:mm:ss AP")
                            font.family: Theme.fontMono
                            font.pixelSize: 20
                            font.bold: true
                            color: root.isBedtimeSoon ? "#FCD34D" : Theme.textPrimary
                        }

                        // Бейдж ISO Week (W48)
                        Rectangle {
                            height: 16
                            width: weekTxt.implicitWidth + 8
                            radius: 4
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: Theme.borderDefault
                            Text {
                                id: weekTxt
                                anchors.centerIn: parent
                                text: "W" + root.isoWeek
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: root.clockAccentColor
                            }
                        }

                        // Предупреждение NTP
                        Rectangle {
                            visible: !root.ntpSynced
                            height: 16
                            width: ntpTxt.implicitWidth + 8
                            radius: 4
                            color: Qt.rgba(0.96, 0.25, 0.37, 0.2)
                            border.width: 1
                            border.color: "#F43F5E"
                            Text {
                                id: ntpTxt
                                anchors.centerIn: parent
                                text: "󰀦 NTP DESYNC"
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                font.bold: true
                                color: "#FCA5A5"
                            }
                        }
                    }

                    RowLayout {
                        spacing: 6
                        Text {
                            text: Qt.formatDate(root.now, "dddd, d MMMM yyyy")
                            font.family: Theme.fontDisplay
                            font.pixelSize: 10
                            color: Theme.textSecondary
                        }

                        Text {
                            visible: root.isBedtimeSoon
                            text: "• BEDTIME SOON"
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: "#F59E0B"
                        }
                    }
                }

                // Кнопка Control Center
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 88
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: "CONTROL"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.clockAccentColor
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.requestCollapse();
                            SystemState.toggleControlCenter();
                        }
                    }
                }
            }

            // Средний ряд: Фаза солнца/луны + Screen Time + Осанка + Батарея
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                // Карточка фазы солнца/луны (клик -> WeatherFilter, hover -> Калькулятор циклов сна)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 7
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: root.moonHovered ? root.clockAccentColor : Theme.borderDefault

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 7
                        spacing: 5

                        Text {
                            text: root.sunPhase.icon
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: root.clockAccentColor
                        }
                        Column {
                            spacing: 0
                            Text {
                                text: root.sunPhase.name
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: Theme.textPrimary
                            }
                            Text {
                                text: "HOVER SLEEP"
                                font.family: Theme.fontMono
                                font.pixelSize: 6
                                color: Theme.textSecondary
                            }
                        }
                    }

                    HoverHandler {
                        onHoveredChanged: root.moonHovered = hovered
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.requestSwitchFilter("weather")
                    }
                }

                // Карточка Screen Time за сутки
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 7
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 7
                        spacing: 5

                        Text {
                            text: "󰍹"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: Theme.accentPrimary
                        }
                        Column {
                            spacing: 0
                            Text {
                                text: root.formattedScreenTime
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: Theme.textPrimary
                            }
                            Text {
                                text: "SCREEN TODAY"
                                font.family: Theme.fontMono
                                font.pixelSize: 6
                                color: Theme.textSecondary
                            }
                        }
                    }
                }

                // Карточка осанки (таймер 45m) или остатка батареи (<15%)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 7
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: root.isLowBattery ? "#F43F5E" : (root.postureAlertActive ? "#38BDF8" : Theme.borderDefault)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 7
                        spacing: 5

                        Text {
                            text: root.isLowBattery ? "󰂃" : "󰞌"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: root.isLowBattery ? "#F43F5E" : "#38BDF8"
                        }
                        Column {
                            spacing: 0
                            Text {
                                text: root.isLowBattery
                                      ? ("~" + root.estimatedMinutesLeft + " MIN LEFT")
                                      : (Math.max(0, 45 - Math.floor(root.postureSecCounter / 60)) + "m POSTURE")
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: root.isLowBattery ? "#FCA5A5" : Theme.textPrimary
                            }
                            Text {
                                text: root.isLowBattery ? (SystemState.batteryPercent + "% CRITICAL") : "45M CYCLE"
                                font.family: Theme.fontMono
                                font.pixelSize: 6
                                color: Theme.textSecondary
                            }
                        }
                    }
                }
            }

            // Всплывающая полоса калькулятора циклов сна (при наведении на фазу солнца/луны)
            Rectangle {
                visible: root.moonHovered
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                radius: 6
                color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.14)
                border.width: 1
                border.color: root.clockAccentColor

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    Text {
                        text: "󰒲 WAKE UP (+15m):"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: root.clockAccentColor
                    }

                    Repeater {
                        model: root.sleepCycles
                        delegate: Text {
                            text: modelData.time + " (" + modelData.label + ")"
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Нижний 2px прогресс-бар дня / года (клик переключает DAY <-> YEAR)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: root.progressMode === "day" ? "DAY PROGRESS (CLICK TO SWITCH YEAR)" : "YEAR PROGRESS (CLICK TO SWITCH DAY)"
                        font.family: Theme.fontMono
                        font.pixelSize: 7
                        color: Theme.textSecondary
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        property real pct: (root.progressMode === "day" ? root.dayProgress : root.yearProgress) * 100
                        text: pct.toFixed(1) + "%"
                        font.family: Theme.fontMono
                        font.pixelSize: 7
                        font.bold: true
                        color: root.clockAccentColor
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 2
                    radius: 1
                    color: Theme.bgElevated

                    Rectangle {
                        width: parent.width * (root.progressMode === "day" ? root.dayProgress : root.yearProgress)
                        height: parent.height
                        radius: 1
                        color: root.clockAccentColor
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.topMargin: -6
                        anchors.bottomMargin: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.progressMode = (root.progressMode === "day" ? "year" : "day")
                    }
                }
            }
        }
    }
}