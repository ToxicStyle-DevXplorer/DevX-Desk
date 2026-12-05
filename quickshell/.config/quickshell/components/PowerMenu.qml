import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../services"

PanelWindow {
    id: powerWindow

    readonly property bool isFullOpen: SystemState.powerMenuOpen
    readonly property bool isMiniBadge: !SystemState.powerMenuOpen && timerArmed
    readonly property bool isAnimatingDeck: deckFlipAnim.running || stageFadeAnim.running || isDraggingCard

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
    // СОСТОЯНИЕ КОЛОДЫ И ТАЙМЕРОВ
    // =========================================================================
    property int actionIndex: 0
    property int timerIndex: 0

    property int outgoingActionIndex: 0
    property int flipDirection: 1

    property bool timerArmed: false
    property int armedActionIndex: 0
    property int armedTimerIndex: 0
    property int totalSeconds: 0
    property int remainingSeconds: 0
    property bool finalTenTriggered: false
    property bool waitingForDownloads: false

    property real logoSpinAngle: 0
    property real dragOffsetX: 0
    property bool isDraggingCard: false
    property int clockTick: 0

    // Статическая телеметрия (читается один раз при старте и по клику на реактор)
    property string hostKernelInfo: "Wayland · Linux"
    property string powerSourceLabel: "AC POWER"
    readonly property int activeWindowsCount: (Hyprland.toplevels && Hyprland.toplevels.values)
                                              ? Hyprland.toplevels.values.length
                                              : 0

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
    // ЛЁГКАЯ ТЕЛЕМЕТРИЯ (БЕЗ ПОСТОЯННОГО POLLING)
    // =========================================================================
    Process {
        id: sessionTelemetryProc
        command: ["sh", "-c",
            "HOST=$(uname -n 2>/dev/null || echo host); " +
            "KREL=$(uname -r 2>/dev/null | cut -d'-' -f1); " +
            "AC=$(cat /sys/class/power_supply/AC*/online /sys/class/power_supply/ADP*/online 2>/dev/null | head -n1); " +
            "printf '%s|%s|%s\\n' \"$HOST\" \"$KREL\" \"${AC:-1}\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let parts = text.trim().split("|");
                if (parts.length >= 3) {
                    powerWindow.hostKernelInfo = parts[0] + " · Linux " + parts[1];
                    powerWindow.powerSourceLabel = (parts[2].trim() === "1") ? "AC POWER" : "BATTERY";
                }
            }
        }
    }

    Component.onCompleted: sessionTelemetryProc.running = true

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
        duration: 400
        easing.type: Easing.OutBack
    }

    function flipCard(delta) {
        if (timerArmed) return;
        outgoingActionIndex = actionIndex;
        flipDirection = delta;

        outgoingXAnim.from = dragOffsetX;
        outgoingXAnim.to = delta * 230;
        outgoingRotAnim.from = dragOffsetX * 0.035;
        outgoingRotAnim.to = delta * 10;

        actionIndex = (actionIndex + delta + actions.length) % actions.length;
        spinReactorLogo(delta * 180);
        heroIconPop.restart();
        deckFlipAnim.restart();
    }

    function jumpToCard(targetIdx) {
        if (timerArmed || targetIdx === actionIndex || targetIdx < 0 || targetIdx >= actions.length) return;
        let dir = targetIdx > actionIndex ? 1 : -1;
        outgoingActionIndex = actionIndex;
        flipDirection = dir;

        outgoingXAnim.from = 0;
        outgoingXAnim.to = dir * 230;
        outgoingRotAnim.from = 0;
        outgoingRotAnim.to = dir * 10;

        actionIndex = targetIdx;
        spinReactorLogo(dir * 180);
        heroIconPop.restart();
        deckFlipAnim.restart();
    }

    function formatDigitalTime(sec) {
        let s = Math.max(0, Math.floor(sec));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        let rem = s % 60;
        let pad = (n) => (n < 10 ? "0" + n : "" + n);
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(rem)) : (pad(m) + ":" + pad(rem));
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
        return s >= 60 ? formatDigitalTime(s) : (s + "s");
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
            heroIconPop.restart();
            deckScope.forceActiveFocus();
        }
    }

    Timer {
        interval: 15000
        running: powerWindow.isFullOpen
        repeat: true
        onTriggered: powerWindow.clockTick++
    }

    SequentialAnimation {
        id: heroIconPop
        NumberAnimation {
            target: heroEmblem
            property: "scale"
            from: 0.78
            to: 1.06
            duration: 150
            easing.type: Easing.OutBack
        }
        NumberAnimation {
            target: heroEmblem
            property: "scale"
            to: 1.0
            duration: 120
            easing.type: Easing.OutCubic
        }
    }

    // Анимация перелистывания (работает на кэшированных GPU-текстурах)
    ParallelAnimation {
        id: deckFlipAnim

        NumberAnimation {
            target: outgoingCard
            property: "opacity"
            from: 0.95
            to: 0.0
            duration: 220
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            id: outgoingXAnim
            target: outgoingCard
            property: "x"
            from: 0
            to: 230
            duration: 240
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            id: outgoingRotAnim
            target: outgoingCard
            property: "rotation"
            from: 0
            to: 10
            duration: 240
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: outgoingCard
            property: "scale"
            from: 1.0
            to: 0.93
            duration: 240
            easing.type: Easing.OutQuint
        }

        NumberAnimation {
            target: frontCard
            property: "y"
            from: 12
            to: 0
            duration: 260
            easing.type: Easing.OutBack
        }
        NumberAnimation {
            target: frontCard
            property: "scale"
            from: 0.95
            to: 1.0
            duration: 260
            easing.type: Easing.OutBack
        }
        NumberAnimation {
            target: frontCard
            property: "opacity"
            from: 0.72
            to: 1.0
            duration: 170
            easing.type: Easing.OutCubic
        }

        SequentialAnimation {
            NumberAnimation {
                target: deckCard2
                property: "y"
                to: 5
                duration: 110
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: deckCard2
                property: "y"
                to: 8
                duration: 180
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
    // 1. ПЛАВАЮЩАЯ HUD-ПИЛЮЛЯ У BAR.QML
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

        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: Theme.bgBase
            border.width: 1
            border.color: miniMouse.containsMouse ? "#FF4D6D" : powerWindow.currentAccent
            clip: true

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

        // Затемнение фона (один GPU-прямоугольник без лишних слоёв)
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

            // Мягкий фоновый ореол
            Rectangle {
                id: ambientAura
                anchors.centerIn: deckStage
                width: deckStage.width + 64
                height: deckStage.height + 64
                radius: 48
                color: powerWindow.currentAccent
                opacity: powerWindow.isFullOpen ? (powerWindow.isCriticalTen ? 0.20 : 0.11) : 0.0

                Behavior on color { ColorAnimation { duration: 220 } }
                Behavior on opacity { NumberAnimation { duration: 180 } }
            }

            // Сцена колоды (фиксированное центрирование + GPU Translate при открытии)
            Item {
                id: deckStage
                anchors.centerIn: parent
                width: 472
                height: frontCard.height + 24

                opacity: powerWindow.isFullOpen ? 1.0 : 0.0
                scale: powerWindow.isFullOpen ? 1.0 : 0.94

                Behavior on opacity {
                    NumberAnimation { id: stageFadeAnim; duration: 180; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: 240; easing.type: Easing.OutBack }
                }

                transform: Translate {
                    y: powerWindow.isFullOpen ? 0 : 16
                    Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                }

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

                // КАРТА КОЛОДЫ №4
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

                // КАРТА КОЛОДЫ №3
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

                // КАРТА КОЛОДЫ №2
                Rectangle {
                    id: deckCard2
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 8
                    width: parent.width - 16
                    height: frontCard.height
                    radius: 22
                    color: Theme.bgCard
                    border.width: 1
                    border.color: Theme.borderActive
                    opacity: 0.78
                    z: 3
                }

                // =============================================================
                // ВЕРХНЯЯ АКТИВНАЯ КАРТА КОЛОДЫ (FRONT CARD)
                // =============================================================
                Rectangle {
                    id: frontCard
                    x: powerWindow.isDraggingCard ? powerWindow.dragOffsetX : 0
                    y: 0
                    width: parent.width
                    height: frontCardCol.implicitHeight + 36
                    radius: 22
                    color: Theme.bgBase
                    border.width: 1
                    border.color: powerWindow.currentAccent
                    rotation: powerWindow.isDraggingCard ? (powerWindow.dragOffsetX * 0.035) : 0
                    antialiasing: true
                    z: 5

                    // FBO-кэширование текстуры на время анимации перелистывания/свайпа
                    layer.enabled: powerWindow.isAnimatingDeck
                    layer.smooth: true

                    Behavior on x { enabled: !powerWindow.isDraggingCard; NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                    Behavior on rotation { enabled: !powerWindow.isDraggingCard; NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                    Behavior on border.color { ColorAnimation { duration: 160 } }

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

                        // 1. ШАПКА КАРТЫ С GPU-РЕАКТОРОМ (QtQuick.Shapes)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 11

                            Item {
                                id: reactorLogo
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 44
                                Layout.alignment: Qt.AlignVCenter

                                // Аппаратно-ускоренный кольцевой индикатор (без CPU Canvas)
                                Shape {
                                    anchors.fill: parent
                                    preferredRendererType: Shape.CurveRenderer
                                    asynchronous: true

                                    ShapePath {
                                        strokeWidth: 2
                                        strokeColor: "#14FFFFFF"
                                        fillColor: "transparent"
                                        capStyle: ShapePath.RoundCap
                                        PathAngleArc {
                                            centerX: 22; centerY: 22
                                            radiusX: 19.5; radiusY: 19.5
                                            startAngle: 0
                                            sweepAngle: 360
                                        }
                                    }

                                    ShapePath {
                                        strokeWidth: 2.4
                                        strokeColor: powerWindow.currentAccent
                                        fillColor: "transparent"
                                        capStyle: ShapePath.RoundCap
                                        PathAngleArc {
                                            centerX: 22; centerY: 22
                                            radiusX: 19.5; radiusY: 19.5
                                            startAngle: -90
                                            sweepAngle: 360 * powerWindow.timerProgress
                                        }
                                    }
                                }

                                // Внутреннее ядро на нативном Rectangle
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 28
                                    height: 28
                                    radius: 14
                                    color: "transparent"
                                    border.width: 1
                                    border.color: powerWindow.currentAccent
                                    opacity: 0.45

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 14
                                        color: powerWindow.currentAccent
                                        opacity: 0.22
                                    }
                                }

                                // Орбитальный маркер (нативный Render-Thread Animator)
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
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uDB81\uDC25"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 16
                                    color: reactorHover.hovered ? Theme.textPrimary : powerWindow.currentAccent
                                    rotation: powerWindow.logoSpinAngle
                                    scale: reactorMouse.pressed ? 0.86 : (reactorHover.hovered ? 1.08 : 1.0)

                                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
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

                            Rectangle {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
                                radius: 14
                                color: closeMouse.containsMouse ? Theme.bgElevated : Theme.bgCard
                                border.width: 1
                                border.color: closeMouse.containsMouse ? Theme.borderActive : Theme.borderDefault

                                scale: closeMouse.pressed ? 0.9 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    rotation: closeMouse.containsMouse ? 90 : 0
                                    color: closeMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary

                                    Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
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

                        // 2. СЕГМЕНТИРОВАННЫЙ ПРОГРЕСС КОЛОДЫ + ПИЛЮЛИ ТЕЛЕМЕТРИИ
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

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
                                        color: (isCurrent || isPassed) ? powerWindow.currentAccent : Theme.bgElevated
                                        opacity: isCurrent ? 1.0 : (isPassed ? 0.45 : 1.0)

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

                            Rectangle {
                                readonly property int dlCount: powerWindow.activeDownloadsCount()
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: dlBadgeRow.implicitWidth + 12
                                radius: 10
                                color: Theme.bgElevated

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 10
                                    color: "#22C55E"
                                    opacity: parent.dlCount > 0 ? 0.18 : 0.0
                                }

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

                        // 3. ГЛАВНЫЙ БЛОК ДЕЙСТВИЯ (ФИКСИРОВАННАЯ ВЫСОТА ОПИСАНИЯ БЕЗ ПРЫЖКОВ)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: heroInnerCol.implicitHeight + 22
                            radius: 14
                            color: Theme.bgCard
                            border.width: 1
                            border.color: powerWindow.currentAccent

                            // GPU-подложка цвета без JS Qt.rgba()
                            Rectangle {
                                anchors.fill: parent
                                radius: 14
                                color: powerWindow.currentAccent
                                opacity: 0.07
                            }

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

                                    Item {
                                        id: heroEmblem
                                        Layout.preferredWidth: 44
                                        Layout.preferredHeight: 44

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 13
                                            color: "transparent"
                                            border.width: 1
                                            border.color: powerWindow.currentAccent
                                            opacity: 0.55

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 13
                                                color: powerWindow.currentAccent
                                                opacity: 0.25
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
                                                color: "#0FFFFFFF"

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

                                // Фиксированная высота под 2 строки — исключает пересчёт Layout при свайпе
                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    text: powerWindow.currentAction.desc
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    lineHeight: 1.3
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    wrapMode: Text.WordWrap
                                    color: Theme.textSecondary
                                }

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

                        // 4. ВЕРТИКАЛЬНЫЙ СПИСОК РЕЖИМОВ ТАЙМЕРА (01..05)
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
                                    color: rowMouse.containsMouse ? Theme.bgElevated : Theme.bgCard
                                    border.width: 1
                                    border.color: selected
                                                  ? powerWindow.currentAccent
                                                  : (rowMouse.containsMouse ? Theme.borderActive : Theme.borderDefault)

                                    scale: rowMouse.pressed ? 0.985 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuint } }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 12
                                        color: powerWindow.currentAccent
                                        opacity: optionRow.selected ? 0.14 : 0.0
                                        Behavior on opacity { NumberAnimation { duration: 120 } }
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 3
                                        height: optionRow.selected ? 18 : 0
                                        radius: 1.5
                                        color: powerWindow.currentAccent
                                        opacity: optionRow.selected ? 1.0 : 0.0

                                        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: optionRow.selected ? 15 : 13
                                        anchors.rightMargin: 11
                                        spacing: 9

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

                                        Text {
                                            visible: modelData.seconds > 0
                                            text: powerWindow.formatEtaClock(modelData.seconds, powerWindow.clockTick)
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            color: optionRow.selected ? powerWindow.currentAccent : Theme.textSecondary
                                        }

                                        Rectangle {
                                            Layout.preferredHeight: 20
                                            Layout.preferredWidth: chipLabel.implicitWidth + 12
                                            radius: 6
                                            color: optionRow.selected ? powerWindow.currentAccent : Theme.bgElevated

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

                        // 5. НИЖНЯЯ ПАНЕЛЬ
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

                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 32
                                radius: 16
                                opacity: powerWindow.timerArmed ? 0.4 : 1.0
                                color: prevCardMouse.containsMouse && !powerWindow.timerArmed ? Theme.bgElevated : Theme.bgCard
                                border.width: 1
                                border.color: prevCardMouse.containsMouse && !powerWindow.timerArmed ? Theme.borderActive : Theme.borderDefault

                                scale: prevCardMouse.pressed && !powerWindow.timerArmed ? 0.90 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutBack } }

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

                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 32
                                radius: 16
                                opacity: powerWindow.timerArmed ? 0.4 : 1.0
                                color: nextCardMouse.containsMouse && !powerWindow.timerArmed ? Theme.bgElevated : Theme.bgCard
                                border.width: 1
                                border.color: nextCardMouse.containsMouse && !powerWindow.timerArmed ? Theme.borderActive : Theme.borderDefault

                                scale: nextCardMouse.pressed && !powerWindow.timerArmed ? 0.90 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutBack } }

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

                            Rectangle {
                                Layout.preferredHeight: 32
                                Layout.preferredWidth: runBtnTxt.implicitWidth + 28
                                radius: 16
                                color: powerWindow.timerArmed ? "#FF4D6D" : powerWindow.currentAccent

                                scale: runBtnMouse.pressed ? 0.93 : (runBtnMouse.containsMouse ? 1.03 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }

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

                // =============================================================
                // ВЫЛЕТАЮЩАЯ КАРТА (OUTGOING CARD — КЭШИРУЕТСЯ КАК ОДНА ТЕКСТУРА)
                // =============================================================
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

                    layer.enabled: outgoingCard.visible
                    layer.smooth: true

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
                                color: Theme.bgCard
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
                            color: Theme.bgCard
                            border.width: 1
                            border.color: powerWindow.outgoingAction.tint

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12

                                Rectangle {
                                    Layout.preferredWidth: 44
                                    Layout.preferredHeight: 44
                                    radius: 13
                                    color: Theme.bgElevated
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