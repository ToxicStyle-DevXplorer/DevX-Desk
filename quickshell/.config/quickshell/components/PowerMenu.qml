import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: powerWindow

    readonly property bool isFullOpen: SystemState.powerMenuOpen
    readonly property bool isMiniBadge: !SystemState.powerMenuOpen && timerArmed

    visible: isFullOpen || isMiniBadge || deckStage.opacity > 0.01
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isFullOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    mask: Region {
        item: powerWindow.isFullOpen ? fullHitbox : miniPill
    }

    // =========================================================================
    // СОСТОЯНИЕ КОЛОДЫ, ТАЙМЕРОВ И ЖИВОЙ ТЕЛЕМЕТРИИ
    // =========================================================================
    property int actionIndex: 0
    property int timerIndex: 0

    property int outgoingActionIndex: 0
    property int flipDirection: 1 // -1 влево, 1 вправо

    property bool timerArmed: false
    property int armedActionIndex: 0
    property int armedTimerIndex: 0
    property int totalSeconds: 0
    property int remainingSeconds: 0
    property bool finalTenTriggered: false
    property bool waitingForDownloads: false

    // Анимационные и интерактивные состояния
    property real logoSpinAngle: 0
    property real dragOffsetX: 0
    property bool isDraggingCard: false
    property real clockTick: 0

    // Телеметрия сессии (обновляется при открытии и клике по реактору)
    property string hostKernelInfo: "Wayland · Linux"
    property int activeWindowsCount: 0
    property string powerSourceLabel: "AC"

    readonly property var actions: [
        {
            "id": "lock",
            "icon": "\uDB80\uDF3E",
            "label": "Lock Session",
            "tag": "SECURITY",
            "proto": "PAM · WAYLAND",
            "impact": "RAM & active windows preserved",
            "desc": "Lock the current Wayland session immediately and require user authentication.",
            "tint": Theme.accentPrimary
        },
        {
            "id": "suspend",
            "icon": "\uDB81\uDD94",
            "label": "Suspend to RAM",
            "tag": "SLEEP MODE",
            "proto": "ACPI S3 / S2IDLE",
            "impact": "Low-power state · Instant resume",
            "desc": "Freeze active processes in memory and transition hardware into low-power sleep.",
            "tint": "#38BDF8"
        },
        {
            "id": "reboot",
            "icon": "\uDB81\uDF09",
            "label": "Reboot System",
            "tag": "RESTART",
            "proto": "SYSTEMD REBOOT",
            "impact": "Reloads kernel & system services",
            "desc": "Gracefully terminate all open windows and restart the operating system.",
            "tint": "#FACC15"
        },
        {
            "id": "poweroff",
            "icon": "\uDB81\uDC25",
            "label": "Power Off",
            "tag": "SHUTDOWN",
            "proto": "ACPI S5 HALT",
            "impact": "Full hardware power cutoff",
            "desc": "Close all active tasks, sync filesystems, and power down hardware completely.",
            "tint": "#FF4D6D"
        },
        {
            "id": "logout",
            "icon": "\uDB80\uDF43",
            "label": "Log Out",
            "tag": "HYPRLAND",
            "proto": "COMPOSITOR EXIT",
            "impact": "Ends GUI session · Keeps system up",
            "desc": "Exit the Hyprland Wayland compositor and return to the display manager.",
            "tint": "#C084FC"
        }
    ]

    readonly property var timerModes: [
        { "id": "now",      "num": "01.", "title": "Execute immediately",       "chip": "NOW",   "seconds": 0 },
        { "id": "15m",      "num": "02.", "title": "Schedule in 15 minutes",    "chip": "15:00", "seconds": 15 * 60 },
        { "id": "30m",      "num": "03.", "title": "Schedule in 30 minutes",    "chip": "30:00", "seconds": 30 * 60 },
        { "id": "1h",       "num": "04.", "title": "Schedule in 1 hour",        "chip": "60:00", "seconds": 60 * 60 },
        { "id": "after_dl", "num": "05.", "title": "Wait for active downloads", "chip": "QUEUE", "seconds": -1 }
    ]

    readonly property int activeCardIdx: timerArmed ? armedActionIndex : actionIndex
    readonly property int activeTimerIdx: timerArmed ? armedTimerIndex : timerIndex
    readonly property var currentAction: actions[activeCardIdx]
    readonly property var outgoingAction: actions[outgoingActionIndex]
    readonly property var currentTimer: timerModes[activeTimerIdx]
    readonly property bool isCriticalTen: timerArmed && !waitingForDownloads && remainingSeconds > 0 && remainingSeconds <= 10
    readonly property color currentAccent: isCriticalTen ? "#FF4D6D" : currentAction.tint

    readonly property real timerProgress: {
        if (!timerArmed) return (activeCardIdx + 1) / actions.length;
        if (waitingForDownloads) return 1.0;
        if (totalSeconds <= 0) return 0.0;
        return Math.max(0.0, Math.min(1.0, remainingSeconds / totalSeconds));
    }

    // =========================================================================
    // ТЕЛЕМЕТРИЯ ОКРУЖЕНИЯ (ХОСТ, ОКНА HYPRLAND, ПИТАНИЕ)
    // =========================================================================
    Process {
        id: sessionTelemetryProc
        command: ["sh", "-c",
            "HOST=$(uname -n 2>/dev/null || echo host); " +
            "KREL=$(uname -r 2>/dev/null | cut -d'-' -f1); " +
            "WINS=$(command -v hyprctl >/dev/null && hyprctl clients -j 2>/dev/null | grep -c '\"address\"' || echo 0); " +
            "AC=$(cat /sys/class/power_supply/AC*/online /sys/class/power_supply/ADP*/online 2>/dev/null | head -n1); " +
            "printf '%s|%s|%s|%s\\n' \"$HOST\" \"$KREL\" \"$WINS\" \"${AC:-1}\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let parts = text.trim().split("|");
                if (parts.length >= 4) {
                    powerWindow.hostKernelInfo = parts[0] + " · Linux " + parts[1];
                    powerWindow.activeWindowsCount = parseInt(parts[2], 10) || 0;
                    powerWindow.powerSourceLabel = (parts[3].trim() === "1") ? "AC POWER" : "BATTERY";
                }
            }
        }
    }

    function spinReactorLogo(stepDeg) {
        let step = stepDeg || 360;
        glyphSpinAnim.from = powerWindow.logoSpinAngle;
        glyphSpinAnim.to = powerWindow.logoSpinAngle + step;
        glyphSpinAnim.restart();
    }

    function refreshTelemetry() {
        spinReactorLogo(360);
        clockTick++;
        if (!sessionTelemetryProc.running) sessionTelemetryProc.running = true;
    }

    NumberAnimation {
        id: glyphSpinAnim
        target: powerWindow
        property: "logoSpinAngle"
        duration: 460
        easing.type: Easing.OutBack
    }

    function flipCard(delta) {
        if (timerArmed) return;
        outgoingActionIndex = actionIndex;
        flipDirection = delta;
        actionIndex = (actionIndex + delta + actions.length) % actions.length;
        spinReactorLogo(delta * 180);
        heroIconPop.restart();
        deckFlipAnim.restart();
    }

    function jumpToCard(targetIdx) {
        if (timerArmed || targetIdx === actionIndex || targetIdx < 0 || targetIdx >= actions.length) return;
        outgoingActionIndex = actionIndex;
        flipDirection = targetIdx > actionIndex ? 1 : -1;
        actionIndex = targetIdx;
        spinReactorLogo(flipDirection * 180);
        heroIconPop.restart();
        deckFlipAnim.restart();
    }

    function formatDigitalTime(sec) {
        let s = Math.max(0, Math.floor(sec));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        let rem = s % 60;
        let pad = (n) => (n < 10 ? "0" + n : "" + n);
        if (h > 0) return h + ":" + pad(m) + ":" + pad(rem);
        return pad(m) + ":" + pad(rem);
    }

    function formatEtaClock(offsetSec, tickDep) {
        if (offsetSec < 0) return "ON QUEUE END";
        if (offsetSec === 0) return "IMMEDIATE";
        let d = new Date(Date.now() + offsetSec * 1000);
        let pad = (n) => (n < 10 ? "0" + n : "" + n);
        return "AT " + pad(d.getHours()) + ":" + pad(d.getMinutes());
    }

    function formatCompactBadge(sec) {
        let s = Math.max(0, Math.floor(sec));
        if (s >= 60) return formatDigitalTime(s);
        return s + "s";
    }

    function activeDownloadsCount() {
        return (typeof SystemState !== "undefined" && SystemState && typeof SystemState.torrentActiveCount !== "undefined")
               ? (Number(SystemState.torrentActiveCount) || 0) : 0;
    }

    function safeCpuUsage() {
        return (typeof SystemState !== "undefined" && SystemState && typeof SystemState.cpuUsage !== "undefined")
               ? (Number(SystemState.cpuUsage) || 0) : 0;
    }

    function safeRamPercent() {
        return (typeof SystemState !== "undefined" && SystemState && typeof SystemState.ramPercent !== "undefined")
               ? (Number(SystemState.ramPercent) || 0) : 0;
    }

    function safeBatteryPercent() {
        return (typeof SystemState !== "undefined" && SystemState && typeof SystemState.batteryPercent !== "undefined")
               ? (Number(SystemState.batteryPercent) || -1) : -1;
    }

    function startOrExecute() {
        let act = actions[actionIndex];
        let tMode = timerModes[timerIndex];
        if (!act || !tMode) return;

        spinReactorLogo(360);

        if (tMode.seconds === 0) {
            timerArmed = false;
            SystemState.powerMenuOpen = false;
            SystemState.runPowerAction(act.id);
            return;
        }

        armedActionIndex = actionIndex;
        armedTimerIndex = timerIndex;
        finalTenTriggered = false;

        if (tMode.id === "after_dl") {
            if (activeDownloadsCount() > 0) {
                waitingForDownloads = true;
                totalSeconds = 10;
                remainingSeconds = 10;
            } else {
                waitingForDownloads = false;
                totalSeconds = 10;
                remainingSeconds = 10;
                finalTenTriggered = true;
            }
        } else {
            waitingForDownloads = false;
            totalSeconds = tMode.seconds;
            remainingSeconds = tMode.seconds;
        }

        timerArmed = true;

        if (waitingForDownloads || remainingSeconds > 10) {
            SystemState.powerMenuOpen = false;
        }
    }

    function abortTimer() {
        timerArmed = false;
        waitingForDownloads = false;
        finalTenTriggered = false;
        remainingSeconds = 0;
        totalSeconds = 0;
        spinReactorLogo(-360);
    }

    onIsFullOpenChanged: {
        if (isFullOpen) {
            if (timerArmed) {
                actionIndex = armedActionIndex;
                timerIndex = armedTimerIndex;
            } else {
                actionIndex = 0;
            }
            dragOffsetX = 0;
            isDraggingCard = false;
            outgoingCard.opacity = 0.0;
            clockTick++;
            if (!sessionTelemetryProc.running) sessionTelemetryProc.running = true;
            heroIconPop.restart();
            deckScope.forceActiveFocus();
        }
    }

    // Периодическое обновление часов ETA пока открыто меню
    Timer {
        interval: 5000
        running: powerWindow.isFullOpen
        repeat: true
        onTriggered: {
            powerWindow.clockTick++;
            if (!sessionTelemetryProc.running) sessionTelemetryProc.running = true;
        }
    }

    // Импульсная анимация иконки активного действия
    SequentialAnimation {
        id: heroIconPop
        NumberAnimation {
            target: heroEmblem
            property: "scale"
            from: 0.72
            to: 1.08
            duration: 180
            easing.type: Easing.OutBack
        }
        NumberAnimation {
            target: heroEmblem
            property: "scale"
            to: 1.0
            duration: 140
            easing.type: Easing.OutCubic
        }
    }

    // Анимация смахивания верхней карты и пружинного подъёма следующей из колоды
    ParallelAnimation {
        id: deckFlipAnim

        NumberAnimation {
            target: outgoingCard
            property: "opacity"
            from: 0.96
            to: 0.0
            duration: 260
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: outgoingCard
            property: "x"
            from: powerWindow.dragOffsetX
            to: powerWindow.flipDirection * 240
            duration: 280
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: outgoingCard
            property: "rotation"
            from: powerWindow.dragOffsetX * 0.04
            to: powerWindow.flipDirection * 11
            duration: 280
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: outgoingCard
            property: "scale"
            from: 1.0
            to: 0.92
            duration: 280
            easing.type: Easing.OutQuint
        }

        NumberAnimation {
            target: frontCard
            property: "y"
            from: 14
            to: 0
            duration: 320
            easing.type: Easing.OutBack
        }
        NumberAnimation {
            target: frontCard
            property: "scale"
            from: 0.94
            to: 1.0
            duration: 320
            easing.type: Easing.OutBack
        }
        NumberAnimation {
            target: frontCard
            property: "opacity"
            from: 0.65
            to: 1.0
            duration: 200
            easing.type: Easing.OutCubic
        }

        SequentialAnimation {
            NumberAnimation {
                target: deckCard2
                property: "y"
                to: 5
                duration: 130
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: deckCard2
                property: "y"
                to: 9
                duration: 220
                easing.type: Easing.OutBack
            }
        }
    }

    Timer {
        id: countdownTicker
        interval: 1000
        running: powerWindow.timerArmed
        repeat: true
        onTriggered: {
            if (!powerWindow.timerArmed) return;

            if (powerWindow.waitingForDownloads) {
                if (powerWindow.activeDownloadsCount() <= 0) {
                    powerWindow.waitingForDownloads = false;
                    powerWindow.totalSeconds = 10;
                    powerWindow.remainingSeconds = 10;
                    powerWindow.finalTenTriggered = true;
                    SystemState.powerMenuOpen = true;
                }
                return;
            }

            if (powerWindow.remainingSeconds > 1) {
                powerWindow.remainingSeconds--;
                if (powerWindow.remainingSeconds <= 10 && !powerWindow.finalTenTriggered) {
                    powerWindow.finalTenTriggered = true;
                    SystemState.powerMenuOpen = true;
                }
            } else {
                let targetId = powerWindow.actions[powerWindow.armedActionIndex].id;
                powerWindow.abortTimer();
                SystemState.powerMenuOpen = false;
                SystemState.runPowerAction(targetId);
            }
        }
    }

    // =========================================================================
    // 1. ПЛАВАЮЩАЯ HUD-ПИЛЮЛЯ У BAR.QML (КОГДА ЗАПУЩЕН ОТЛОЖЕННЫЙ ТАЙМЕР)
    // =========================================================================
    Item {
        id: miniPill
        x: 52
        y: powerWindow.isMiniBadge ? 12 : 4
        width: miniRow.implicitWidth + 24
        height: 32
        z: 30

        visible: powerWindow.isMiniBadge || opacity > 0.02
        opacity: powerWindow.isMiniBadge ? 1.0 : 0.0
        scale: powerWindow.isMiniBadge ? (miniMouse.pressed ? 0.93 : (miniMouse.containsMouse ? 1.03 : 1.0)) : 0.85

        Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

        // Мягкое свечение под пилюлей
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 18
            color: miniMouse.containsMouse ? "#FF4D6D" : powerWindow.currentAccent
            opacity: powerWindow.isCriticalTen ? 0.28 : 0.14
            z: -1

            SequentialAnimation on opacity {
                running: powerWindow.isMiniBadge && powerWindow.isCriticalTen
                loops: Animation.Infinite
                NumberAnimation { to: 0.36; duration: 350 }
                NumberAnimation { to: 0.12; duration: 350 }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: Theme.bgBase
            border.width: 1
            border.color: miniMouse.containsMouse ? "#FF4D6D" : powerWindow.currentAccent
            clip: true

            Behavior on border.color { ColorAnimation { duration: 140 } }

            Row {
                id: miniRow
                anchors.centerIn: parent
                spacing: 7

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: miniMouse.containsMouse ? "✕" : powerWindow.currentAction.icon
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: miniMouse.containsMouse
                    color: miniMouse.containsMouse ? "#FF4D6D" : powerWindow.currentAccent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: miniMouse.containsMouse
                          ? "ABORT"
                          : (powerWindow.waitingForDownloads
                             ? ("DL:" + powerWindow.activeDownloadsCount())
                             : powerWindow.formatCompactBadge(powerWindow.remainingSeconds))
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.textPrimary
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 2.5
                color: Theme.bgElevated

                Rectangle {
                    width: parent.width * powerWindow.timerProgress
                    height: parent.height
                    color: powerWindow.currentAccent
                    Behavior on width { NumberAnimation { duration: 900; easing.type: Easing.Linear } }
                }
            }

            MouseArea {
                id: miniMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        SystemState.powerMenuOpen = true;
                    } else {
                        powerWindow.abortTimer();
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. ЦЕНТРАЛЬНАЯ СЦЕНА КОЛОДЫ КАРТ
    // =========================================================================
    Item {
        id: fullHitbox
        anchors.fill: parent
        visible: powerWindow.isFullOpen || deckStage.opacity > 0.01

        // Затемнение фона
        Rectangle {
            anchors.fill: parent
            color: "#A6000000"
            opacity: deckStage.opacity

            MouseArea {
                anchors.fill: parent
                onClicked: SystemState.powerMenuOpen = false
            }
        }

        FocusScope {
            id: deckScope
            anchors.fill: parent
            focus: powerWindow.isFullOpen

            Keys.onEscapePressed: SystemState.powerMenuOpen = false
            Keys.onLeftPressed: powerWindow.flipCard(-1)
            Keys.onRightPressed: powerWindow.flipCard(1)
            Keys.onDigit1Pressed: powerWindow.jumpToCard(0)
            Keys.onDigit2Pressed: powerWindow.jumpToCard(1)
            Keys.onDigit3Pressed: powerWindow.jumpToCard(2)
            Keys.onDigit4Pressed: powerWindow.jumpToCard(3)
            Keys.onDigit5Pressed: powerWindow.jumpToCard(4)
            Keys.onUpPressed: {
                if (!powerWindow.timerArmed)
                    powerWindow.timerIndex = (powerWindow.timerIndex - 1 + powerWindow.timerModes.length) % powerWindow.timerModes.length;
            }
            Keys.onDownPressed: {
                if (!powerWindow.timerArmed)
                    powerWindow.timerIndex = (powerWindow.timerIndex + 1) % powerWindow.timerModes.length;
            }
            Keys.onReturnPressed: {
                if (powerWindow.timerArmed) powerWindow.abortTimer();
                else powerWindow.startOrExecute();
            }
            Keys.onSpacePressed: {
                if (powerWindow.timerArmed) powerWindow.abortTimer();
                else powerWindow.startOrExecute();
            }

            // Атмосферная подсветка-ореол под активной картой (меняет цвет с действием)
            Rectangle {
                id: ambientAura
                anchors.centerIn: deckStage
                width: deckStage.width + 80
                height: deckStage.height + 80
                radius: 56
                color: powerWindow.currentAccent
                opacity: powerWindow.isFullOpen ? (powerWindow.isCriticalTen ? 0.22 : 0.12) : 0.0
                scale: powerWindow.isFullOpen ? 1.0 : 0.85

                Behavior on color { ColorAnimation { duration: 280 } }
                Behavior on opacity { NumberAnimation { duration: 240 } }
                Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

                SequentialAnimation on scale {
                    running: powerWindow.isFullOpen && (powerWindow.timerArmed || powerWindow.isCriticalTen)
                    loops: Animation.Infinite
                    NumberAnimation { to: 1.04; duration: powerWindow.isCriticalTen ? 420 : 1400; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.98; duration: powerWindow.isCriticalTen ? 420 : 1400; easing.type: Easing.InOutSine }
                }
            }

            // Сцена колоды
            Item {
                id: deckStage
                anchors.centerIn: parent
                width: 472
                height: frontCard.height + 24

                opacity: powerWindow.isFullOpen ? 1.0 : 0.0
                scale: powerWindow.isFullOpen ? 1.0 : 0.92
                y: (parent.height - height) * 0.5 + (powerWindow.isFullOpen ? 0 : 16)

                Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
                Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }

                // Скролл колёсиком листает карты колоды (Shift + скролл меняет режим таймера)
                WheelHandler {
                    target: deckStage
                    acceptedModifiers: Qt.NoModifier | Qt.ShiftModifier
                    onWheel: (event) => {
                        if (powerWindow.timerArmed) return;
                        let step = event.angleDelta.y > 0 ? -1 : 1;
                        if (event.modifiers & Qt.ShiftModifier) {
                            powerWindow.timerIndex = (powerWindow.timerIndex + step + powerWindow.timerModes.length) % powerWindow.timerModes.length;
                        } else {
                            powerWindow.flipCard(step);
                        }
                    }
                }

                // -------------------------------------------------------------
                // КАРТА КОЛОДЫ №4 (ДАЛЬНЯЯ В СТОПКЕ)
                // -------------------------------------------------------------
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 22
                    width: parent.width - 48
                    height: frontCard.height
                    radius: 22
                    color: Theme.bgCard
                    border.width: 1
                    border.color: Theme.borderDefault
                    opacity: 0.25
                    z: 1
                }

                // -------------------------------------------------------------
                // КАРТА КОЛОДЫ №3 (СРЕДНЯЯ В СТОПКЕ)
                // -------------------------------------------------------------
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 15
                    width: parent.width - 32
                    height: frontCard.height
                    radius: 22
                    color: Theme.bgCard
                    border.width: 1
                    border.color: Theme.borderDefault
                    opacity: 0.48
                    z: 2
                }

                // -------------------------------------------------------------
                // КАРТА КОЛОДЫ №2 (СЛЕДУЮЩАЯ В СТОПКЕ)
                // -------------------------------------------------------------
                Rectangle {
                    id: deckCard2
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 8
                    width: parent.width - 16
                    height: frontCard.height
                    radius: 22
                    color: Theme.bgCard
                    border.width: 1
                    border.color: Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.35)
                    opacity: 0.78
                    z: 3

                    Behavior on border.color { ColorAnimation { duration: 220 } }
                }

                // -------------------------------------------------------------
                // ВЕРХНЯЯ АКТИВНАЯ КАРТА КОЛОДЫ (FRONT CARD)
                // -------------------------------------------------------------
                Rectangle {
                    id: frontCard
                    x: powerWindow.isDraggingCard ? powerWindow.dragOffsetX : 0
                    y: 0
                    width: parent.width
                    height: frontCardCol.implicitHeight + 36
                    radius: 22
                    color: Theme.bgBase
                    border.width: 1
                    border.color: powerWindow.isCriticalTen ? "#FF4D6D" : Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.55)
                    rotation: powerWindow.isDraggingCard ? (powerWindow.dragOffsetX * 0.035) : 0
                    antialiasing: true
                    z: 5

                    Behavior on x { enabled: !powerWindow.isDraggingCard; NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                    Behavior on rotation { enabled: !powerWindow.isDraggingCard; NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    // Жест горизонтального перелистывания карты мышью + защита от закрытия по клику
                    MouseArea {
                        id: cardSwipeArea
                        anchors.fill: parent
                        z: -1
                        property real startX: 0

                        onPressed: (mouse) => {
                            startX = mouse.x;
                            powerWindow.dragOffsetX = 0;
                            powerWindow.isDraggingCard = !powerWindow.timerArmed;
                        }
                        onPositionChanged: (mouse) => {
                            if (!powerWindow.isDraggingCard) return;
                            powerWindow.dragOffsetX = Math.max(-140, Math.min(140, mouse.x - startX));
                        }
                        onReleased: {
                            if (!powerWindow.isDraggingCard) return;
                            let dx = powerWindow.dragOffsetX;
                            powerWindow.isDraggingCard = false;
                            if (Math.abs(dx) > 55) {
                                powerWindow.flipCard(dx > 0 ? 1 : -1);
                            }
                            powerWindow.dragOffsetX = 0;
                        }
                        onCanceled: {
                            powerWindow.isDraggingCard = false;
                            powerWindow.dragOffsetX = 0;
                        }
                    }

                    ColumnLayout {
                        id: frontCardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 20
                        spacing: 14

                        // =====================================================
                        // 1. ШАПКА КАРТЫ С ИНТЕРАКТИВНЫМ ЛОГОТИПОМ-РЕАКТОРОМ (44x44)
                        // =====================================================
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 11

                            // Интерактивный логотип-реактор (44x44)
                            Item {
                                id: reactorLogo
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 44
                                Layout.alignment: Qt.AlignVCenter

                                Canvas {
                                    id: reactorCanvas
                                    anchors.fill: parent
                                    antialiasing: true

                                    onPaint: {
                                        var ctx = getContext("2d");
                                        var w = width;
                                        var h = height;
                                        var cx = w * 0.5;
                                        var cy = h * 0.5;
                                        ctx.clearRect(0, 0, w, h);

                                        // Внешняя трек-дуга
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, 19.5, 0, Math.PI * 2);
                                        ctx.strokeStyle = "rgba(255, 255, 255, 0.08)";
                                        ctx.lineWidth = 2;
                                        ctx.stroke();

                                        // Дуга прогресса (таймер или позиция карты в колоде)
                                        var startAngle = -Math.PI * 0.5;
                                        var endAngle = startAngle + (Math.PI * 2 * powerWindow.timerProgress);
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, 19.5, startAngle, endAngle);
                                        ctx.strokeStyle = powerWindow.currentAccent;
                                        ctx.lineWidth = 2.4;
                                        ctx.lineCap = "round";
                                        ctx.stroke();

                                        // Внутренний контур ядра
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, 13.5, 0, Math.PI * 2);
                                        ctx.fillStyle = Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.10);
                                        ctx.fill();
                                        ctx.strokeStyle = Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.35);
                                        ctx.lineWidth = 1;
                                        ctx.stroke();
                                    }

                                    Connections {
                                        target: powerWindow
                                        function onCurrentAccentChanged() { reactorCanvas.requestPaint(); }
                                        function onTimerProgressChanged() { reactorCanvas.requestPaint(); }
                                        function onIsFullOpenChanged() { if (powerWindow.isFullOpen) reactorCanvas.requestPaint(); }
                                    }
                                }

                                // Орбитальное кольцо с маркерами
                                Item {
                                    anchors.fill: parent

                                    RotationAnimator on rotation {
                                        from: 0
                                        to: 360
                                        duration: powerWindow.isCriticalTen ? 1100 : (powerWindow.timerArmed ? 2200 : 7500)
                                        loops: Animation.Infinite
                                        running: powerWindow.isFullOpen
                                    }

                                    Rectangle {
                                        width: 3.5
                                        height: 3.5
                                        radius: 1.75
                                        color: powerWindow.currentAccent
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 1
                                    }

                                    Rectangle {
                                        width: 2.5
                                        height: 2.5
                                        radius: 1.25
                                        color: Qt.rgba(1, 1, 1, 0.45)
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 1
                                    }
                                }

                                // Центральный глиф логотипа с импульсным спином
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uDB81\uDC25"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 16
                                    color: reactorHover.hovered ? Theme.textPrimary : powerWindow.currentAccent
                                    rotation: powerWindow.logoSpinAngle
                                    scale: reactorMouse.pressed ? 0.86 : (reactorHover.hovered ? 1.08 : 1.0)

                                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                }

                                HoverHandler { id: reactorHover }

                                MouseArea {
                                    id: reactorMouse
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.LeftButton) {
                                            powerWindow.refreshTelemetry();
                                        } else if (mouse.button === Qt.RightButton && !powerWindow.timerArmed) {
                                            powerWindow.timerIndex = (powerWindow.timerIndex + 1) % powerWindow.timerModes.length;
                                            powerWindow.spinReactorLogo(180);
                                        } else if (mouse.button === Qt.MiddleButton && !powerWindow.timerArmed) {
                                            powerWindow.jumpToCard(0);
                                        }
                                    }
                                }
                            }

                            // Заголовок и строка окружения
                            Column {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    text: "DEVX // Power & Session"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: Theme.textPrimary
                                }

                                Text {
                                    text: powerWindow.hostKernelInfo + " · " + powerWindow.activeWindowsCount + " WIN"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.textSecondary
                                }
                            }

                            // Кнопка закрытия с плавным поворотом крестика
                            Rectangle {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
                                radius: 14
                                color: closeMouse.containsMouse ? Theme.bgElevated : Theme.bgCard
                                border.width: 1
                                border.color: closeMouse.containsMouse ? Theme.borderActive : Theme.borderDefault

                                scale: closeMouse.pressed ? 0.9 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100 } }
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    rotation: closeMouse.containsMouse ? 90 : 0
                                    color: closeMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary

                                    Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                }

                                MouseArea {
                                    id: closeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemState.powerMenuOpen = false
                                }
                            }
                        }

                        // =====================================================
                        // 2. СЕГМЕНТИРОВАННЫЙ ПРОГРЕСС КОЛОДЫ + ПИЛЮЛИ ТЕЛЕМЕТРИИ
                        // =====================================================
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            // 5 интерактивных делений колоды
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Repeater {
                                    model: powerWindow.actions.length
                                    delegate: Rectangle {
                                        readonly property bool isCurrent: index === powerWindow.activeCardIdx
                                        readonly property bool isPassed: index < powerWindow.activeCardIdx
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: isCurrent ? 5 : 3.5
                                        radius: 2
                                        color: isCurrent
                                               ? powerWindow.currentAccent
                                               : (isPassed ? Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.45) : Theme.bgElevated)

                                        Behavior on Layout.preferredHeight { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                                        Behavior on color { ColorAnimation { duration: 180 } }

                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.topMargin: -6
                                            anchors.bottomMargin: -6
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: powerWindow.jumpToCard(index)
                                        }
                                    }
                                }
                            }

                            Text {
                                text: (powerWindow.activeCardIdx + 1) + "/" + powerWindow.actions.length
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.textSecondary
                            }

                            // Пилюля аптайма
                            Rectangle {
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: upBadgeTxt.implicitWidth + 12
                                radius: 10
                                color: Theme.bgElevated

                                Text {
                                    id: upBadgeTxt
                                    anchors.centerIn: parent
                                    text: "UP " + ((typeof SystemState !== "undefined" && SystemState.uptimeStr) ? SystemState.uptimeStr : "0m").toUpperCase()
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                            }

                            // Пилюля нагрузки / батареи
                            Rectangle {
                                readonly property int batPct: powerWindow.safeBatteryPercent()
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: sysBadgeTxt.implicitWidth + 12
                                radius: 10
                                color: Theme.bgElevated

                                Text {
                                    id: sysBadgeTxt
                                    anchors.centerIn: parent
                                    text: parent.batPct >= 0
                                          ? ("BAT " + parent.batPct + "%")
                                          : ("CPU " + powerWindow.safeCpuUsage() + "%")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: parent.batPct >= 0 && parent.batPct <= 20 ? "#FF4D6D" : Theme.textSecondary
                                }
                            }

                            // Пилюля активных загрузок
                            Rectangle {
                                readonly property int dlCount: powerWindow.activeDownloadsCount()
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: dlBadgeRow.implicitWidth + 12
                                radius: 10
                                color: dlCount > 0 ? Qt.rgba(0.13, 0.77, 0.37, 0.18) : Theme.bgElevated

                                Row {
                                    id: dlBadgeRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Rectangle {
                                        visible: parent.parent.dlCount > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 5
                                        height: 5
                                        radius: 2.5
                                        color: "#4ADE80"

                                        SequentialAnimation on opacity {
                                            running: parent.visible && powerWindow.isFullOpen
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 0.25; duration: 550 }
                                            NumberAnimation { to: 1.0; duration: 550 }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "DL " + parent.parent.dlCount
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: parent.parent.dlCount > 0 ? "#4ADE80" : Theme.textSecondary
                                    }
                                }
                            }
                        }

                        // =====================================================
                        // 3. ГЛАВНЫЙ БЛОК ДЕЙСТВИЯ + ЖИВАЯ ПОЛОСА ТАЙМЕРА / ETA
                        // =====================================================
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: heroInnerCol.implicitHeight + 22
                            radius: 14
                            color: Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.06)
                            border.width: 1
                            border.color: Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.25)

                            Behavior on color { ColorAnimation { duration: 220 } }
                            Behavior on border.color { ColorAnimation { duration: 220 } }

                            ColumnLayout {
                                id: heroInnerCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 12
                                spacing: 9

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    // Эмблема действия с орбитальным кольцом
                                    Item {
                                        id: heroEmblem
                                        Layout.preferredWidth: 44
                                        Layout.preferredHeight: 44

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 13
                                            color: Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.16)
                                            border.width: 1
                                            border.color: Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.5)
                                        }

                                        // Внутренняя орбитальная точка
                                        Item {
                                            anchors.fill: parent
                                            RotationAnimator on rotation {
                                                from: 360
                                                to: 0
                                                duration: 6000
                                                loops: Animation.Infinite
                                                running: powerWindow.isFullOpen
                                            }
                                            Rectangle {
                                                width: 3
                                                height: 3
                                                radius: 1.5
                                                color: powerWindow.currentAccent
                                                anchors.top: parent.top
                                                anchors.topMargin: 3
                                                anchors.horizontalCenter: parent.horizontalCenter
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: powerWindow.currentAction.icon
                                            font.family: Theme.fontMono
                                            font.pixelSize: 20
                                            color: powerWindow.currentAccent
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                text: powerWindow.currentAction.tag
                                                font.family: Theme.fontMono
                                                font.pixelSize: 8
                                                font.bold: true
                                                font.letterSpacing: 0.8
                                                color: powerWindow.currentAccent
                                            }

                                            Rectangle {
                                                radius: 4
                                                implicitWidth: protoTxt.implicitWidth + 8
                                                implicitHeight: 14
                                                color: Qt.rgba(1, 1, 1, 0.06)

                                                Text {
                                                    id: protoTxt
                                                    anchors.centerIn: parent
                                                    text: powerWindow.currentAction.proto
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 7
                                                    font.bold: true
                                                    color: Theme.textSecondary
                                                }
                                            }

                                            Item { Layout.fillWidth: true }
                                        }

                                        Text {
                                            text: powerWindow.currentAction.label
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 16
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }

                                        Text {
                                            text: powerWindow.currentAction.impact
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            color: powerWindow.currentAccent
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: powerWindow.currentAction.desc
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    lineHeight: 1.3
                                    wrapMode: Text.WordWrap
                                    color: Theme.textSecondary
                                }

                                // Полоса телеметрии и обратного отсчёта внутри Hero-блока
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 5

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            text: powerWindow.timerArmed
                                                  ? (powerWindow.waitingForDownloads
                                                     ? ("WAITING FOR " + powerWindow.activeDownloadsCount() + " ACTIVE DOWNLOAD(S)")
                                                     : ("COUNTDOWN: " + powerWindow.formatDigitalTime(powerWindow.remainingSeconds)))
                                                  : ("TARGET: " + powerWindow.formatEtaClock(powerWindow.currentTimer.seconds, powerWindow.clockTick))
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: powerWindow.timerArmed ? powerWindow.currentAccent : Theme.textPrimary
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            text: powerWindow.powerSourceLabel + " · RAM " + powerWindow.safeRamPercent() + "%"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            color: Theme.textSecondary
                                        }
                                    }

                                    // Прогресс-бар отсчёта (активен при запущенном таймере)
                                    Rectangle {
                                        visible: powerWindow.timerArmed
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 4
                                        radius: 2
                                        color: Theme.bgElevated
                                        clip: true

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: parent.width * powerWindow.timerProgress
                                            radius: 2
                                            color: powerWindow.currentAccent
                                            Behavior on width { NumberAnimation { duration: 900; easing.type: Easing.Linear } }
                                        }
                                    }
                                }
                            }
                        }

                        // =====================================================
                        // 4. ВЕРТИКАЛЬНЫЙ СПИСОК РЕЖИМОВ ТАЙМЕРА (01..05)
                        // =====================================================
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: powerWindow.timerModes

                                delegate: Rectangle {
                                    id: optionRow
                                    readonly property bool selected: index === powerWindow.activeTimerIdx
                                    readonly property bool isDlRow: modelData.id === "after_dl"

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    radius: 12
                                    color: selected
                                           ? Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.14)
                                           : (rowMouse.containsMouse ? Theme.bgElevated : Theme.bgCard)
                                    border.width: 1
                                    border.color: selected
                                                  ? powerWindow.currentAccent
                                                  : (rowMouse.containsMouse ? Theme.borderActive : Theme.borderDefault)

                                    scale: rowMouse.pressed ? 0.985 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutQuint } }
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                    Behavior on border.color { ColorAnimation { duration: 150 } }

                                    // Левая вертикальная акцентная полоска выбора
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 3
                                        height: optionRow.selected ? 18 : 0
                                        radius: 1.5
                                        color: powerWindow.currentAccent
                                        opacity: optionRow.selected ? 1.0 : 0.0

                                        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                        Behavior on opacity { NumberAnimation { duration: 140 } }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: optionRow.selected ? 15 : 13
                                        anchors.rightMargin: 11
                                        spacing: 9

                                        Behavior on anchors.leftMargin { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                        Text {
                                            text: modelData.num
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: optionRow.selected ? powerWindow.currentAccent : Theme.textSecondary
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.title
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 11
                                            font.bold: optionRow.selected
                                            color: optionRow.selected ? Theme.textPrimary : Theme.textSecondary
                                            elide: Text.ElideRight
                                        }

                                        // Расчётное время срабатывания (для отложенных таймеров)
                                        Text {
                                            visible: modelData.seconds > 0
                                            text: powerWindow.formatEtaClock(modelData.seconds, powerWindow.clockTick)
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            color: optionRow.selected ? powerWindow.currentAccent : Theme.textSecondary
                                        }

                                        // Моноширинный чип справа
                                        Rectangle {
                                            Layout.preferredHeight: 20
                                            Layout.preferredWidth: chipLabel.implicitWidth + 12
                                            radius: 6
                                            color: optionRow.selected ? powerWindow.currentAccent : Theme.bgElevated

                                            Behavior on color { ColorAnimation { duration: 150 } }

                                            Text {
                                                id: chipLabel
                                                anchors.centerIn: parent
                                                text: optionRow.isDlRow
                                                      ? (powerWindow.activeDownloadsCount() > 0
                                                         ? (powerWindow.activeDownloadsCount() + " ACTIVE")
                                                         : "EMPTY")
                                                      : modelData.chip
                                                font.family: Theme.fontMono
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: optionRow.selected ? Theme.bgBase : Theme.textSecondary
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: rowMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (!powerWindow.timerArmed) {
                                                powerWindow.timerIndex = index;
                                            }
                                        }
                                        onDoubleClicked: {
                                            if (!powerWindow.timerArmed) {
                                                powerWindow.timerIndex = index;
                                                powerWindow.startOrExecute();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // =====================================================
                        // 5. НИЖНЯЯ ПАНЕЛЬ: ПОДСКАЗКИ + НАВИГАЦИЯ + ЗАПУСК
                        // =====================================================
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            spacing: 8

                            Row {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: powerWindow.timerArmed ? powerWindow.currentAccent : "#22C55E"

                                    SequentialAnimation on opacity {
                                        running: powerWindow.isFullOpen
                                        loops: Animation.Infinite
                                        NumberAnimation { to: 0.3; duration: powerWindow.isCriticalTen ? 320 : 1200 }
                                        NumberAnimation { to: 1.0; duration: powerWindow.isCriticalTen ? 320 : 1200 }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: powerWindow.timerArmed
                                          ? (powerWindow.waitingForDownloads
                                             ? "Waiting for downloads..."
                                             : ("Armed · " + powerWindow.formatDigitalTime(powerWindow.remainingSeconds)))
                                          : "1-5 Cards · ↑↓ Mode · Enter Run"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: powerWindow.isCriticalTen
                                    color: powerWindow.isCriticalTen ? "#FF4D6D" : Theme.textSecondary
                                }
                            }

                            // Кнопка «Предыдущая карта» (←)
                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 32
                                radius: 16
                                opacity: powerWindow.timerArmed ? 0.4 : 1.0
                                color: prevCardMouse.containsMouse && !powerWindow.timerArmed ? Theme.bgElevated : Theme.bgCard
                                border.width: 1
                                border.color: prevCardMouse.containsMouse && !powerWindow.timerArmed ? Theme.borderActive : Theme.borderDefault

                                scale: prevCardMouse.pressed && !powerWindow.timerArmed ? 0.90 : 1.0
                                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "←"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }

                                MouseArea {
                                    id: prevCardMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: powerWindow.timerArmed ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: powerWindow.flipCard(-1)
                                }
                            }

                            // Кнопка «Следующая карта» (→)
                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 32
                                radius: 16
                                opacity: powerWindow.timerArmed ? 0.4 : 1.0
                                color: nextCardMouse.containsMouse && !powerWindow.timerArmed ? Theme.bgElevated : Theme.bgCard
                                border.width: 1
                                border.color: nextCardMouse.containsMouse && !powerWindow.timerArmed ? Theme.borderActive : Theme.borderDefault

                                scale: nextCardMouse.pressed && !powerWindow.timerArmed ? 0.90 : 1.0
                                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "→"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.textPrimary
                                }

                                MouseArea {
                                    id: nextCardMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: powerWindow.timerArmed ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: powerWindow.flipCard(1)
                                }
                            }

                            // Главная пилюля действия
                            Rectangle {
                                Layout.preferredHeight: 32
                                Layout.preferredWidth: runBtnTxt.implicitWidth + 28
                                radius: 16
                                color: powerWindow.timerArmed ? "#FF4D6D" : powerWindow.currentAccent

                                scale: runBtnMouse.pressed ? 0.93 : (runBtnMouse.containsMouse ? 1.03 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                                Behavior on color { ColorAnimation { duration: 160 } }

                                Text {
                                    id: runBtnTxt
                                    anchors.centerIn: parent
                                    text: powerWindow.timerArmed
                                          ? "Abort"
                                          : (powerWindow.currentTimer.seconds === 0 ? "Execute" : "Arm Timer")
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.bgBase
                                }

                                MouseArea {
                                    id: runBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (powerWindow.timerArmed) powerWindow.abortTimer();
                                        else powerWindow.startOrExecute();
                                    }
                                }
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // ВЫЛЕТАЮЩАЯ КАРТА ПРИ ПЕРЕЛИСТЫВАНИИ КОЛОДЫ (OUTGOING CARD)
                // -------------------------------------------------------------
                Rectangle {
                    id: outgoingCard
                    x: 0
                    y: 0
                    width: frontCard.width
                    height: frontCard.height
                    radius: 22
                    color: Theme.bgBase
                    border.width: 1
                    border.color: powerWindow.outgoingAction.tint
                    opacity: 0.0
                    visible: opacity > 0.01
                    z: 10

                    ColumnLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 20
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 11

                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 44
                                radius: 22
                                color: Qt.rgba(powerWindow.outgoingAction.tint.r, powerWindow.outgoingAction.tint.g, powerWindow.outgoingAction.tint.b, 0.14)
                                border.width: 1
                                border.color: powerWindow.outgoingAction.tint

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uDB81\uDC25"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 16
                                    color: powerWindow.outgoingAction.tint
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: "DEVX // Power & Session"
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    text: powerWindow.hostKernelInfo
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.textSecondary
                                }
                            }

                            Text {
                                text: (powerWindow.outgoingActionIndex + 1) + "/" + powerWindow.actions.length
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.textSecondary
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 88
                            radius: 14
                            color: Qt.rgba(powerWindow.outgoingAction.tint.r, powerWindow.outgoingAction.tint.g, powerWindow.outgoingAction.tint.b, 0.08)
                            border.width: 1
                            border.color: Qt.rgba(powerWindow.outgoingAction.tint.r, powerWindow.outgoingAction.tint.g, powerWindow.outgoingAction.tint.b, 0.3)

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12

                                Rectangle {
                                    Layout.preferredWidth: 44
                                    Layout.preferredHeight: 44
                                    radius: 13
                                    color: Qt.rgba(powerWindow.outgoingAction.tint.r, powerWindow.outgoingAction.tint.g, powerWindow.outgoingAction.tint.b, 0.16)
                                    border.width: 1
                                    border.color: powerWindow.outgoingAction.tint

                                    Text {
                                        anchors.centerIn: parent
                                        text: powerWindow.outgoingAction.icon
                                        font.family: Theme.fontMono
                                        font.pixelSize: 20
                                        color: powerWindow.outgoingAction.tint
                                    }
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: powerWindow.outgoingAction.tag + " · " + powerWindow.outgoingAction.proto
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: powerWindow.outgoingAction.tint
                                    }
                                    Text {
                                        text: powerWindow.outgoingAction.label
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 16
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }
                                    Text {
                                        text: powerWindow.outgoingAction.impact
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        color: Theme.textSecondary
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}