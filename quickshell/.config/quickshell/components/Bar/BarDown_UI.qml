import QtQuick
import Quickshell
import "../../theme"
import "../../services"

Rectangle {
    id: bottomIsland
    required property var barWindow
    readonly property var ui: barWindow.ui

    readonly property bool osdMode: SystemState.osdVisible
    readonly property bool layoutOsd: osdMode && SystemState.osdType === "layout"
    readonly property bool isOverheated: SystemState.cpuTemp >= 85
    readonly property bool isLowBattery: SystemState.hasBattery && SystemState.batteryPercent <= 15 && SystemState.batteryStatus !== "Charging"
    readonly property int notifCount: NotifService.history.count
    readonly property bool containsPointer: islandHoverHandler.hovered

    // --- Состояния Katana Slash FX ---
    property real shakeX: 0.0
    property real recoilScale: 1.0
    property bool impactActive: false
    property real chromaOffset: 0.0
    property real sheathProgress: -1.0
    property real scanProgress: -1.0
    property real muteSlashProgress: SystemState.muted ? 1.0 : 0.0
    property bool muteFlash: false
    property string clipMiniStatus: ""

    function triggerChromaBurst() {
        if (!ui.uiKatanaFx) return;
        chromaPulseAnim.restart();
    }

    function triggerMicroShake() {
        if (!ui.uiKatanaFx) return;
        microShakeAnim.restart();
    }

    function triggerImpactFrame() {
        if (!ui.uiKatanaFx) return;
        impactAnim.restart();
    }

    function triggerSheathGlint() {
        if (!ui.uiKatanaFx) return;
        sheathGlintAnim.restart();
    }

    function triggerClipScan(label, heavyImpact) {
        clipMiniStatus = label || "COPY";
        clipStatusTimer.restart();
        if (!ui.uiKatanaFx) return;
        clipScanAnim.restart();
        chromaPulseAnim.restart();
        if (heavyImpact) {
            impactAnim.restart();
            microShakeAnim.restart();
        }
    }

    onIsOverheatedChanged: {
        if (isOverheated) {
            triggerImpactFrame();
            triggerMicroShake();
            triggerChromaBurst();
        }
    }

    Connections {
        target: SystemState
        function onMutedChanged() {
            if (SystemState.muted) {
                if (ui.uiKatanaFx) {
                    muteStrikeAnim.restart();
                    muteRecoilAnim.restart();
                    chromaPulseAnim.restart();
                } else {
                    bottomIsland.muteSlashProgress = 1.0;
                }
            } else {
                bottomIsland.muteSlashProgress = 0.0;
            }
        }
        function onPowerProfileChanged() {
            bottomIsland.triggerChromaBurst();
        }
    }

    // --- Анимации Katana Slash ---
    SequentialAnimation {
        id: impactAnim
        ScriptAction { script: bottomIsland.impactActive = true }
        PauseAnimation { duration: 75 }
        ScriptAction { script: bottomIsland.impactActive = false }
    }

    SequentialAnimation {
        id: chromaPulseAnim
        NumberAnimation { target: bottomIsland; property: "chromaOffset"; to: 2.6; duration: 32; easing.type: Easing.OutQuad }
        PauseAnimation { duration: 35 }
        NumberAnimation { target: bottomIsland; property: "chromaOffset"; to: 0.0; duration: 85; easing.type: Easing.OutExpo }
    }

    SequentialAnimation {
        id: microShakeAnim
        NumberAnimation { target: bottomIsland; property: "shakeX"; to: -2.0; duration: 24 }
        NumberAnimation { target: bottomIsland; property: "shakeX"; to: 2.0; duration: 24 }
        NumberAnimation { target: bottomIsland; property: "shakeX"; to: -1.5; duration: 24 }
        NumberAnimation { target: bottomIsland; property: "shakeX"; to: 1.5; duration: 24 }
        NumberAnimation { target: bottomIsland; property: "shakeX"; to: 0.0; duration: 24 }
    }

    // 5. Mute Cross-Slash Strike (110мс + вспышка + отдача 0.94 -> 1.02 -> 1.0)
    SequentialAnimation {
        id: muteStrikeAnim
        ScriptAction { script: { bottomIsland.muteSlashProgress = 0.0; bottomIsland.muteFlash = true; } }
        NumberAnimation { target: bottomIsland; property: "muteSlashProgress"; from: 0.0; to: 1.0; duration: 110; easing.type: Easing.OutExpo }
        ScriptAction { script: bottomIsland.muteFlash = false }
    }

    SequentialAnimation {
        id: muteRecoilAnim
        NumberAnimation { target: bottomIsland; property: "recoilScale"; to: 0.94; duration: 45; easing.type: Easing.OutQuad }
        NumberAnimation { target: bottomIsland; property: "recoilScale"; to: 1.02; duration: 65; easing.type: Easing.OutBack }
        NumberAnimation { target: bottomIsland; property: "recoilScale"; to: 1.00; duration: 70; easing.type: Easing.OutQuad }
    }

    NumberAnimation {
        id: sheathGlintAnim
        target: bottomIsland
        property: "sheathProgress"
        from: 0.0
        to: 1.0
        duration: ui.uiDur(240)
        easing.type: Easing.OutCubic
        onStopped: bottomIsland.sheathProgress = -1.0
    }

    NumberAnimation {
        id: clipScanAnim
        target: bottomIsland
        property: "scanProgress"
        from: 0.0
        to: 1.0
        duration: ui.uiDur(260)
        easing.type: Easing.OutQuad
        onStopped: bottomIsland.scanProgress = -1.0
    }

    Timer {
        id: clipStatusTimer
        interval: 950
        onTriggered: bottomIsland.clipMiniStatus = ""
    }

    // === ИДЕНТИЧНАЯ ГЕОМЕТРИЯ С BarUp_UI ===
    x: (barWindow.shown || osdMode) ? barWindow.islandMargin : barWindow.islandHiddenX
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 10

    width: barWindow.islandWidth
    // 6. Kinetic OSD Morph (height: 106px)
    height: osdMode ? 106 : (contentColumn.implicitHeight + 16)
    radius: barWindow.islandRadius
    antialiasing: true

    transform: Translate { x: bottomIsland.shakeX }

    // 1. Матовый чернильный ободок (Ink-Matte Dual-Rim)
    gradient: Gradient {
        GradientStop {
            position: 0.0
            color: bottomIsland.impactActive
                   ? "#08080a"
                   : ((bottomIsland.isOverheated || bottomIsland.isLowBattery)
                      ? "#ff3b5c"
                      : (SystemState.isRecording ? "#ff3b5c" : ui.uiAccent))
        }
        GradientStop {
            position: 1.0
            color: bottomIsland.impactActive
                   ? "#08080a"
                   : ((bottomIsland.isOverheated || bottomIsland.isLowBattery) ? "#881122" : ui.uiBorderActive)
        }
    }

    // 5. Хроматическая аберрация клинка (Единый TikTok-Edit RGB Split: #05d9e8 / #ff2a6d)
    Rectangle {
        visible: bottomIsland.chromaOffset > 0.05
        x: -bottomIsland.chromaOffset
        y: 0
        width: parent.width
        height: parent.height
        radius: parent.radius
        color: "transparent"
        border.width: 1.5
        border.color: Qt.alpha("#05d9e8", 0.88)
        antialiasing: true
        z: 1
    }

    Rectangle {
        visible: bottomIsland.chromaOffset > 0.05
        x: bottomIsland.chromaOffset
        y: 0
        width: parent.width
        height: parent.height
        radius: parent.radius
        color: "transparent"
        border.width: 1.5
        border.color: Qt.alpha("#ff2a6d", 0.88)
        antialiasing: true
        z: 1
    }

    // Внутренний чернильный корпус капсулы
    Rectangle {
        id: innerShell
        anchors.fill: parent
        anchors.margins: 1.25
        radius: Math.max(2, parent.radius - 1.25)
        color: bottomIsland.impactActive ? "#f5f5f7" : Qt.alpha(ui.uiBg, ui.uiPanelAlpha)
        border.width: 0.75
        border.color: bottomIsland.impactActive ? "#08080a" : Qt.alpha(ui.uiText, ui.isDark ? 0.10 : 0.14)
        clip: true
        antialiasing: true
        z: 1

        // Единый TikTok-Edit RGB луч сверху и снизу капсулы
        Rectangle {
            visible: !ui.perfMode
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 2
            z: 15
            opacity: 0.78
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#ff2a6d" }
                GradientStop { position: 0.5; color: ui.uiAccent }
                GradientStop { position: 1.0; color: "#05d9e8" }
            }
        }
        Rectangle {
            visible: !ui.perfMode
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1.5
            z: 15
            opacity: 0.55
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#05d9e8" }
                GradientStop { position: 0.5; color: "#ffffff" }
                GradientStop { position: 1.0; color: "#ff2a6d" }
            }
        }

        // 3. Halftone Screentone на подложке OSD и при ховере
        Canvas {
            id: osdHalftone
            anchors.fill: parent
            opacity: (bottomIsland.osdMode || bottomIsland.containsPointer) ? (ui.isManga ? 0.22 : 0.12) : 0.0
            visible: opacity > 0.01 && !ui.perfMode

            property color dotColor: (bottomIsland.isOverheated || bottomIsland.isLowBattery) ? "#ff3b5c" : ui.uiAccent
            onDotColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            Behavior on opacity {
                NumberAnimation { duration: ui.uiDur(160); easing.type: Easing.OutQuad }
            }

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || height <= 0) return;
                ctx.fillStyle = dotColor;
                const step = 5;
                for (let py = 4; py < height - 4; py += step) {
                    const row = Math.round(py / step);
                    const xOff = (row % 2 === 1) ? 2.5 : 0;
                    for (let px = 2; px < width - 2; px += step) {
                        ctx.beginPath();
                        ctx.arc(px + xOff, py, 0.85, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }
        }

        // 9. Диагональный блик при выезде из ножен
        Rectangle {
            visible: bottomIsland.sheathProgress >= 0.0
            x: -10
            y: -26 + bottomIsland.sheathProgress * (parent.height + 52)
            width: parent.width + 20
            height: 10
            rotation: -45
            color: Qt.alpha("#ffffff", 0.42)
            z: 17
        }

        // 10. Световой скан при работе с буфером обмена
        Rectangle {
            visible: bottomIsland.scanProgress >= 0.0
            anchors.left: parent.left
            anchors.right: parent.right
            y: -12 + bottomIsland.scanProgress * (parent.height + 24)
            height: 14
            z: 19
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(ui.uiAccent, 0.75) }
                GradientStop { position: 0.55; color: "#ffffff" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    HoverHandler {
        id: islandHoverHandler
    }

    scale: (bottomIslandMouse.pressed ? 0.95 : 1.0) * bottomIsland.recoilScale
    Behavior on scale {
        NumberAnimation { duration: ui.uiDur(100); easing.type: Easing.OutQuad }
    }
    Behavior on x {
        NumberAnimation { duration: ui.uiDur(200); easing.type: ui.uiEaseStd }
    }
    Behavior on height {
        NumberAnimation { duration: ui.uiDur(210); easing.type: ui.uiEaseEmph; easing.overshoot: Math.min(1.15, ui.uiOvershoot) }
    }

    // Дыхание капсулы при перегреве CPU >= 85°C или критическом заряде <= 15%
    SequentialAnimation on opacity {
        running: (bottomIsland.isOverheated || bottomIsland.isLowBattery) && !ui.perfMode
        loops: Animation.Infinite
        NumberAnimation { to: 0.74; duration: 480; easing.type: Easing.InOutQuad }
        NumberAnimation { to: 1.00; duration: 480; easing.type: Easing.InOutQuad }
    }

    // Скролл по bottomIsland: громкость ±5%, с Shift — яркость ±5%
    WheelHandler {
        target: bottomIsland
        acceptedModifiers: Qt.NoModifier | Qt.ShiftModifier
        onWheel: (event) => {
            const step = (event.angleDelta.y > 0) ? 5 : -5;
            if (event.modifiers & Qt.ShiftModifier) {
                SystemState.setBrightnessPercent(SystemState.brightness + step);
                SystemState.showOsd("brightness");
            } else {
                SystemState.setVolumePercent(SystemState.volume + step);
                SystemState.showOsd("volume");
            }
        }
    }

    // Фоновый MouseArea (z: 2 — строго ниже contentColumn z: 10)
    MouseArea {
        id: bottomIslandMouse
        anchors.fill: parent
        z: 2
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        pressAndHoldInterval: 500

        property bool held: false
        onPressAndHold: (mouse) => {
            if (mouse.modifiers !== Qt.NoModifier) return;
            held = true;
            bottomIsland.triggerChromaBurst();
            NotifService.toggleDnd();
        }
        onClicked: (mouse) => {
            if (held) {
                held = false;
                return;
            }
            const ctrl = (mouse.modifiers & Qt.ControlModifier) !== 0;
            const shift = (mouse.modifiers & Qt.ShiftModifier) !== 0;

            // 4.10 Ctrl + Shift + СКМ -> Полная очистка буфера обмена
            if (ctrl && shift && mouse.button === Qt.MiddleButton) {
                barWindow.wipeClipboard();
                return;
            }
            // 4.5 Ctrl + ЛКМ -> Копирование системного снапшота
            if (ctrl && !shift && mouse.button === Qt.LeftButton) {
                barWindow.copySystemSnapshot();
                return;
            }
            // 4.6 Shift + ЛКМ -> Быстрый поиск выделенного текста
            if (shift && !ctrl && mouse.button === Qt.LeftButton) {
                barWindow.searchPrimary();
                return;
            }
            // 4.7 Shift + СКМ -> Копирование HEX акцента темы
            if (shift && !ctrl && mouse.button === Qt.MiddleButton) {
                barWindow.copyAccentHex();
                return;
            }
            // 4.8 Shift + ПКМ -> Быстрый клип-инбокс в ~/Notes/quick-clips.md
            if (shift && !ctrl && mouse.button === Qt.RightButton) {
                barWindow.appendClipInbox();
                return;
            }

            bottomIsland.triggerChromaBurst();
            if (mouse.button === Qt.LeftButton) {
                SystemState.toggleControlCenter();
            } else if (mouse.button === Qt.MiddleButton) {
                SystemState.toggleMute();
            } else if (mouse.button === Qt.RightButton) {
                SystemState.toggleDashboard();
            }
        }
        onReleased: held = false
    }

    // Общий вертикальный контейнер содержимого (z: 10 — приоритет кликов)
    Column {
        id: contentColumn
        anchors.centerIn: parent
        spacing: 5
        width: parent.width
        z: 10

        // --- 7. АЛЫЙ СРЕЗ ЗАПИСИ ЭКРАНА (CRIMSON REC SLASH) ---
        Item {
            id: recSection
            width: parent.width
            height: SystemState.isRecording ? 32 : 0
            visible: height > 0
            clip: true

            Behavior on height {
                NumberAnimation { duration: ui.uiDur(200); easing.type: ui.uiEaseStd }
            }

            Column {
                anchors.centerIn: parent
                spacing: 2

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 7
                    height: 7
                    radius: 3.5
                    color: "#ff3b5c"

                    SequentialAnimation on opacity {
                        running: SystemState.isRecording && !ui.perfMode
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.22; duration: 520 }
                        NumberAnimation { to: 1.00; duration: 520 }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.formatTimeSec(SystemState.recordingSeconds)
                    font.family: ui.uiFontMono
                    font.pixelSize: ui.uiFs(7)
                    font.bold: true
                    color: bottomIsland.impactActive ? "#08080a" : "#ff3b5c"
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    bottomIsland.triggerChromaBurst();
                    SystemState.toggleScreenRecord();
                }
            }
        }

        // Скошенный под 45° алый разделитель под секцией записи
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: SystemState.isRecording && !bottomIsland.osdMode
            width: 14
            height: 7

            Rectangle {
                anchors.centerIn: parent
                width: 13
                height: 1.75
                rotation: -45
                radius: 0.85
                color: "#ff3b5c"
                antialiasing: true
            }
        }

        // --- МИНИ-СТАТУС БУФЕРА ОБМЕНА (CLIPBOARD BLADE SCAN) ---
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: bottomIsland.clipMiniStatus !== "" && !bottomIsland.osdMode
            width: Math.min(24, clipStatTxt.implicitWidth + 4)
            height: 12
            radius: 3
            color: ui.uiAccent

            Text {
                id: clipStatTxt
                anchors.centerIn: parent
                text: bottomIsland.clipMiniStatus
                font.family: ui.uiFontMono
                font.pixelSize: 6
                font.bold: true
                color: ui.uiOnAccent
            }
        }

        // --- БЕЙДЖ НЕПРОЧИТАННЫХ УВЕДОМЛЕНИЙ ---
        Item {
            id: notifBadge
            anchors.horizontalCenter: parent.horizontalCenter
            width: 20
            height: 13
            visible: bottomIsland.notifCount > 0 && !bottomIsland.osdMode

            Rectangle {
                anchors.centerIn: parent
                width: Math.max(13, notifText.implicitWidth + 6)
                height: 13
                radius: ui.isManga ? 4 : 6.5
                color: bottomIsland.impactActive ? "#08080a" : ui.uiAccent

                Text {
                    id: notifText
                    anchors.centerIn: parent
                    text: bottomIsland.notifCount > 9 ? "9+" : ("" + bottomIsland.notifCount)
                    font.family: ui.uiFontMono
                    font.pixelSize: ui.uiFs(7)
                    font.bold: true
                    color: bottomIsland.impactActive ? "#f5f5f7" : ui.uiOnAccent
                }
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -2
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: (mouse) => {
                    bottomIsland.triggerChromaBurst();
                    if (mouse.button === Qt.MiddleButton) {
                        NotifService.clearHistory();
                    } else {
                        SystemState.openControlCenterTab("notifs");
                    }
                }
            }
        }

        // --- ДИОДЫ ПРИВАТНОСТИ (МИКРОФОН И КАМЕРА) ---
        Row {
            id: privacyLeds
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4
            visible: (SystemState.micActive || SystemState.camActive) && !bottomIsland.osdMode

            Rectangle {
                width: 5
                height: 5
                radius: 2.5
                color: "#ff9e64"
                visible: SystemState.micActive
                SequentialAnimation on opacity {
                    running: SystemState.micActive && !ui.perfMode
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 500 }
                    NumberAnimation { to: 1.00; duration: 500 }
                }
            }

            Rectangle {
                width: 5
                height: 5
                radius: 2.5
                color: "#9ece6a"
                visible: SystemState.camActive
                SequentialAnimation on opacity {
                    running: SystemState.camActive && !ui.perfMode
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 500 }
                    NumberAnimation { to: 1.00; duration: 500 }
                }
            }
        }

        // --- OSD РАСКЛАДКИ (EN / RU) ---
        Column {
            id: layoutCol
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4
            visible: bottomIsland.layoutOsd

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "\uf11c"
                font.family: ui.uiFontMono
                font.pixelSize: ui.uiFs(12)
                color: bottomIsland.impactActive ? "#08080a" : ui.uiAccent
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: SystemState.layout
                font.family: ui.uiFontMono
                font.pixelSize: ui.uiFs(10)
                font.bold: true
                color: bottomIsland.impactActive ? "#08080a" : ui.uiText
            }
        }

        // --- OSD ГРОМКОСТИ И ЯРКОСТИ (ANGLED BLADE GAUGE + CROSS-SLASH MUTE) ---
        Column {
            id: osdCol
            anchors.horizontalCenter: parent.horizontalCenter
            height: 90
            spacing: 5
            visible: bottomIsland.osdMode && !bottomIsland.layoutOsd

            // Иконка динамика / яркости с манга-перечёркиванием при Mute
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 16
                height: 15

                Text {
                    anchors.centerIn: parent
                    text: SystemState.osdType === "volume"
                          ? (SystemState.muted || SystemState.volume === 0 ? "\uf026" : "\uf028")
                          : "\uf185"
                    font.family: ui.uiFontMono
                    font.pixelSize: ui.uiFs(11)
                    color: bottomIsland.impactActive ? "#08080a" : ui.uiAccent
                }

                // 8. Манга-перечёркивание Mute (Cross-Slash Mute)
                Item {
                    visible: SystemState.osdType === "volume" && (SystemState.muted || bottomIsland.muteSlashProgress > 0.01)
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    rotation: -45

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        width: parent.width * bottomIsland.muteSlashProgress
                        height: 4
                        radius: 2
                        color: Qt.alpha(ui.uiAccent, 0.72)
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        width: parent.width * bottomIsland.muteSlashProgress
                        height: 1.6
                        radius: 0.8
                        color: "#ffffff"
                    }
                }
            }

            // 9. Вертикальная шкала OSD со срезом клинка 45° и белой кромкой
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 8
                height: 50

                property real animPct: SystemState.osdType === "volume"
                                       ? (SystemState.muted ? 0 : SystemState.volume)
                                       : SystemState.brightness

                Behavior on animPct {
                    NumberAnimation { duration: ui.uiDur(160); easing.type: ui.uiEaseEmph; easing.overshoot: Math.min(1.1, ui.uiOvershoot) }
                }

                Canvas {
                    id: bladeGaugeCanvas
                    anchors.fill: parent
                    property real pct: parent.animPct
                    property color fillCol: bottomIsland.impactActive ? "#08080a" : ui.uiAccent
                    property color trackCol: ui.uiSurface

                    onPctChanged: requestPaint()
                    onFillColChanged: requestPaint()
                    onTrackColChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const w = width;
                        const h = height;
                        if (w <= 0 || h <= 0) return;

                        // Подложка трека
                        ctx.fillStyle = trackCol;
                        ctx.beginPath();
                        ctx.roundedRect(1, 0, w - 2, h, 2, 2);
                        ctx.fill();

                        const clamped = Math.max(0, Math.min(100, pct));
                        if (clamped <= 0) return;

                        const fillH = Math.max(6, (h * clamped) / 100.0);
                        const topY = h - fillH;
                        const bevel = Math.min(w - 2, fillH * 0.55);

                        // Заполнение со скосом 45° сверху
                        ctx.fillStyle = fillCol;
                        ctx.beginPath();
                        ctx.moveTo(1, h);
                        ctx.lineTo(w - 1, h);
                        ctx.lineTo(w - 1, topY);
                        ctx.lineTo(1, topY + bevel);
                        ctx.closePath();
                        ctx.fill();

                        // Яркая белая кромка клинка на границе заполнения
                        ctx.strokeStyle = "#ffffff";
                        ctx.lineWidth = 1.5;
                        ctx.beginPath();
                        ctx.moveTo(1, topY + bevel);
                        ctx.lineTo(w - 1, topY);
                        ctx.stroke();
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: SystemState.osdType === "volume"
                      ? (SystemState.muted ? "MUTE" : SystemState.volume + "%")
                      : (SystemState.brightness + "%")
                font.family: ui.uiFontMono
                font.pixelSize: ui.uiFs(7)
                font.bold: true
                color: bottomIsland.impactActive ? "#08080a" : ui.uiText
            }
        }

        // --- ОСНОВНЫЕ СТАТУСЫ СИСТЕМЫ, БУФЕР И БАТАРЕЯ ---
        Column {
            id: statusCol
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 5
            visible: !bottomIsland.osdMode

            // Компактный индикатор Mute с Cross-Slash в обычном режиме (появляется при Mute)
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: SystemState.muted || bottomIsland.muteFlash
                width: 16
                height: 14

                Text {
                    anchors.centerIn: parent
                    text: "\uf026"
                    font.family: ui.uiFontMono
                    font.pixelSize: ui.uiFs(10)
                    color: bottomIsland.impactActive ? "#08080a" : ui.uiAccent
                }

                Item {
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    rotation: -45

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        width: parent.width * bottomIsland.muteSlashProgress
                        height: 3.5
                        radius: 1.75
                        color: Qt.alpha(ui.uiAccent, 0.72)
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        width: parent.width * bottomIsland.muteSlashProgress
                        height: 1.5
                        radius: 0.75
                        color: "#ffffff"
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: SystemState.wifiEnabled ? "\uf1eb" : "\uf127"
                font.family: ui.uiFontMono
                font.pixelSize: ui.uiFs(11)
                color: bottomIsland.impactActive ? "#08080a" : (SystemState.wifiEnabled ? ui.uiText : ui.uiTextDim)
                opacity: SystemState.wifiEnabled ? 1.0 : 0.55
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "\uf293"
                font.family: ui.uiFontMono
                font.pixelSize: ui.uiFs(11)
                color: bottomIsland.impactActive ? "#08080a" : (SystemState.btEnabled ? ui.uiText : ui.uiTextDim)
                opacity: SystemState.btEnabled ? 1.0 : 0.48
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: SystemState.powerProfile === "performance" ? "\uf0e7"
                    : (SystemState.powerProfile === "power-saver" ? "\uf06c" : "\uf24e")
                font.family: ui.uiFontMono
                font.pixelSize: ui.uiFs(11)
                color: bottomIsland.impactActive
                       ? "#08080a"
                       : (SystemState.powerProfile === "performance" ? ui.uiAccent : ui.uiText)
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 3
                visible: SystemState.capsLockOn || SystemState.vpnActive || SystemState.usbMounted

                Text {
                    visible: SystemState.capsLockOn
                    text: "\uf062"
                    font.family: ui.uiFontMono
                    font.pixelSize: ui.uiFs(8)
                    color: bottomIsland.impactActive ? "#08080a" : ui.uiAccent
                }
                Text {
                    visible: SystemState.vpnActive
                    text: "\uf023"
                    font.family: ui.uiFontMono
                    font.pixelSize: ui.uiFs(8)
                    color: bottomIsland.impactActive ? "#08080a" : "#7aa2f7"
                }
                Text {
                    visible: SystemState.usbMounted
                    text: "\uf287"
                    font.family: ui.uiFontMono
                    font.pixelSize: ui.uiFs(8)
                    color: bottomIsland.impactActive ? "#08080a" : "#bb9af7"
                }
            }

            // 4.9 Индикатор типа данных в буфере обмена (текст / изображение / ссылка)
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: barWindow.clipType !== "empty"
                width: 14
                height: 12

                Text {
                    anchors.centerIn: parent
                    text: barWindow.clipType === "image" ? "\uf03e"
                        : (barWindow.clipType === "link" ? "\uf0c1" : "\uf0c5")
                    font.family: ui.uiFontMono
                    font.pixelSize: ui.uiFs(9)
                    color: bottomIsland.impactActive ? "#08080a" : ui.uiAccent
                    opacity: 0.92
                }
            }

            // 2. Диагональная фаска-насечка клинка (45° Blade Notch) над батареей
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: SystemState.hasBattery
                width: 14
                height: 7

                Rectangle {
                    anchors.centerIn: parent
                    width: 12
                    height: 1.5
                    rotation: -45
                    radius: 0.75
                    antialiasing: true
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: bottomIsland.impactActive ? "#08080a" : ui.uiAccent }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
            }

            // 9. Индикатор зарядки со срезом клинка (Angled Blade Battery Gauge)
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: SystemState.hasBattery
                width: 14
                height: 18

                property int chargePhase: 0
                Timer {
                    interval: 450
                    running: SystemState.batteryStatus === "Charging" && !ui.perfMode
                    repeat: true
                    onTriggered: parent.chargePhase = (parent.chargePhase + 1) % 4
                }

                Canvas {
                    id: batBladeCanvas
                    anchors.centerIn: parent
                    width: 10
                    height: 16
                    property int pct: SystemState.batteryPercent
                    property bool charging: SystemState.batteryStatus === "Charging"
                    property int phase: parent.chargePhase
                    property color fillCol: bottomIsland.impactActive
                                            ? "#08080a"
                                            : ((pct <= 20 && !charging) ? "#ff3b5c" : ui.uiAccent)
                    property color frameCol: bottomIsland.impactActive ? "#08080a" : ui.uiBorderDefault

                    onPctChanged: requestPaint()
                    onChargingChanged: requestPaint()
                    onPhaseChanged: requestPaint()
                    onFillColChanged: requestPaint()
                    onFrameColChanged: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const w = width;
                        const h = height;

                        // Клемма сверху
                        ctx.fillStyle = frameCol;
                        ctx.fillRect(3, 0, 4, 2);

                        // Контур корпуса
                        ctx.strokeStyle = frameCol;
                        ctx.lineWidth = 1.2;
                        ctx.beginPath();
                        ctx.roundedRect(1, 2, w - 2, h - 3, 2, 2);
                        ctx.stroke();

                        const effPct = charging ? Math.min(100, Math.max(18, pct + phase * 8)) : pct;
                        const innerH = h - 6;
                        const fillH = Math.max(3, (innerH * Math.max(0, Math.min(100, effPct))) / 100.0);
                        const bottomY = h - 2.5;
                        const topY = bottomY - fillH;
                        const bevel = Math.min(w - 4, fillH * 0.45);

                        ctx.fillStyle = fillCol;
                        ctx.beginPath();
                        ctx.moveTo(2.2, bottomY);
                        ctx.lineTo(w - 2.2, bottomY);
                        ctx.lineTo(w - 2.2, topY);
                        ctx.lineTo(2.2, topY + bevel);
                        ctx.closePath();
                        ctx.fill();

                        ctx.strokeStyle = "#ffffff";
                        ctx.lineWidth = 1.1;
                        ctx.beginPath();
                        ctx.moveTo(2.2, topY + bevel);
                        ctx.lineTo(w - 2.2, topY);
                        ctx.stroke();
                    }
                }
            }
        }

        // --- ТОЧКА НЕСИНХРОНИЗИРОВАННОГО GIT В САМОМ НИЗУ ---
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 4
            height: 4
            radius: 2
            visible: SystemState.gitDirty && !bottomIsland.osdMode
            color: bottomIsland.impactActive ? "#08080a" : "#e0af68"
            antialiasing: true
        }
    }
}