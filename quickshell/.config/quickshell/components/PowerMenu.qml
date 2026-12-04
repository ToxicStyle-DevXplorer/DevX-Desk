import QtQuick
import QtQuick.Layouts
import Quickshell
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

    // Пропускаем клики по рабочему столу, когда колода свёрнута в пилюлю у Bar.qml
    mask: Region {
        item: powerWindow.isFullOpen ? fullHitbox : miniPill
    }

    // =========================================================================
    // СОСТОЯНИЕ КОЛОДЫ И ТАЙМЕРОВ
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

    readonly property var actions: [
        {
            "id": "lock",
            "icon": "\uDB80\uDF3E",
            "label": "Lock Session",
            "tag": "SECURITY",
            "desc": "Lock the current Wayland session and require authentication.",
            "tint": Theme.accentPrimary
        },
        {
            "id": "suspend",
            "icon": "\uDB81\uDD94",
            "label": "Suspend to RAM",
            "tag": "SLEEP MODE",
            "desc": "Pause active processes and put hardware into low-power sleep.",
            "tint": "#38BDF8"
        },
        {
            "id": "reboot",
            "icon": "\uDB81\uDF09",
            "label": "Reboot System",
            "tag": "RESTART",
            "desc": "Close all open windows and restart the operating system.",
            "tint": "#FACC15"
        },
        {
            "id": "poweroff",
            "icon": "\uDB81\uDC25",
            "label": "Power Off",
            "tag": "SHUTDOWN",
            "desc": "Terminate the session and shut down hardware completely.",
            "tint": "#FF4D6D"
        },
        {
            "id": "logout",
            "icon": "\uDB80\uDF43",
            "label": "Log Out",
            "tag": "HYPRLAND",
            "desc": "Exit the Hyprland compositor and return to the display manager.",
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
        if (!timerArmed) return 1.0;
        if (waitingForDownloads) return 1.0;
        if (totalSeconds <= 0) return 0.0;
        return Math.max(0.0, Math.min(1.0, remainingSeconds / totalSeconds));
    }

    function flipCard(delta) {
        if (timerArmed) return;
        outgoingActionIndex = actionIndex;
        flipDirection = delta;
        actionIndex = (actionIndex + delta + actions.length) % actions.length;
        deckFlipAnim.restart();
    }

    function jumpToCard(targetIdx) {
        if (timerArmed || targetIdx === actionIndex || targetIdx < 0 || targetIdx >= actions.length) return;
        outgoingActionIndex = actionIndex;
        flipDirection = targetIdx > actionIndex ? 1 : -1;
        actionIndex = targetIdx;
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

    function formatCompactBadge(sec) {
        let s = Math.max(0, Math.floor(sec));
        if (s >= 3600) return Math.ceil(s / 3600) + "h";
        if (s >= 60) return Math.ceil(s / 60) + "m";
        return s + "s";
    }

    function activeDownloadsCount() {
        return Number(SystemState.torrentActiveCount) || 0;
    }

    function startOrExecute() {
        let act = actions[actionIndex];
        let tMode = timerModes[timerIndex];
        if (!act || !tMode) return;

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
    }

    onIsFullOpenChanged: {
        if (isFullOpen) {
            if (timerArmed) {
                actionIndex = armedActionIndex;
                timerIndex = armedTimerIndex;
            } else {
                actionIndex = 0;
            }
            outgoingCard.opacity = 0.0;
            deckScope.forceActiveFocus();
        }
    }

    // Анимация смахивания верхней карты и подъёма следующей из колоды
    ParallelAnimation {
        id: deckFlipAnim

        NumberAnimation {
            target: outgoingCard
            property: "opacity"
            from: 0.95
            to: 0.0
            duration: 240
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: outgoingCard
            property: "x"
            from: 0
            to: powerWindow.flipDirection * 190
            duration: 260
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: outgoingCard
            property: "rotation"
            from: 0
            to: powerWindow.flipDirection * 8
            duration: 260
            easing.type: Easing.OutQuint
        }

        NumberAnimation {
            target: frontCard
            property: "y"
            from: 10
            to: 0
            duration: 240
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: frontCard
            property: "scale"
            from: 0.955
            to: 1.0
            duration: 240
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: frontCard
            property: "opacity"
            from: 0.72
            to: 1.0
            duration: 180
            easing.type: Easing.OutCubic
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
    // 1. КОМПАКТНАЯ ПИЛЮЛЯ У BAR.QML (КОГДА ЗАПУЩЕН ОТЛОЖЕННЫЙ ТАЙМЕР)
    // =========================================================================
    Item {
        id: miniPill
        x: 52
        y: 12
        width: miniRow.implicitWidth + 20
        height: 30
        z: 30

        visible: powerWindow.isMiniBadge || opacity > 0.02
        opacity: powerWindow.isMiniBadge ? 1.0 : 0.0
        scale: powerWindow.isMiniBadge ? (miniMouse.pressed ? 0.94 : 1.0) : 0.88

        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }

        Rectangle {
            anchors.fill: parent
            radius: 15
            color: Theme.bgBase
            border.width: 1
            border.color: miniMouse.containsMouse ? "#FF4D6D" : powerWindow.currentAccent
            clip: true

            Behavior on border.color { ColorAnimation { duration: 140 } }

            Row {
                id: miniRow
                anchors.centerIn: parent
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: miniMouse.containsMouse ? "✕" : powerWindow.currentAction.icon
                    font.family: Theme.fontMono
                    font.pixelSize: 11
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
                height: 2
                color: Theme.bgElevated

                Rectangle {
                    width: parent.width * powerWindow.timerProgress
                    height: parent.height
                    color: powerWindow.currentAccent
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
    // 2. КОЛОДА КАРТ ПО ЦЕНТРУ ЭКРАНА
    // =========================================================================
    Item {
        id: fullHitbox
        anchors.fill: parent
        visible: powerWindow.isFullOpen || deckStage.opacity > 0.01

        // Затемнение фона
        Rectangle {
            anchors.fill: parent
            color: "#99000000"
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

            // Сцена колоды (активная карта + 2 карты в стопке снизу + вылетающая карта)
            Item {
                id: deckStage
                anchors.centerIn: parent
                width: 448
                height: frontCard.height + 20

                opacity: powerWindow.isFullOpen ? 1.0 : 0.0
                scale: powerWindow.isFullOpen ? 1.0 : 0.94

                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }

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
                // КАРТА КОЛОДЫ №3 (НИЖНЯЯ В СТОПКЕ)
                // -------------------------------------------------------------
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 18
                    width: parent.width - 36
                    height: frontCard.height
                    radius: 22
                    color: Theme.bgCard
                    border.width: 1
                    border.color: Theme.borderDefault
                    opacity: 0.42
                    z: 1
                }

                // -------------------------------------------------------------
                // КАРТА КОЛОДЫ №2 (СЛЕДУЮЩАЯ В СТОПКЕ)
                // -------------------------------------------------------------
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 9
                    width: parent.width - 18
                    height: frontCard.height
                    radius: 22
                    color: Theme.bgCard
                    border.width: 1
                    border.color: Theme.borderActive
                    opacity: 0.72
                    z: 2
                }

                // -------------------------------------------------------------
                // ВЕРХНЯЯ АКТИВНАЯ КАРТА КОЛОДЫ (FRONT CARD)
                // -------------------------------------------------------------
                Rectangle {
                    id: frontCard
                    x: 0
                    y: 0
                    width: parent.width
                    height: frontCardCol.implicitHeight + 36
                    radius: 22
                    color: Theme.bgBase
                    border.width: 1
                    border.color: powerWindow.isCriticalTen ? "#FF4D6D" : Theme.borderActive
                    antialiasing: true
                    z: 5

                    Behavior on border.color { ColorAnimation { duration: 160 } }

                    // Блокируем закрытие меню по клику внутри самой карты
                    MouseArea {
                        anchors.fill: parent
                        z: -1
                    }

                    ColumnLayout {
                        id: frontCardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 20
                        spacing: 16

                        // 1. ШАПКА КАРТЫ (КАК НА РЕФЕРЕНСЕ)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "DEVX // Power & Session"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
                                radius: 13
                                color: closeMouse.containsMouse ? Theme.bgElevated : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    color: closeMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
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

                        // 2. СЕГМЕНТИРОВАННЫЙ ПРОГРЕСС КОЛОДЫ + СЧЁТЧИК + ПИЛЮЛИ СТАТУСА
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            // 5 делений по количеству карт в колоде
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Repeater {
                                    model: powerWindow.actions.length
                                    delegate: Rectangle {
                                        readonly property bool isCurrent: index === powerWindow.activeCardIdx
                                        readonly property bool isPassed: index < powerWindow.activeCardIdx
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 3.5
                                        radius: 1.75
                                        color: isCurrent
                                               ? powerWindow.currentAccent
                                               : (isPassed ? Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.45) : Theme.bgElevated)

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

                            // Счётчик "1 / 5" (как "1 из 3" на референсе)
                            Text {
                                text: (powerWindow.activeCardIdx + 1) + " / " + powerWindow.actions.length
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }

                            // Статусная пилюля аптайма
                            Rectangle {
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: upBadgeTxt.implicitWidth + 12
                                radius: 10
                                color: Theme.bgElevated

                                Text {
                                    id: upBadgeTxt
                                    anchors.centerIn: parent
                                    text: "UP " + (SystemState.uptimeStr || "0m").toUpperCase()
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                            }

                            // Статусная пилюля активных загрузок (зелёная при DL > 0)
                            Rectangle {
                                readonly property int dlCount: powerWindow.activeDownloadsCount()
                                Layout.preferredHeight: 20
                                Layout.preferredWidth: dlBadgeTxt.implicitWidth + 12
                                radius: 10
                                color: dlCount > 0 ? Qt.rgba(0.13, 0.77, 0.37, 0.18) : Theme.bgElevated

                                Text {
                                    id: dlBadgeTxt
                                    anchors.centerIn: parent
                                    text: "DL " + parent.dlCount
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: parent.dlCount > 0 ? "#4ADE80" : Theme.textSecondary
                                }
                            }
                        }

                        // 3. ОСНОВНОЙ БЛОК КАРТЫ (ИКОНКА + ЗАГОЛОВОК ДЕЙСТВИЯ + ОПИСАНИЕ)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 34
                                    Layout.preferredHeight: 34
                                    radius: 10
                                    color: Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.14)
                                    border.width: 1
                                    border.color: Qt.rgba(powerWindow.currentAccent.r, powerWindow.currentAccent.g, powerWindow.currentAccent.b, 0.45)

                                    Text {
                                        anchors.centerIn: parent
                                        text: powerWindow.currentAction.icon
                                        font.family: Theme.fontMono
                                        font.pixelSize: 17
                                        color: powerWindow.currentAccent
                                    }
                                }

                                Column {
                                    spacing: 1
                                    Text {
                                        text: powerWindow.currentAction.tag
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        font.letterSpacing: 0.8
                                        color: powerWindow.currentAccent
                                    }
                                    Text {
                                        text: powerWindow.currentAction.label
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 16
                                        font.bold: true
                                        color: Theme.textPrimary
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
                        }

                        // 4. ВЕРТИКАЛЬНЫЙ СПИСОК ОПЦИЙ (01..05 КАК А..Г НА РЕФЕРЕНСЕ)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 7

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
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on border.color { ColorAnimation { duration: 140 } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 13
                                        anchors.rightMargin: 11
                                        spacing: 10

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

                                        // Моноширинный чип справа (как FD / R0 / 08 на референсе)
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

                        // 5. НИЖНЯЯ ПАНЕЛЬ: СТАТУС + НАВИГАЦИЯ ПО КОЛОДЕ (← →) + ЗАПУСК
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: {
                                    if (powerWindow.timerArmed) {
                                        if (powerWindow.waitingForDownloads) {
                                            return "Waiting for " + powerWindow.activeDownloadsCount() + " download(s)...";
                                        }
                                        return "Executing in " + powerWindow.formatDigitalTime(powerWindow.remainingSeconds);
                                    }
                                    if (powerWindow.currentTimer.id === "after_dl") {
                                        return powerWindow.activeDownloadsCount() > 0
                                               ? ("Triggers after " + powerWindow.activeDownloadsCount() + " DL")
                                               : "No DL • 10s grace timer";
                                    }
                                    if (powerWindow.currentTimer.seconds === 0) {
                                        return "Instant execution";
                                    }
                                    return "Delay: " + powerWindow.formatDigitalTime(powerWindow.currentTimer.seconds);
                                }
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: powerWindow.isCriticalTen
                                color: powerWindow.isCriticalTen ? "#FF4D6D" : Theme.textSecondary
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

                                scale: prevCardMouse.pressed && !powerWindow.timerArmed ? 0.92 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100 } }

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

                                scale: nextCardMouse.pressed && !powerWindow.timerArmed ? 0.92 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100 } }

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

                            // Главная пилюля действия (как кнопка «Далее» на референсе)
                            Rectangle {
                                Layout.preferredHeight: 32
                                Layout.preferredWidth: runBtnTxt.implicitWidth + 28
                                radius: 16
                                color: powerWindow.timerArmed ? "#FF4D6D" : powerWindow.currentAccent

                                scale: runBtnMouse.pressed ? 0.95 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutQuint } }
                                Behavior on color { ColorAnimation { duration: 150 } }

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
                            Text {
                                text: "DEVX // Power & Session"
                                font.family: Theme.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: (powerWindow.outgoingActionIndex + 1) + " / " + powerWindow.actions.length
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: 10
                                color: Qt.rgba(powerWindow.outgoingAction.tint.r, powerWindow.outgoingAction.tint.g, powerWindow.outgoingAction.tint.b, 0.14)
                                border.width: 1
                                border.color: powerWindow.outgoingAction.tint

                                Text {
                                    anchors.centerIn: parent
                                    text: powerWindow.outgoingAction.icon
                                    font.family: Theme.fontMono
                                    font.pixelSize: 17
                                    color: powerWindow.outgoingAction.tint
                                }
                            }

                            Column {
                                spacing: 1
                                Text {
                                    text: powerWindow.outgoingAction.tag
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
                            }
                        }
                    }
                }
            }
        }
    }
}