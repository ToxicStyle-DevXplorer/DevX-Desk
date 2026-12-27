pragma ComponentBehavior: Bound
import QtQuick
import "../../../../services"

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
    readonly property bool isVisibleOnScreen: barWindow.shown || osdMode

    // Cached semantic colors (avoid repeated impactActive ternaries)
    readonly property color inkColor: "#08080a"
    readonly property color activeFg: impactActive ? inkColor : ui.uiText
    readonly property color activeAccent: impactActive ? inkColor : ui.uiAccent
    readonly property color activeAlert: (isOverheated || isLowBattery) ? "#ff3b5c"
                                        : (SystemState.isRecording ? "#ff3b5c" : ui.uiAccent)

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

    function triggerChromaBurst(): void {
        if (!ui.uiKatanaFx || !isVisibleOnScreen) return;
        chromaPulseAnim.restart();
    }

    function triggerMicroShake(): void {
        if (!ui.uiKatanaFx || !isVisibleOnScreen) return;
        microShakeAnim.restart();
    }

    function triggerImpactFrame(): void {
        if (!ui.uiKatanaFx || !isVisibleOnScreen) return;
        impactAnim.restart();
    }

    function triggerSheathGlint(): void {
        if (!ui.uiKatanaFx || !isVisibleOnScreen) return;
        sheathGlintAnim.restart();
    }

    function triggerClipScan(label: string, heavyImpact: bool): void {
        clipMiniStatus = label || "COPY";
        clipStatusTimer.restart();
        if (!ui.uiKatanaFx || !isVisibleOnScreen) return;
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
                if (bottomIsland.ui.uiKatanaFx && bottomIsland.isVisibleOnScreen) {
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

    // Mute Cross-Slash Strike (110ms + recoil)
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
        duration: bottomIsland.ui.uiDur(240)
        easing.type: Easing.OutCubic
        onStopped: bottomIsland.sheathProgress = -1.0
    }

    NumberAnimation {
        id: clipScanAnim
        target: bottomIsland
        property: "scanProgress"
        from: 0.0
        to: 1.0
        duration: bottomIsland.ui.uiDur(260)
        easing.type: Easing.OutQuad
        onStopped: bottomIsland.scanProgress = -1.0
    }

    Timer {
        id: clipStatusTimer
        interval: 950
        onTriggered: bottomIsland.clipMiniStatus = ""
    }

    // === ИДЕНТИЧНАЯ ГЕОМЕТРИЯ С BarUp_UI (x сохранен для Wayland Region mask) ===
    x: isVisibleOnScreen ? barWindow.islandVisibleX : barWindow.islandHiddenX
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 10

    width: barWindow.islandWidth
    height: osdMode ? 106 : (contentColumn.implicitHeight + 16)
    radius: barWindow.islandRadius
    antialiasing: true

    transform: Translate { x: bottomIsland.shakeX }

    // 1. Матовый чернильный ободок (Ink-Matte Dual-Rim)
    gradient: Gradient {
        GradientStop {
            position: 0.0
            color: bottomIsland.impactActive ? bottomIsland.inkColor : bottomIsland.activeAlert
        }
        GradientStop {
            position: 1.0
            color: bottomIsland.impactActive
                   ? bottomIsland.inkColor
                   : ((bottomIsland.isOverheated || bottomIsland.isLowBattery) ? "#881122" : bottomIsland.ui.uiBorderActive)
        }
    }

    // 5. Хроматическая аберрация клинка (GPU Translate)
    Rectangle {
        visible: bottomIsland.chromaOffset > 0.05
        width: parent.width
        height: parent.height
        radius: parent.radius
        color: "transparent"
        border.width: 1.5
        border.color: bottomIsland.ui.cChromaCyan
        antialiasing: true
        z: 1
        transform: Translate { x: -bottomIsland.chromaOffset }
    }

    Rectangle {
        visible: bottomIsland.chromaOffset > 0.05
        width: parent.width
        height: parent.height
        radius: parent.radius
        color: "transparent"
        border.width: 1.5
        border.color: bottomIsland.ui.cChromaPink
        antialiasing: true
        z: 1
        transform: Translate { x: bottomIsland.chromaOffset }
    }

    // Внутренний чернильный корпус капсулы
    Rectangle {
        id: innerShell
        anchors.fill: parent
        anchors.margins: 1.25
        radius: Math.max(2, parent.radius - 1.25)
        color: bottomIsland.impactActive ? "#f5f5f7" : bottomIsland.ui.cInnerBg
        border.width: 0.75
        border.color: bottomIsland.impactActive ? bottomIsland.inkColor : bottomIsland.ui.cInnerBorder
        clip: true
        antialiasing: true
        z: 1

        // Единый TikTok-Edit RGB луч сверху и снизу капсулы
        Rectangle {
            visible: !bottomIsland.ui.perfMode && bottomIsland.isVisibleOnScreen
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 2
            z: 15
            opacity: 0.78
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#ff2a6d" }
                GradientStop { position: 0.5; color: bottomIsland.ui.uiAccent }
                GradientStop { position: 1.0; color: "#05d9e8" }
            }
        }
        Rectangle {
            visible: !bottomIsland.ui.perfMode && bottomIsland.isVisibleOnScreen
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

        // 3. Halftone Screentone (фиксированная высота 220 — рисуется 1 раз, НЕ при ресайзе OSD!)
        Canvas {
            id: osdHalftone
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 220
            opacity: (bottomIsland.osdMode || bottomIsland.containsPointer) ? (bottomIsland.ui.isManga ? 0.22 : 0.12) : 0.0
            visible: opacity > 0.01 && !bottomIsland.ui.perfMode

            property color dotColor: (bottomIsland.isOverheated || bottomIsland.isLowBattery) ? "#ff3b5c" : bottomIsland.ui.uiAccent
            onDotColorChanged: if (visible) requestPaint()
            onVisibleChanged: if (visible) requestPaint()

            Behavior on opacity {
                enabled: !bottomIsland.ui.perfMode
                NumberAnimation { duration: bottomIsland.ui.uiDur(160); easing.type: Easing.OutQuad }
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

        // 9. Диагональный блик при выезде из ножен (GPU Translate)
        Rectangle {
            visible: bottomIsland.sheathProgress >= 0.0
            x: -10
            y: 0
            width: parent.width + 20
            height: 10
            rotation: -45
            color: bottomIsland.ui.cSheathWhite
            z: 17
            transform: Translate { y: -26 + bottomIsland.sheathProgress * (innerShell.height + 52) }
        }

        // 10. Световой скан при работе с буфером обмена (GPU Translate)
        Rectangle {
            visible: bottomIsland.scanProgress >= 0.0
            anchors.left: parent.left
            anchors.right: parent.right
            y: 0
            height: 14
            z: 19
            transform: Translate { y: -12 + bottomIsland.scanProgress * (innerShell.height + 24) }
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: bottomIsland.ui.cScanAccent }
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
        enabled: !bottomIsland.ui.perfMode
        NumberAnimation { duration: bottomIsland.ui.uiDur(100); easing.type: Easing.OutQuad }
    }
    Behavior on x {
        enabled: !bottomIsland.ui.perfMode
        NumberAnimation { duration: bottomIsland.ui.uiDur(200); easing.type: bottomIsland.ui.uiEaseStd }
    }
    Behavior on height {
        enabled: !bottomIsland.ui.perfMode
        NumberAnimation { duration: bottomIsland.ui.uiDur(210); easing.type: bottomIsland.ui.uiEaseEmph; easing.overshoot: Math.min(1.15, bottomIsland.ui.uiOvershoot) }
    }

    // Дыхание капсулы при перегреве или разряде (останавливается, когда панель скрыта)
    SequentialAnimation on opacity {
        running: bottomIsland.isVisibleOnScreen && (bottomIsland.isOverheated || bottomIsland.isLowBattery) && !bottomIsland.ui.perfMode
        loops: Animation.Infinite
        NumberAnimation { to: 0.74; duration: 480; easing.type: Easing.InOutQuad }
        NumberAnimation { to: 1.00; duration: 480; easing.type: Easing.InOutQuad }
    }

    // Скролл по bottomIsland: громкость ±5%, с Shift — яркость ±5%
    WheelHandler {
        target: bottomIsland
        acceptedModifiers: Qt.NoModifier | Qt.ShiftModifier
        onWheel: function(event) {
            const step = (event.angleDelta.y > 0) ? 5 : -5;
            if (event.modifiers & Qt.ShiftModifier) {
                const curB = SystemState.brightness;
                if ((step > 0 && curB >= 100) || (step < 0 && curB <= 0)) {
                    SystemState.showOsd("brightness");
                    return;
                }
                SystemState.setBrightnessPercent(curB + step);
                SystemState.showOsd("brightness");
            } else {
                const curV = SystemState.volume;
                if ((step > 0 && curV >= 100) || (step < 0 && curV <= 0)) {
                    SystemState.showOsd("volume");
                    return;
                }
                SystemState.setVolumePercent(curV + step);
                SystemState.showOsd("volume");
            }
        }
    }

    // Фоновый MouseArea (z: 2 — строго ниже contentColumn z: 10)
    MouseArea {
        id: bottomIslandMouse
        anchors.fill: parent
        z: 2
        hoverEnabled: false
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        pressAndHoldInterval: 500

        property bool held: false
        onPressAndHold: function(mouse) {
            if (mouse.modifiers !== Qt.NoModifier) return;
            held = true;
            bottomIsland.triggerChromaBurst();
            NotifService.toggleDnd();
        }
        onClicked: function(mouse) {
            if (held) {
                held = false;
                return;
            }
            const ctrl = (mouse.modifiers & Qt.ControlModifier) !== 0;
            const shift = (mouse.modifiers & Qt.ShiftModifier) !== 0;

            if (ctrl && shift && mouse.button === Qt.MiddleButton) {
                bottomIsland.barWindow.wipeClipboard();
                return;
            }
            if (ctrl && !shift && mouse.button === Qt.LeftButton) {
                bottomIsland.barWindow.copySystemSnapshot();
                return;
            }
            if (shift && !ctrl && mouse.button === Qt.LeftButton) {
                bottomIsland.barWindow.searchPrimary();
                return;
            }
            if (shift && !ctrl && mouse.button === Qt.MiddleButton) {
                bottomIsland.barWindow.copyAccentHex();
                return;
            }
            if (shift && !ctrl && mouse.button === Qt.RightButton) {
                bottomIsland.barWindow.appendClipInbox();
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

    // Общий вертикальный контейнер содержимого (z: 10)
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
            clip: recHeightAnim.running

            Behavior on height {
                enabled: !bottomIsland.ui.perfMode
                NumberAnimation { id: recHeightAnim; duration: bottomIsland.ui.uiDur(200); easing.type: bottomIsland.ui.uiEaseStd }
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
                        running: SystemState.isRecording && bottomIsland.barWindow.shown && !bottomIsland.ui.perfMode
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.22; duration: 520 }
                        NumberAnimation { to: 1.00; duration: 520 }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: SystemState.formatTimeSec(SystemState.recordingSeconds)
                    textFormat: Text.PlainText
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs7
                    font.bold: true
                    color: bottomIsland.impactActive ? bottomIsland.inkColor : "#ff3b5c"
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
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
            color: bottomIsland.ui.uiAccent

            Text {
                id: clipStatTxt
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: bottomIsland.clipMiniStatus
                textFormat: Text.PlainText
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: 6
                font.bold: true
                color: bottomIsland.ui.uiOnAccent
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
                radius: bottomIsland.ui.isManga ? 4 : 6.5
                color: bottomIsland.activeAccent

                Text {
                    id: notifText
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: bottomIsland.notifCount > 9 ? "9+" : ("" + bottomIsland.notifCount)
                    textFormat: Text.PlainText
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs7
                    font.bold: true
                    color: bottomIsland.impactActive ? "#f5f5f7" : bottomIsland.ui.uiOnAccent
                }
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -2
                hoverEnabled: false
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: function(mouse) {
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
                    running: SystemState.micActive && bottomIsland.barWindow.shown && !bottomIsland.osdMode && !bottomIsland.ui.perfMode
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
                    running: SystemState.camActive && bottomIsland.barWindow.shown && !bottomIsland.osdMode && !bottomIsland.ui.perfMode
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
                textFormat: Text.PlainText
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs12
                color: bottomIsland.activeAccent
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: SystemState.layout
                textFormat: Text.PlainText
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs10
                font.bold: true
                color: bottomIsland.activeFg
            }
        }

        // --- OSD ГРОМКОСТИ И ЯРКОСТИ (PURE GPU ANGLED BLADE GAUGE + CROSS-SLASH MUTE) ---
        Column {
            id: osdCol
            anchors.horizontalCenter: parent.horizontalCenter
            height: 90
            spacing: 5
            visible: bottomIsland.osdMode && !bottomIsland.layoutOsd

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 16
                height: 15

                Text {
                    anchors.centerIn: parent
                    text: SystemState.osdType === "volume"
                          ? (SystemState.muted || SystemState.volume === 0 ? "\uf026" : "\uf028")
                          : "\uf185"
                    textFormat: Text.PlainText
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs11
                    color: bottomIsland.activeAccent
                }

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
                        height: 4.0
                        radius: 2.0
                        color: bottomIsland.ui.cSlashGlow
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

            // 9. Pure GPU SceneGraph vertical blade gauge (zero CPU Canvas!)
            Item {
                id: bladeGauge
                anchors.horizontalCenter: parent.horizontalCenter
                width: 8
                height: 50

                property real animPct: SystemState.osdType === "volume"
                                       ? (SystemState.muted ? 0 : SystemState.volume)
                                       : SystemState.brightness
                readonly property real clampedPct: Math.max(0, Math.min(100, animPct))
                readonly property real fillH: clampedPct > 0 ? Math.max(6, Math.round((height * clampedPct) / 100.0)) : 0

                Behavior on animPct {
                    enabled: !bottomIsland.ui.perfMode
                    NumberAnimation { duration: bottomIsland.ui.uiDur(160); easing.type: bottomIsland.ui.uiEaseEmph; easing.overshoot: Math.min(1.1, bottomIsland.ui.uiOvershoot) }
                }

                Rectangle {
                    anchors { top: parent.top; bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 1; rightMargin: 1 }
                    radius: 2
                    color: bottomIsland.ui.uiSurface
                    clip: true

                    // Filled blade column
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: bladeGauge.fillH
                        color: bottomIsland.activeAccent
                        visible: bladeGauge.fillH > 0

                        // 45° angled bevel cut mask + bright white blade edge
                        Rectangle {
                            x: -3
                            y: -3
                            width: 12
                            height: 5
                            rotation: -35
                            color: bottomIsland.ui.uiSurface
                            antialiasing: true
                        }
                        Rectangle {
                            x: -2
                            y: 1
                            width: 11
                            height: 1.5
                            rotation: -35
                            color: "#ffffff"
                            antialiasing: true
                        }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: SystemState.osdType === "volume"
                      ? (SystemState.muted ? "MUTE" : SystemState.volume + "%")
                      : (SystemState.brightness + "%")
                textFormat: Text.PlainText
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs7
                font.bold: true
                color: bottomIsland.activeFg
            }
        }

        // --- ОСНОВНЫЕ СТАТУСЫ СИСТЕМЫ, БУФЕР И БАТАРЕЯ ---
        Column {
            id: statusCol
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 5
            visible: !bottomIsland.osdMode

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: SystemState.muted || bottomIsland.muteFlash
                width: 16
                height: 14

                Text {
                    anchors.centerIn: parent
                    text: "\uf026"
                    textFormat: Text.PlainText
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs10
                    color: bottomIsland.activeAccent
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
                        color: bottomIsland.ui.cSlashGlow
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
                textFormat: Text.PlainText
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs11
                color: bottomIsland.impactActive ? bottomIsland.inkColor : (SystemState.wifiEnabled ? bottomIsland.ui.uiText : bottomIsland.ui.uiTextDim)
                opacity: SystemState.wifiEnabled ? 1.0 : 0.55
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "\uf293"
                textFormat: Text.PlainText
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs11
                color: bottomIsland.impactActive ? bottomIsland.inkColor : (SystemState.btEnabled ? bottomIsland.ui.uiText : bottomIsland.ui.uiTextDim)
                opacity: SystemState.btEnabled ? 1.0 : 0.48
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: SystemState.powerProfile === "performance" ? "\uf0e7"
                    : (SystemState.powerProfile === "power-saver" ? "\uf06c" : "\uf24e")
                textFormat: Text.PlainText
                font.family: bottomIsland.ui.uiFontMono
                font.pixelSize: bottomIsland.ui.fs11
                color: bottomIsland.impactActive
                       ? bottomIsland.inkColor
                       : (SystemState.powerProfile === "performance" ? bottomIsland.ui.uiAccent : bottomIsland.ui.uiText)
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 3
                visible: SystemState.capsLockOn || SystemState.vpnActive || SystemState.usbMounted

                Text {
                    visible: SystemState.capsLockOn
                    text: "\uf062"
                    textFormat: Text.PlainText
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs8
                    color: bottomIsland.activeAccent
                }
                Text {
                    visible: SystemState.vpnActive
                    text: "\uf023"
                    textFormat: Text.PlainText
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs8
                    color: bottomIsland.impactActive ? bottomIsland.inkColor : "#7aa2f7"
                }
                Text {
                    visible: SystemState.usbMounted
                    text: "\uf287"
                    textFormat: Text.PlainText
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs8
                    color: bottomIsland.impactActive ? bottomIsland.inkColor : "#bb9af7"
                }
            }

            // 4.9 Индикатор типа данных в буфере обмена
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: bottomIsland.barWindow.clipType !== "empty"
                width: 14
                height: 12

                Text {
                    anchors.centerIn: parent
                    text: bottomIsland.barWindow.clipType === "image" ? "\uf03e"
                        : (bottomIsland.barWindow.clipType === "link" ? "\uf0c1" : "\uf0c5")
                    textFormat: Text.PlainText
                    font.family: bottomIsland.ui.uiFontMono
                    font.pixelSize: bottomIsland.ui.fs9
                    color: bottomIsland.activeAccent
                    opacity: 0.92
                }
            }

            // 2. Диагональная фаска-насечка клинка над батареей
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
                        GradientStop { position: 0.5; color: bottomIsland.activeAccent }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
            }

            // 9. Pure GPU SceneGraph Battery Blade Gauge (zero CPU Canvas!)
            Item {
                id: batGauge
                anchors.horizontalCenter: parent.horizontalCenter
                visible: SystemState.hasBattery
                width: 14
                height: 18

                property int chargePhase: 0
                readonly property bool isCharging: SystemState.batteryStatus === "Charging"
                readonly property int effPct: isCharging
                    ? Math.min(100, Math.max(18, SystemState.batteryPercent + chargePhase * 8))
                    : Math.max(0, Math.min(100, SystemState.batteryPercent))
                readonly property color fillCol: bottomIsland.impactActive
                    ? bottomIsland.inkColor
                    : ((SystemState.batteryPercent <= 20 && !isCharging) ? "#ff3b5c" : bottomIsland.ui.uiAccent)
                readonly property color frameCol: bottomIsland.impactActive ? bottomIsland.inkColor : bottomIsland.ui.uiBorderDefault

                Timer {
                    interval: 450
                    running: batGauge.isCharging && bottomIsland.barWindow.shown && !bottomIsland.osdMode && !bottomIsland.ui.perfMode
                    repeat: true
                    onTriggered: batGauge.chargePhase = (batGauge.chargePhase + 1) % 4
                }

                Item {
                    anchors.centerIn: parent
                    width: 10
                    height: 16

                    // Клемма сверху
                    Rectangle {
                        x: 3
                        y: 0
                        width: 4
                        height: 2
                        color: batGauge.frameCol
                    }

                    // Корпус батареи
                    Rectangle {
                        x: 1
                        y: 2
                        width: 8
                        height: 13
                        radius: 2
                        color: "transparent"
                        border.width: 1.2
                        border.color: batGauge.frameCol

                        // Внутренний клип для заполнения
                        Item {
                            anchors { fill: parent; margins: 1.5 }
                            clip: true

                            Rectangle {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: Math.max(2, Math.round((parent.height * batGauge.effPct) / 100.0))
                                color: batGauge.fillCol

                                Rectangle {
                                    x: -2
                                    y: 0
                                    width: 10
                                    height: 1.2
                                    rotation: -28
                                    color: "#ffffff"
                                    antialiasing: true
                                }
                            }
                        }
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
            color: bottomIsland.impactActive ? bottomIsland.inkColor : "#e0af68"
        }
    }
}
