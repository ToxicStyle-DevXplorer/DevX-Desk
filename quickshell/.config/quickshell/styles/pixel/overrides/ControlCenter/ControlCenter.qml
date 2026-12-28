pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../../../theme"
import "../../../../services"

Scope {
    id: rootScope

    // =========================================================================
    // ПРИВЯЗКА К ОБЩИМ СИНГЛТОНАМ (ЕДИНОЕ СОСТОЯНИЕ С BarDown_UI.qml)
    // =========================================================================
    readonly property bool hasSysVolume: typeof SystemState !== "undefined" && typeof SystemState.volume === "number"
    readonly property bool hasSysMuted: typeof SystemState !== "undefined" && typeof SystemState.muted === "boolean"
    readonly property bool hasSysBrightness: typeof SystemState !== "undefined" && typeof SystemState.brightness === "number"
    readonly property bool hasSysPowerProfile: typeof SystemState !== "undefined" && typeof SystemState.powerProfile === "string"
    readonly property bool hasSysBattery: typeof SystemState !== "undefined" && typeof SystemState.hasBattery === "boolean"
    readonly property bool hasNotifDnd: typeof NotifService !== "undefined" && typeof NotifService.dndEnabled === "boolean"

    // Локальные фоллбэки (если какого-то поля нет в SystemState / NotifService)
    property real localVolume: 0.72
    property bool localMuted: false
    property real localBrightness: 0.45
    property string localPowerProfile: "balanced"
    property string pendingPowerProfile: ""
    property bool localDnd: false
    property bool localHasBattery: true
    property int localBatteryPercent: 25
    property bool localBatteryCharging: false
    property bool localBatteryFull: false

    // Позиционирование доски-свитка прямо под BarDown_UI.qml
    property real scrollTopMargin: 64
    property real scrollRightMargin: 28

    // Единые реактивные свойства состояния системы
    readonly property real volumeLevel: hasSysVolume
        ? Math.max(0, Math.min(1, SystemState.volume / 100.0))
        : localVolume

    readonly property bool volumeMuted: hasSysMuted
        ? SystemState.muted
        : localMuted

    readonly property real brightnessLevel: hasSysBrightness
        ? Math.max(0, Math.min(1, SystemState.brightness / 100.0))
        : localBrightness

    readonly property string powerProfile: pendingPowerProfile !== ""
        ? pendingPowerProfile
        : (hasSysPowerProfile && SystemState.powerProfile !== "" ? SystemState.powerProfile : localPowerProfile)

    readonly property bool dndEnabled: hasNotifDnd
        ? NotifService.dndEnabled
        : localDnd

    readonly property int notifCount: (typeof NotifService !== "undefined"
                                       && NotifService.history
                                       && typeof NotifService.history.count === "number")
        ? NotifService.history.count
        : 0

    property bool nightEnabled: false
    property bool useHyprsunset: true // дополнительно запускать hyprsunset (если установлен)

    // Батарея (колодец) + демо-режим по двойному клику
    property string batteryTimeText: ""
    property bool batteryDemoOverride: false
    property int demoStep: 0 // 0=реал, 1=25% зарядка, 2=12% разряд, 3=68% зарядка
    property int demoPercent: 25
    property bool demoCharging: false

    readonly property bool batPresent: batteryDemoOverride
        ? true
        : (hasSysBattery ? SystemState.hasBattery : localHasBattery)

    readonly property int batteryPercent: batteryDemoOverride
        ? demoPercent
        : (hasSysBattery
            ? (SystemState.hasBattery ? Math.max(0, Math.min(100, Math.round(SystemState.batteryPercent))) : 100)
            : localBatteryPercent)

    readonly property bool batteryFull: batteryDemoOverride
        ? (demoPercent >= 100 && demoCharging)
        : (hasSysBattery
            ? (SystemState.hasBattery && String(SystemState.batteryStatus || "").toLowerCase() === "full")
            : localBatteryFull)

    readonly property bool batteryCharging: batteryDemoOverride
        ? demoCharging
        : (hasSysBattery
            ? (SystemState.hasBattery && (String(SystemState.batteryStatus || "").toLowerCase() === "charging"
                                          || String(SystemState.batteryStatus || "").toLowerCase() === "full"))
            : localBatteryCharging)

    // Палитра колодца: <=15% красный (совпадает с BarDown_UI.qml), <40% жёлтый, >=40% камень
    readonly property string wellState: !batPresent ? "normal"
                                      : (batteryPercent <= 15 ? "critical"
                                      : (batteryPercent < 40 ? "warn" : "normal"))

    // Шрифты из ../../../../theme с безопасным фоллбэком
    readonly property string fontDisplay: (typeof Theme !== "undefined" && Theme.fontDisplay) ? Theme.fontDisplay : "monospace"
    readonly property string fontMono: (typeof Theme !== "undefined" && Theme.fontMono) ? Theme.fontMono : "monospace"

    // =========================================================================
    // ЖЁСТКИЙ ПЕРГАМЕНТ + ДЕРЕВО (ПАЛИТРА)
    // =========================================================================
    readonly property color colWoodDark: "#3e2313"
    readonly property color colWoodMid: "#5e3820"
    readonly property color colWoodLight: "#7c4e2f"
    readonly property color colBrassDark: "#8f611f"
    readonly property color colBrassMid: "#cfa03b"
    readonly property color colBrassHi: "#f6d776"
    readonly property color colParchBase: "#ebd7ae"
    readonly property color colParchEdge: "#c9ab74"
    readonly property color colParchCard: "#f4e6c7"
    readonly property color colParchRecessed: "#dfd0ad"
    readonly property color colInkDark: "#342012"
    readonly property color colInkMuted: "#73573b"
    readonly property color colBorderInk: "#9c7c52"
    readonly property color colNightActive: "#b24c32"
    readonly property color colNightActiveBorder: "#6e2b1a"
    readonly property color colEcoDot: "#5a8c4a"

    function closeControlCenter(): void {
        if (typeof SystemState !== "undefined") {
            SystemState.controlCenterOpen = false;
        }
    }

    function toggleControlCenter(): void {
        if (typeof SystemState === "undefined") return;
        if (typeof SystemState.toggleControlCenter === "function") {
            SystemState.toggleControlCenter();
        } else {
            SystemState.controlCenterOpen = !SystemState.controlCenterOpen;
        }
    }

    // =========================================================================
    // СИСТЕМНЫЕ ПРОЦЕССЫ (PIPEWIRE, BRIGHTNESSCTL, POWERPROFILES, BAT, NIGHT)
    // =========================================================================
    Process {
        id: volReadProc
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{print $2, ($3 == \"[MUTED]\" ? 1 : 0)}'"]
        stdout: SplitParser {
            onRead: (line) => {
                const parts = line.trim().split(/\s+/);
                if (parts.length >= 1) {
                    const v = parseFloat(parts[0]);
                    if (!isNaN(v)) rootScope.localVolume = Math.max(0, Math.min(1, v));
                }
                if (parts.length >= 2) {
                    rootScope.localMuted = (parts[1] === "1");
                }
            }
        }
    }

    Process { id: volSetProc }
    Process { id: volMuteProc }

    function applyVolume(v: real): void {
        const clamped = Math.max(0, Math.min(1, v));
        const pct = Math.round(clamped * 100);
        localVolume = clamped;
        if (typeof SystemState !== "undefined" && typeof SystemState.setVolumePercent === "function") {
            SystemState.setVolumePercent(pct);
        } else {
            volSetProc.running = false;
            volSetProc.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", pct + "%"];
            volSetProc.running = true;
        }
    }

    function toggleMute(): void {
        if (typeof SystemState !== "undefined" && typeof SystemState.toggleMute === "function") {
            SystemState.toggleMute();
        } else {
            localMuted = !localMuted;
            volMuteProc.running = false;
            volMuteProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"];
            volMuteProc.running = true;
        }
    }

    Process {
        id: brtReadProc
        command: ["sh", "-c", "brightnessctl -m 2>/dev/null | awk -F, '{gsub(/%/, \"\", $4); print $4}'"]
        stdout: SplitParser {
            onRead: (line) => {
                const v = parseInt(line.trim(), 10);
                if (!isNaN(v)) rootScope.localBrightness = Math.max(0, Math.min(1, v / 100.0));
            }
        }
    }

    Process { id: brtSetProc }

    function applyBrightness(v: real): void {
        const clamped = Math.max(0.05, Math.min(1, v));
        const pct = Math.round(clamped * 100);
        localBrightness = clamped;
        if (typeof SystemState !== "undefined" && typeof SystemState.setBrightnessPercent === "function") {
            SystemState.setBrightnessPercent(pct);
        } else {
            brtSetProc.running = false;
            brtSetProc.command = ["brightnessctl", "set", pct + "%"];
            brtSetProc.running = true;
        }
    }

    Process {
        id: profileReadProc
        command: ["sh", "-c", "powerprofilesctl get 2>/dev/null"]
        stdout: SplitParser {
            onRead: (line) => {
                const p = line.trim();
                if (p === "power-saver" || p === "balanced" || p === "performance") {
                    rootScope.localPowerProfile = p;
                }
            }
        }
    }

    Process {
        id: profileSetProc
        onExited: {
            if (!rootScope.hasSysPowerProfile && !profileReadProc.running) {
                profileReadProc.running = true;
            }
        }
    }

    Timer {
        id: pendingProfileTimer
        interval: 1500
        repeat: false
        onTriggered: rootScope.pendingPowerProfile = ""
    }

    function applyPowerProfile(p: string): void {
        localPowerProfile = p;
        pendingPowerProfile = p;
        pendingProfileTimer.restart();
        if (typeof SystemState !== "undefined" && typeof SystemState.setPowerProfile === "function") {
            SystemState.setPowerProfile(p);
        } else {
            profileSetProc.running = false;
            profileSetProc.command = ["powerprofilesctl", "set", p];
            profileSetProc.running = true;
        }
    }

    Process {
        id: batReadProc
        command: ["sh", "-c",
            "B=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1); " +
            "if [ -n \"$B\" ]; then " +
            "  CAP=$(cat \"$B/capacity\" 2>/dev/null); " +
            "  ST=$(cat \"$B/status\" 2>/dev/null); " +
            "  UB=$(upower -e 2>/dev/null | grep BAT | head -n1); " +
            "  TM=\"\"; " +
            "  if [ -n \"$UB\" ]; then " +
            "    TM=$(upower -i \"$UB\" 2>/dev/null | awk -F: '/time to/{gsub(/^[ \\t]+/,\"\",$2); print $2; exit}'); " +
            "  fi; " +
            "  echo \"$CAP|$ST|$TM\"; " +
            "else " +
            "  echo \"NONE||\"; " +
            "fi"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                if (rootScope.batteryDemoOverride) return;
                const parts = line.trim().split("|");
                if (parts.length >= 1 && parts[0] === "NONE") {
                    rootScope.localHasBattery = false;
                    rootScope.batteryTimeText = "";
                    return;
                }
                if (parts.length >= 2) {
                    rootScope.localHasBattery = true;
                    const cap = parseInt(parts[0], 10);
                    if (!isNaN(cap)) rootScope.localBatteryPercent = Math.max(0, Math.min(100, cap));
                    const st = parts[1].trim().toLowerCase();
                    rootScope.localBatteryFull = (st === "full");
                    rootScope.localBatteryCharging = (st === "charging" || st === "full");
                    rootScope.batteryTimeText = (parts[2] && parts[2].trim() !== "") ? parts[2].trim() : "";
                }
            }
        }
    }

    // Ночной режим: тёплый оверлей по всему экрану + hyprsunset
    Process { id: nightProc }

    function toggleNight(): void {
        nightEnabled = !nightEnabled;
        if (useHyprsunset) {
            nightProc.running = false;
            if (nightEnabled) {
                nightProc.command = ["sh", "-c", "command -v hyprsunset >/dev/null 2>&1 && (pkill -x hyprsunset 2>/dev/null || true; sleep 0.05; hyprsunset -t 3700 </dev/null >/dev/null 2>&1 &) || true"];
            } else {
                nightProc.command = ["sh", "-c", "pkill -x hyprsunset 2>/dev/null || true"];
            }
            nightProc.running = true;
        }
    }

    function toggleDnd(): void {
        if (typeof NotifService !== "undefined" && typeof NotifService.toggleDnd === "function") {
            NotifService.toggleDnd();
        } else {
            localDnd = !localDnd;
            if (typeof SystemState !== "undefined" && SystemState.dnd !== undefined) {
                SystemState.dnd = localDnd;
            }
        }
    }

    function clearNotifications(): void {
        if (typeof NotifService !== "undefined") {
            if (typeof NotifService.clearHistory === "function") NotifService.clearHistory();
            else if (typeof NotifService.clearAll === "function") NotifService.clearAll();
            else if (NotifService.history && typeof NotifService.history.clear === "function") NotifService.history.clear();
        }
    }

    function pollAll(): void {
        if (!hasSysVolume && !volReadProc.running) volReadProc.running = true;
        if (!hasSysBrightness && !brtReadProc.running) brtReadProc.running = true;
        if (!hasSysPowerProfile && !profileReadProc.running) profileReadProc.running = true;
        if ((!hasSysBattery || (typeof SystemState !== "undefined" && SystemState.hasBattery)) && !batReadProc.running) {
            batReadProc.running = true;
        }
    }

    Timer {
        id: pollTimer
        interval: 4000
        running: typeof SystemState !== "undefined" && SystemState.controlCenterOpen === true
        repeat: true
        triggeredOnStart: true
        onTriggered: rootScope.pollAll()
    }

    Component.onDestruction: {
        pollTimer.stop();
        pendingProfileTimer.stop();
        openAnim.stop();
        closeAnim.stop();
    }

    // IpcHandler (target: "cc") убран, т.к. он уже зарегистрирован в components/ControlCenter/ControlCenter.qml

    // =========================================================================
    // 1. ЭКРАННЫЙ НОЧНОЙ ФИЛЬТР (ЖЕЛТЕЕТ ВЕСЬ ЭКРАН, ПОЛНОСТЬЮ CLICK-THROUGH)
    // =========================================================================
    PanelWindow {
        id: nightLightOverlay

        property real tintAlpha: rootScope.nightEnabled ? 0.24 : 0.0
        Behavior on tintAlpha {
            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
        }

        visible: tintAlpha > 0.002
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "transparent"
        mask: Region {} // пропускает все клики мыши насквозь

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(1.0, 0.72, 0.18, nightLightOverlay.tintAlpha)
        }

        Rectangle {
            anchors.fill: parent
            opacity: nightLightOverlay.tintAlpha * 1.4
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0.95, 0.56, 0.10, 0.22) }
                GradientStop { position: 0.35; color: "transparent" }
                GradientStop { position: 0.65; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(0.90, 0.48, 0.08, 0.28) }
            }
        }
    }

    // =========================================================================
    // 2. ОСНОВНОЕ ОКНО СВИТКА CONTROL CENTER (ПЛАВНОЕ, БЕЗ ТРЯСКИ)
    // =========================================================================
    PanelWindow {
        id: ccWindow

        readonly property bool isOpen: typeof SystemState !== "undefined" && SystemState.controlCenterOpen === true

        visible: isOpen || openAnim.running || closeAnim.running || unrollProg > 0.005
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        WlrLayershell.exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "transparent"

        Region { id: emptyMask }
        mask: isOpen ? null : emptyMask // во время закрытия клики сразу идут насквозь

        // --- Спокойное раскрытие свитка без маятника и отскока ---
        property real unrollProg: 0.0
        property real boardDropY: -8.0

        function startOpenAnim(): void {
            closeAnim.stop();
            openAnim.stop();
            openUnroll.from = unrollProg;
            openDrop.from = boardDropY;
            openAnim.start();
            Qt.callLater(() => {
                if (ccWindow.isOpen) ccKeyScope.forceActiveFocus();
            });
        }

        function startCloseAnim(): void {
            openAnim.stop();
            closeAnim.stop();
            closeUnroll.from = unrollProg;
            closeDrop.from = boardDropY;
            closeAnim.start();
        }

        ParallelAnimation {
            id: openAnim
            NumberAnimation {
                id: openUnroll
                target: ccWindow
                property: "unrollProg"
                to: 1.0
                duration: 260
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                id: openDrop
                target: ccWindow
                property: "boardDropY"
                to: 0.0
                duration: 240
                easing.type: Easing.OutCubic
            }
        }

        ParallelAnimation {
            id: closeAnim
            NumberAnimation {
                id: closeUnroll
                target: ccWindow
                property: "unrollProg"
                to: 0.0
                duration: 180
                easing.type: Easing.InCubic
            }
            NumberAnimation {
                id: closeDrop
                target: ccWindow
                property: "boardDropY"
                to: -6.0
                duration: 160
                easing.type: Easing.InCubic
            }
        }

        Connections {
            target: typeof SystemState !== "undefined" ? SystemState : null
            function onControlCenterOpenChanged() {
                if (SystemState.controlCenterOpen) {
                    rootScope.pollAll();
                    Qt.callLater(ccWindow.startOpenAnim);
                } else {
                    ccWindow.startCloseAnim();
                }
            }
        }

        Component.onCompleted: {
            if (isOpen) {
                rootScope.pollAll();
                Qt.callLater(ccWindow.startOpenAnim);
            }
        }

        // Клик по пустому фону (ЛКМ или ПКМ) закрывает панель
        MouseArea {
            anchors.fill: parent
            enabled: ccWindow.isOpen
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: rootScope.closeControlCenter()
        }

        FocusScope {
            id: ccKeyScope
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: rootScope.closeControlCenter()

            // =================================================================
            // ДОСКА-СВИТОК (ЯКОРЬ СВЕРХУ СПРАВА, НИЖЕ BarDown_UI.qml)
            // =================================================================
            Item {
                id: scrollBoard

                readonly property real fullParchmentH: 548
                readonly property real clampedUnroll: Math.max(0.0, Math.min(1.0, ccWindow.unrollProg))
                readonly property real currentParchmentH: Math.max(24, Math.round(fullParchmentH * clampedUnroll))

                width: 396
                height: 38 + currentParchmentH + 26
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: rootScope.scrollTopMargin
                anchors.rightMargin: rootScope.scrollRightMargin

                opacity: Math.max(0.0, Math.min(1.0, ccWindow.unrollProg * 1.45))
                transform: Translate { y: ccWindow.boardDropY }

                // Перехват всех кликов внутри доски
                MouseArea {
                    anchors.fill: parent
                    enabled: ccWindow.isOpen
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    onClicked: {}
                }

                // Мягкая падающая тень под доской
                Rectangle {
                    x: 16
                    y: 26
                    width: parent.width - 32
                    height: scrollBoard.currentParchmentH + 28
                    radius: 4
                    color: Qt.rgba(0.06, 0.03, 0.01, 0.42)
                    z: 0
                }

                // -------------------------------------------------------------
                // ВЕРХНИЕ ЛАТУННЫЕ ПЕТЛИ И ДЕРЕВЯННАЯ ПЕРЕКЛАДИНА
                // -------------------------------------------------------------
                Canvas {
                    id: topRollerCanvas
                    x: 0
                    y: 0
                    width: parent.width
                    height: 40
                    z: 10
                    smooth: false
                    renderStrategy: Canvas.Cooperative
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.imageSmoothingEnabled = false;
                        ctx.clearRect(0, 0, width, height);

                        function drawBracket(bx) {
                            ctx.fillStyle = "#2b170b";
                            ctx.fillRect(bx - 2, 0, 26, 16);
                            ctx.fillStyle = "#9c6d23";
                            ctx.fillRect(bx, 2, 22, 14);
                            ctx.fillStyle = "#dfb04b";
                            ctx.fillRect(bx + 2, 2, 18, 10);
                            ctx.fillStyle = "#fbe28a";
                            ctx.fillRect(bx + 4, 4, 14, 2);
                            ctx.fillStyle = "#3b2210";
                            ctx.fillRect(bx + 8, 6, 6, 6);
                            ctx.fillStyle = "#8a5c1d";
                            ctx.fillRect(bx + 10, 8, 2, 2);
                        }
                        drawBracket(54);
                        drawBracket(width - 76);

                        ctx.fillStyle = "#241309";
                        ctx.fillRect(10, 14, width - 20, 24);
                        ctx.fillStyle = "#5c361f";
                        ctx.fillRect(14, 16, width - 28, 20);
                        ctx.fillStyle = "#7e4f30";
                        ctx.fillRect(14, 18, width - 28, 4);
                        ctx.fillStyle = "#482815";
                        ctx.fillRect(24, 24, 110, 2);
                        ctx.fillRect(160, 22, 130, 2);
                        ctx.fillRect(210, 28, 95, 2);
                        ctx.fillRect(46, 30, 84, 2);
                        ctx.fillStyle = "#3b2010";
                        ctx.fillRect(14, 32, width - 28, 4);

                        function drawCap(cx) {
                            ctx.fillStyle = "#241309";
                            ctx.fillRect(cx, 12, 16, 28);
                            ctx.fillStyle = "#966622";
                            ctx.fillRect(cx + 2, 14, 12, 24);
                            ctx.fillStyle = "#d9a944";
                            ctx.fillRect(cx + 4, 16, 8, 18);
                            ctx.fillStyle = "#f9df84";
                            ctx.fillRect(cx + 4, 16, 6, 4);
                        }
                        drawCap(4);
                        drawCap(width - 20);
                    }
                }

                // -------------------------------------------------------------
                // ЖЁСТКИЙ ПЕРГАМЕНТ (РАСКРЫВАЕТСЯ ВНИЗ С КЛИППИНГОМ)
                // -------------------------------------------------------------
                Item {
                    id: parchmentClip
                    x: 18
                    y: 36
                    width: parent.width - 36
                    height: scrollBoard.currentParchmentH
                    clip: true
                    z: 4

                    Canvas {
                        id: parchmentCanvas
                        x: 0
                        y: 0
                        width: parchmentClip.width
                        height: scrollBoard.fullParchmentH
                        smooth: false
                        renderStrategy: Canvas.Cooperative
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Component.onCompleted: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.imageSmoothingEnabled = false;
                            const w = width;
                            const h = height;
                            ctx.clearRect(0, 0, w, h);

                            ctx.fillStyle = "#4b331c";
                            ctx.fillRect(2, 0, w - 4, h);
                            ctx.fillStyle = "#c8a870";
                            ctx.fillRect(5, 0, w - 10, h);
                            ctx.fillStyle = "#ead6ac";
                            ctx.fillRect(11, 4, w - 22, h - 8);
                            ctx.fillStyle = "#f3e4c3";
                            ctx.fillRect(17, 10, w - 34, h - 20);

                            ctx.fillStyle = Qt.rgba(0.24, 0.14, 0.06, 0.34);
                            ctx.fillRect(5, 0, w - 10, 8);
                            ctx.fillStyle = Qt.rgba(0.24, 0.14, 0.06, 0.14);
                            ctx.fillRect(5, 8, w - 10, 6);
                            ctx.fillStyle = Qt.rgba(0.24, 0.14, 0.06, 0.24);
                            ctx.fillRect(5, h - 10, w - 10, 10);

                            let seed = 1337;
                            function rnd() {
                                seed = (seed * 16807) % 2147483647;
                                return (seed - 1) / 2147483646;
                            }
                            for (let i = 0; i < 240; i++) {
                                const px = 14 + Math.floor(rnd() * (w - 28));
                                const py = 12 + Math.floor(rnd() * (h - 24));
                                const sw = rnd() > 0.72 ? 4 : 2;
                                ctx.fillStyle = rnd() > 0.5
                                    ? "rgba(148, 114, 68, 0.16)"
                                    : "rgba(255, 248, 226, 0.32)";
                                ctx.fillRect(px, py, sw, 2);
                            }

                            ctx.fillStyle = "rgba(138, 102, 56, 0.14)";
                            ctx.fillRect(18, 198, w - 36, 2);
                            ctx.fillRect(18, 368, w - 36, 2);
                            ctx.fillStyle = "rgba(255, 249, 232, 0.28)";
                            ctx.fillRect(18, 200, w - 36, 1);

                            const leftNotches  = [[44, 6, 14], [116, 8, 22], [218, 6, 16], [308, 8, 24], [430, 6, 18]];
                            const rightNotches = [[72, 8, 20], [164, 6, 16], [264, 8, 26], [386, 6, 18], [468, 8, 16]];
                            for (let i = 0; i < leftNotches.length; i++) {
                                const n = leftNotches[i];
                                ctx.clearRect(0, n[0], n[1], n[2]);
                                ctx.fillStyle = "#4b331c";
                                ctx.fillRect(n[1], n[0], 3, n[2]);
                                ctx.fillRect(2, n[0] - 2, n[1] + 1, 2);
                                ctx.fillRect(2, n[0] + n[2], n[1] + 1, 2);
                            }
                            for (let i = 0; i < rightNotches.length; i++) {
                                const n = rightNotches[i];
                                ctx.clearRect(w - n[1], n[0], n[1], n[2]);
                                ctx.fillStyle = "#4b331c";
                                ctx.fillRect(w - n[1] - 3, n[0], 3, n[2]);
                                ctx.fillRect(w - n[1] - 3, n[0] - 2, n[1] + 1, 2);
                                ctx.fillRect(w - n[1] - 3, n[0] + n[2], n[1] + 1, 2);
                            }

                            ctx.fillStyle = "#8e6d42";
                            const m = 13;
                            for (let x = m; x < w - m; x += 10) {
                                ctx.fillRect(x, 10, 6, 2);
                                ctx.fillRect(x, h - 12, 6, 2);
                            }
                            for (let y = 14; y < h - 14; y += 10) {
                                ctx.fillRect(m, y, 2, 6);
                                ctx.fillRect(w - m - 2, y, 2, 6);
                            }

                            const rivets = [[m - 1, 9], [w - m - 3, 9], [m - 1, h - 13], [w - m - 3, h - 13]];
                            for (let r = 0; r < rivets.length; r++) {
                                ctx.fillStyle = "#5a3918";
                                ctx.fillRect(rivets[r][0], rivets[r][1], 4, 4);
                                ctx.fillStyle = "#e6b952";
                                ctx.fillRect(rivets[r][0] + 1, rivets[r][1] + 1, 2, 2);
                            }
                        }
                    }

                    // =========================================================
                    // КОНТЕНТ ВНУТРИ ПЕРГАМЕНТА
                    // =========================================================
                    ColumnLayout {
                        id: contentCol
                        x: 24
                        y: 22
                        width: parchmentClip.width - 48
                        spacing: 12

                        // -----------------------------------------------------
                        // ВЕРХНИЙ БЛОК: СЛЕВА VOL/BRT, СПРАВА КОЛОДЕЦ + ПРОФИЛИ + DND/NIGHT
                        // -----------------------------------------------------
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            RowLayout {
                                spacing: 10
                                Layout.alignment: Qt.AlignTop

                                WoodenSlider {
                                    label: "VOL"
                                    iconType: "vol"
                                    value: rootScope.volumeLevel
                                    muted: rootScope.volumeMuted
                                    onUserChanged: (v) => rootScope.applyVolume(v)
                                    onIconClicked: rootScope.toggleMute()
                                }

                                WoodenSlider {
                                    label: "BRT"
                                    iconType: "brt"
                                    value: rootScope.brightnessLevel
                                    muted: false
                                    onUserChanged: (v) => rootScope.applyBrightness(v)
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: 227
                                color: Qt.alpha(rootScope.colBorderInk, 0.45)
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                spacing: 10

                                // 1. КАРТОЧКА БАТАРЕИ-КОЛОДЦА
                                Rectangle {
                                    id: wellBatteryCard
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 74
                                    radius: 4
                                    color: rootScope.wellState === "critical"
                                           ? "#f2d2c9"
                                           : (rootScope.wellState === "warn" ? "#f4e3b8" : "#e8d3a8")
                                    border.width: 2
                                    border.color: rootScope.wellState === "critical"
                                                  ? "#b83226"
                                                  : (rootScope.wellState === "warn" ? "#c28b22" : rootScope.colBorderInk)
                                    scale: wellMa.pressed ? 0.97 : 1.0

                                    Behavior on color { ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                    Behavior on border.color { ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: wellMa.pressed ? 90 : 210
                                            easing.type: wellMa.pressed ? Easing.OutQuad : Easing.OutBack
                                            easing.overshoot: wellMa.pressed ? 0 : 1.3
                                        }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        radius: 2
                                        color: "transparent"
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.35)
                                    }

                                    MouseArea {
                                        id: wellMa
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onDoubleClicked: {
                                            rootScope.demoStep = (rootScope.demoStep + 1) % 4;
                                            if (rootScope.demoStep === 0) {
                                                rootScope.batteryDemoOverride = false;
                                                rootScope.pollAll();
                                            } else if (rootScope.demoStep === 1) {
                                                rootScope.batteryDemoOverride = true;
                                                rootScope.demoPercent = 25;
                                                rootScope.demoCharging = true;
                                            } else if (rootScope.demoStep === 2) {
                                                rootScope.batteryDemoOverride = true;
                                                rootScope.demoPercent = 12;
                                                rootScope.demoCharging = false;
                                            } else {
                                                rootScope.batteryDemoOverride = true;
                                                rootScope.demoPercent = 68;
                                                rootScope.demoCharging = true;
                                            }
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 8

                                        WellBatterySprite {
                                            Layout.preferredWidth: 58
                                            Layout.preferredHeight: 58
                                            Layout.alignment: Qt.AlignVCenter
                                            percent: rootScope.batteryPercent
                                            charging: rootScope.batteryCharging
                                            wellState: rootScope.wellState
                                            active: ccWindow.isOpen
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 4

                                                Text {
                                                    text: rootScope.batPresent ? (rootScope.batteryPercent + "%") : "AC"
                                                    textFormat: Text.PlainText
                                                    font.family: rootScope.fontDisplay
                                                    font.pixelSize: 21
                                                    font.bold: true
                                                    color: rootScope.wellState === "critical"
                                                           ? "#a82419"
                                                           : (rootScope.wellState === "warn" ? "#8c5b08" : rootScope.colInkDark)
                                                    Behavior on color { ColorAnimation { duration: 240 } }
                                                }

                                                Text {
                                                    text: rootScope.batPresent ? "BAT" : "PWR"
                                                    textFormat: Text.PlainText
                                                    font.family: rootScope.fontMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    color: rootScope.colInkMuted
                                                    Layout.alignment: Qt.AlignBaseline
                                                }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 7
                                                radius: 1
                                                color: "#c7b189"
                                                border.width: 1
                                                border.color: "#7a5d3b"

                                                Rectangle {
                                                    x: 1
                                                    y: 1
                                                    height: parent.height - 2
                                                    width: Math.max(2, Math.round((parent.width - 2) * (rootScope.batteryPercent / 100.0)))
                                                    color: rootScope.wellState === "critical"
                                                           ? "#d93829"
                                                           : (rootScope.wellState === "warn" ? "#e0a224" : "#3a8cc4")
                                                    Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                                    Behavior on color { ColorAnimation { duration: 240; easing.type: Easing.OutCubic } }

                                                    Rectangle {
                                                        anchors.top: parent.top
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        height: 2
                                                        color: Qt.rgba(1, 1, 1, 0.35)
                                                    }
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: !rootScope.batPresent
                                                      ? "AC POWER · NO BATTERY"
                                                      : (rootScope.batteryFull
                                                         ? ("FULL · WATER " + rootScope.batteryPercent + "%")
                                                         : (rootScope.batteryCharging
                                                            ? ("CHARGING · WATER " + rootScope.batteryPercent + "%")
                                                            : ("DISCHARGING" + (rootScope.batteryTimeText !== "" ? (" · " + rootScope.batteryTimeText) : ""))))
                                                textFormat: Text.PlainText
                                                font.family: rootScope.fontMono
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: rootScope.batteryCharging ? "#286b99" : rootScope.colInkMuted
                                                Behavior on color { ColorAnimation { duration: 220 } }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: Qt.alpha(rootScope.colBorderInk, 0.45)
                                }

                                // 2. ПЕРЕКЛЮЧАТЕЛЬ ПРОФИЛЕЙ (ECO | BAL | PERF) В СТИЛЕ iOS UISegmentedControl
                                Item {
                                    id: segBar
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34

                                    readonly property int activeIndex: rootScope.powerProfile === "power-saver" ? 0
                                                                     : (rootScope.powerProfile === "performance" ? 2 : 1)
                                    readonly property real segGap: 3
                                    readonly property real innerW: Math.max(0, width - 6)
                                    readonly property real segW: (innerW - segGap * 2) / 3.0
                                    property int pressedIndex: -1
                                    property bool animReady: false

                                    Component.onCompleted: Qt.callLater(() => segBar.animReady = true)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 4
                                        color: rootScope.colParchRecessed
                                        border.width: 2
                                        border.color: rootScope.colBorderInk
                                    }

                                    Item {
                                        id: segInner
                                        anchors.fill: parent
                                        anchors.margins: 3

                                        // Тонкие разделители между неактивными сегментами (как в iOS)
                                        Repeater {
                                            model: 2
                                            delegate: Rectangle {
                                                required property int index
                                                x: Math.round((index + 1) * segBar.segW + index * segBar.segGap + segBar.segGap / 2.0)
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 1
                                                height: parent.height - 10
                                                color: Qt.alpha(rootScope.colBorderInk, 0.55)
                                                opacity: (segBar.activeIndex !== index && segBar.activeIndex !== index + 1) ? 1.0 : 0.0
                                                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                            }
                                        }

                                        // Единый скользящий золотой индикатор (iOS fluid segment pill)
                                        Rectangle {
                                            id: segThumb
                                            y: 0
                                            height: segInner.height
                                            width: segBar.segW
                                            x: segBar.activeIndex * (segBar.segW + segBar.segGap)
                                            radius: 3
                                            color: "#d69838"
                                            border.width: 2
                                            border.color: "#7d4f16"
                                            scale: segBar.pressedIndex === segBar.activeIndex ? 0.94 : 1.0
                                            z: 1

                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.margins: 2
                                                height: 2
                                                radius: 1
                                                color: Qt.rgba(1, 0.93, 0.72, 0.48)
                                            }

                                            Behavior on x {
                                                enabled: segBar.animReady && ccWindow.isOpen && segBar.segW > 0
                                                SpringAnimation {
                                                    spring: 5.4
                                                    damping: 0.62
                                                    epsilon: 0.2
                                                }
                                            }
                                            Behavior on scale {
                                                NumberAnimation {
                                                    duration: segBar.pressedIndex === segBar.activeIndex ? 90 : 210
                                                    easing.type: segBar.pressedIndex === segBar.activeIndex ? Easing.OutQuad : Easing.OutBack
                                                    easing.overshoot: segBar.pressedIndex === segBar.activeIndex ? 0 : 1.35
                                                }
                                            }
                                        }

                                        Row {
                                            anchors.fill: parent
                                            spacing: segBar.segGap
                                            z: 2

                                            Repeater {
                                                model: [
                                                    { id: "power-saver", label: "ECO", showDot: true },
                                                    { id: "balanced", label: "BAL", showDot: false },
                                                    { id: "performance", label: "PERF", showDot: false }
                                                ]

                                                delegate: Item {
                                                    id: segItem
                                                    required property var modelData
                                                    required property int index

                                                    width: segBar.segW
                                                    height: segInner.height

                                                    readonly property bool isActive: segBar.activeIndex === index
                                                    readonly property bool isHover: segMa.containsMouse && !isActive

                                                    // Мягкая подсветка при наведении (не перекрывает скользящую капсулу)
                                                    Rectangle {
                                                        anchors.fill: parent
                                                        anchors.margins: 1
                                                        radius: 2
                                                        color: "#f7ebd1"
                                                        opacity: segItem.isHover ? 0.55 : 0.0
                                                        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                                    }

                                                    Row {
                                                        anchors.centerIn: parent
                                                        spacing: 4
                                                        scale: segMa.pressed ? 0.90 : 1.0

                                                        Behavior on scale {
                                                            NumberAnimation {
                                                                duration: segMa.pressed ? 90 : 220
                                                                easing.type: segMa.pressed ? Easing.OutQuad : Easing.OutBack
                                                                easing.overshoot: segMa.pressed ? 0 : 1.45
                                                            }
                                                        }

                                                        Rectangle {
                                                            visible: segItem.modelData.showDot
                                                            width: 6
                                                            height: 6
                                                            radius: 3
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            color: segItem.isActive ? "#2d5c20" : rootScope.colEcoDot
                                                            Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                                        }

                                                        Text {
                                                            text: segItem.modelData.label
                                                            textFormat: Text.PlainText
                                                            font.family: rootScope.fontMono
                                                            font.pixelSize: 10
                                                            font.bold: true
                                                            color: segItem.isActive ? "#2b1608" : rootScope.colInkDark
                                                            Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: segMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onPressed: segBar.pressedIndex = segItem.index
                                                        onReleased: if (segBar.pressedIndex === segItem.index) segBar.pressedIndex = -1
                                                        onCanceled: if (segBar.pressedIndex === segItem.index) segBar.pressedIndex = -1
                                                        onClicked: rootScope.applyPowerProfile(segItem.modelData.id)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // 3. КВАДРАТНЫЕ КНОПКИ DND И NIGHT (iOS Control Center Tiles)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    SquareToggleBtn {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 88
                                        title: "DND"
                                        subtitle: rootScope.dndEnabled ? "ON" : "OFF"
                                        active: rootScope.dndEnabled
                                        iconKind: "bell"
                                        animateChanges: ccWindow.isOpen
                                        onClicked: rootScope.toggleDnd()
                                    }

                                    SquareToggleBtn {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 88
                                        title: "NIGHT"
                                        subtitle: rootScope.nightEnabled ? "ON" : "OFF"
                                        active: rootScope.nightEnabled
                                        iconKind: "moon"
                                        animateChanges: ccWindow.isOpen
                                        onClicked: rootScope.toggleNight()
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 2
                            color: Qt.alpha(rootScope.colBorderInk, 0.48)
                        }

                        // -----------------------------------------------------
                        // СЕКЦИЯ УВЕДОМЛЕНИЙ: NOTIFS (N) + CLEAR
                        // -----------------------------------------------------
                        RowLayout {
                            id: notifsHeader
                            Layout.fillWidth: true

                            readonly property int notifCount: rootScope.notifCount

                            Text {
                                text: "NOTIFS (" + notifsHeader.notifCount + ")"
                                textFormat: Text.PlainText
                                font.family: rootScope.fontDisplay
                                font.pixelSize: 13
                                font.bold: true
                                color: rootScope.colInkDark
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                id: clearBtn
                                width: 58
                                height: 24
                                radius: 3
                                color: clearMa.pressed ? "#d6be92" : (clearMa.containsMouse ? "#f8eed6" : rootScope.colParchCard)
                                border.width: 2
                                border.color: rootScope.colBorderInk
                                scale: clearMa.pressed ? 0.92 : (clearMa.containsMouse ? 1.02 : 1.0)

                                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on scale {
                                    NumberAnimation {
                                        duration: clearMa.pressed ? 90 : 210
                                        easing.type: clearMa.pressed ? Easing.OutQuad : Easing.OutBack
                                        easing.overshoot: clearMa.pressed ? 0 : 1.35
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "CLEAR"
                                    textFormat: Text.PlainText
                                    font.family: rootScope.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: rootScope.colInkDark
                                }

                                MouseArea {
                                    id: clearMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: rootScope.clearNotifications()
                                }
                            }
                        }

                        // СПИСОК УВЕДОМЛЕНИЙ
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 214

                            ListView {
                                id: notifList
                                anchors.fill: parent
                                spacing: 8
                                clip: true
                                model: (typeof NotifService !== "undefined" && NotifService.history) ? NotifService.history : null

                                add: Transition {
                                    ParallelAnimation {
                                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
                                        NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 220; easing.type: Easing.OutCubic }
                                    }
                                }
                                remove: Transition {
                                    ParallelAnimation {
                                        NumberAnimation { property: "opacity"; to: 0; duration: 170; easing.type: Easing.InCubic }
                                        NumberAnimation { property: "scale"; to: 0.94; duration: 170; easing.type: Easing.InCubic }
                                    }
                                }
                                displaced: Transition {
                                    NumberAnimation { properties: "x,y"; duration: 220; easing.type: Easing.OutCubic }
                                }

                                delegate: Rectangle {
                                    id: notifItem
                                    required property var modelData
                                    required property int index

                                    width: notifList.width
                                    height: 64
                                    radius: 3
                                    color: rootScope.colParchCard
                                    border.width: 2
                                    border.color: "#b7996e"

                                    readonly property var itemData: modelData ? modelData : ({})
                                    readonly property string appStr: String(itemData.appName || itemData.app || "SYSTEM").toUpperCase()
                                    readonly property string timeStr: itemData.time ? (" · " + String(itemData.time)) : ""
                                    readonly property string summaryStr: String(itemData.summary || itemData.title || "Notification")
                                    readonly property string bodyStr: String(itemData.body || "")
                                    readonly property color barColor: appStr.indexOf("BAT") >= 0 ? "#628b54"
                                                                    : (appStr.indexOf("TERM") >= 0 ? "#a94330" : "#d49535")

                                    Rectangle {
                                        x: 5
                                        y: 6
                                        width: 5
                                        height: parent.height - 12
                                        radius: 1
                                        color: notifItem.barColor
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 16
                                        anchors.rightMargin: 10
                                        anchors.topMargin: 6
                                        anchors.bottomMargin: 6
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: notifItem.appStr + notifItem.timeStr
                                            textFormat: Text.PlainText
                                            font.family: rootScope.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: rootScope.colInkMuted
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: notifItem.summaryStr
                                            textFormat: Text.PlainText
                                            font.family: rootScope.fontDisplay
                                            font.pixelSize: 12
                                            font.bold: true
                                            color: rootScope.colInkDark
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: notifItem.bodyStr
                                            textFormat: Text.PlainText
                                            font.family: rootScope.fontDisplay
                                            font.pixelSize: 10
                                            color: rootScope.colInkMuted
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width
                                height: 54
                                radius: 3
                                opacity: notifList.count === 0 ? 1.0 : 0.0
                                visible: opacity > 0.01
                                color: Qt.alpha(rootScope.colParchCard, 0.72)
                                border.width: 1
                                border.color: Qt.alpha(rootScope.colBorderInk, 0.55)

                                Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "NO NEW SCROLLS"
                                    textFormat: Text.PlainText
                                    font.family: rootScope.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: rootScope.colInkMuted
                                }
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // НИЖНИЙ ДЕРЕВЯННЫЙ ВАЛИК С ЛАТУННЫМИ НАБАЛДАШНИКАМИ
                // -------------------------------------------------------------
                Canvas {
                    id: bottomRollerCanvas
                    x: 0
                    y: 32 + scrollBoard.currentParchmentH
                    width: parent.width
                    height: 28
                    z: 10
                    smooth: false
                    renderStrategy: Canvas.Cooperative
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.imageSmoothingEnabled = false;
                        ctx.clearRect(0, 0, width, height);

                        ctx.fillStyle = "#241309";
                        ctx.fillRect(14, 2, width - 28, 24);
                        ctx.fillStyle = "#5c361f";
                        ctx.fillRect(18, 4, width - 36, 20);
                        ctx.fillStyle = "#7e4f30";
                        ctx.fillRect(18, 6, width - 36, 4);
                        ctx.fillStyle = "#472714";
                        ctx.fillRect(36, 12, 120, 2);
                        ctx.fillRect(184, 14, 140, 2);
                        ctx.fillStyle = "#3a1f0f";
                        ctx.fillRect(18, 20, width - 36, 4);

                        function drawKnob(kx, isLeft) {
                            ctx.fillStyle = "#241309";
                            ctx.fillRect(kx, 4, 16, 20);
                            ctx.fillRect(isLeft ? kx - 4 : kx + 14, 8, 6, 12);
                            ctx.fillStyle = "#966622";
                            ctx.fillRect(kx + 2, 6, 12, 16);
                            ctx.fillStyle = "#d9a944";
                            ctx.fillRect(kx + 4, 8, 8, 12);
                            ctx.fillRect(isLeft ? kx - 2 : kx + 12, 10, 4, 8);
                            ctx.fillStyle = "#fae086";
                            ctx.fillRect(kx + 4, 8, 4, 4);
                        }
                        drawKnob(4, true);
                        drawKnob(width - 20, false);
                    }
                }
            }
        }
    }

    // =========================================================================
    // КОМПОНЕНТ 1: ДРЕВНЕРУССКИЙ КАМЕННЫЙ КОЛОДЕЦ (2-КАДРОВЫЙ СПРАЙТ ЗАРЯДА)
    // =========================================================================
    component WellBatterySprite: Item {
        id: wellRoot

        property int percent: 25
        property bool charging: false
        property string wellState: "normal"
        property bool active: true

        property int animFrame: 0
        property real pulsePhase: 0.0

        onPercentChanged: spriteCanvas.requestPaint()
        onChargingChanged: {
            if (!charging) animFrame = 0;
            spriteCanvas.requestPaint();
        }
        onWellStateChanged: spriteCanvas.requestPaint()
        onAnimFrameChanged: spriteCanvas.requestPaint()

        Timer {
            interval: 420
            running: wellRoot.charging && wellRoot.active
            repeat: true
            onTriggered: wellRoot.animFrame = (wellRoot.animFrame === 0 ? 1 : 0)
        }

        SequentialAnimation {
            running: wellRoot.active && wellRoot.wellState !== "normal"
            loops: Animation.Infinite
            NumberAnimation { target: wellRoot; property: "pulsePhase"; from: 0.25; to: 1.0; duration: 750; easing.type: Easing.InOutSine }
            NumberAnimation { target: wellRoot; property: "pulsePhase"; from: 1.0; to: 0.25; duration: 750; easing.type: Easing.InOutSine }
        }

        Rectangle {
            anchors.centerIn: parent
            width: parent.width - 4
            height: parent.height - 6
            radius: 10
            visible: wellRoot.wellState !== "normal"
            color: wellRoot.wellState === "critical" ? "#ff3b2d" : "#f5b82e"
            opacity: (wellRoot.wellState === "critical" ? 0.34 : 0.26) * (0.55 + 0.45 * wellRoot.pulsePhase)
        }

        Canvas {
            id: spriteCanvas
            anchors.fill: parent
            smooth: false
            renderStrategy: Canvas.Cooperative
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.imageSmoothingEnabled = false;
                ctx.clearRect(0, 0, width, height);

                const px = Math.max(1, Math.floor(Math.min(width, height) / 28));
                const ox = Math.floor((width - px * 28) / 2);
                const oy = Math.floor((height - px * 28) / 2);

                function p(x, y, w, h, col) {
                    ctx.fillStyle = col;
                    ctx.fillRect(ox + x * px, oy + y * px, w * px, h * px);
                }

                let stoneDark  = "#4a443d";
                let stoneMid   = "#7d756b";
                let stoneLight = "#aba396";
                let stoneRim   = "#c2bab0";
                let waterDark  = "#246696";
                let waterMid   = "#3d94cf";
                let waterHi    = "#7fd0ff";

                if (wellRoot.wellState === "critical") {
                    stoneDark  = "#661712";
                    stoneMid   = "#b82e23";
                    stoneLight = "#e84a3c";
                    stoneRim   = "#ff7d6e";
                    waterDark  = "#7d1610";
                    waterMid   = "#d43326";
                    waterHi    = "#ff8678";
                } else if (wellRoot.wellState === "warn") {
                    stoneDark  = "#69480e";
                    stoneMid   = "#b8821d";
                    stoneLight = "#e3ad34";
                    stoneRim   = "#ffda6b";
                    waterDark  = "#2d6d8c";
                    waterMid   = "#55a4c9";
                    waterHi    = "#ffe799";
                }

                p(4, 25, 16, 2, "rgba(45, 28, 14, 0.35)");
                p(4, 13, 16, 13, "#2b1c12");
                p(5, 13, 14, 2, stoneRim);
                p(4, 14, 2, 2, stoneLight);
                p(18, 14, 2, 2, stoneMid);

                p(6, 14, 12, 3, "#1f1814");
                const fillRows = Math.max(1, Math.round((wellRoot.percent / 100.0) * 3));
                p(6, 17 - fillRows, 12, fillRows, waterMid);
                p(7, 17 - fillRows, 6, 1, waterHi);

                p(5, 17, 4, 2, stoneLight); p(9, 17, 1, 2, stoneDark);
                p(10, 17, 5, 2, stoneMid);  p(15, 17, 1, 2, stoneDark);
                p(16, 17, 3, 2, stoneLight);
                p(5, 19, 14, 1, stoneDark);

                p(5, 20, 2, 2, stoneMid);   p(7, 20, 1, 2, stoneDark);
                p(8, 20, 5, 2, stoneLight); p(13, 20, 1, 2, stoneDark);
                p(14, 20, 5, 2, stoneMid);
                p(5, 22, 14, 1, stoneDark);

                p(5, 23, 5, 2, stoneMid);   p(10, 23, 1, 2, stoneDark);
                p(11, 23, 4, 2, stoneLight); p(15, 23, 1, 2, stoneDark);
                p(16, 23, 3, 2, stoneDark);

                p(10, 18, 4, 6, "#2b1c12");
                const gaugeH = Math.max(0, Math.round((wellRoot.percent / 100.0) * 4));
                if (gaugeH > 0) {
                    p(11, 23 - gaugeH, 2, gaugeH, waterMid);
                    p(11, 23 - gaugeH, 1, 1, waterHi);
                }

                const woodB1 = "#8a562d";
                const woodB2 = "#5e381a";
                const ironB  = "#4d4d52";

                if (!wellRoot.charging) {
                    p(21, 25, 6, 1, "rgba(45, 28, 14, 0.35)");
                    p(22, 19, 4, 1, ironB);
                    p(21, 20, 1, 1, ironB);
                    p(26, 20, 1, 1, ironB);
                    p(21, 20, 6, 5, "#2b1c12");
                    p(22, 21, 4, 3, woodB1);
                    p(24, 21, 2, 3, woodB2);
                    p(21, 22, 6, 1, ironB);
                    if (wellRoot.percent >= 40) {
                        p(22, 20, 4, 1, waterHi);
                    }
                } else if (wellRoot.animFrame === 0) {
                    p(14, 2, 5, 5, "#2b1c12");
                    p(13, 3, 5, 4, "#2b1c12");
                    p(15, 3, 3, 3, woodB1);
                    p(14, 4, 3, 2, woodB2);
                    p(16, 3, 1, 3, ironB);
                    p(17, 1, 2, 2, ironB);

                    p(12, 5, 2, 2, waterHi);
                    p(11, 7, 2, 4, waterMid);
                    p(11, 8, 1, 3, waterHi);
                    p(11, 11, 2, 4, waterMid);
                    p(12, 12, 1, 2, waterHi);

                    p(9, 13, 1, 1, waterHi);
                    p(14, 13, 1, 1, waterHi);
                    p(10, 12, 1, 1, waterMid);
                } else {
                    p(11, 1, 2, 2, ironB);
                    p(9, 3, 6, 1, ironB);
                    p(9, 4, 1, 1, ironB);
                    p(14, 4, 1, 1, ironB);
                    p(9, 4, 6, 6, "#2b1c12");
                    p(10, 5, 4, 4, woodB1);
                    p(12, 5, 2, 4, woodB2);
                    p(9, 7, 6, 1, ironB);
                    p(10, 4, 4, 1, waterHi);
                    p(11, 11, 2, 2, waterHi);
                }
            }
        }
    }

    // =========================================================================
    // КОМПОНЕНТ 2: ДЕРЕВЯННЫЙ ВЕРТИКАЛЬНЫЙ СЛАЙДЕР (VOL / BRT)
    // =========================================================================
    component WoodenSlider: Rectangle {
        id: slRoot

        property string label: "VOL"
        property string iconType: "vol" // "vol" | "brt"
        property real value: 0.5
        property bool muted: false
        property bool dragging: false
        property real dragValue: 0.5
        readonly property real displayValue: dragging ? dragValue : value

        signal userChanged(real val)
        signal iconClicked()

        onMutedChanged: slIcon.requestPaint()
        onIconTypeChanged: slIcon.requestPaint()

        Layout.preferredWidth: 56
        Layout.preferredHeight: 227
        radius: 4
        color: rootScope.colWoodMid
        border.width: 2
        border.color: rootScope.colWoodDark

        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: 2
            color: "transparent"
            border.width: 1
            border.color: rootScope.colWoodLight
        }

        Canvas {
            id: slIcon
            anchors.top: parent.top
            anchors.topMargin: 10
            anchors.horizontalCenter: parent.horizontalCenter
            width: 24
            height: 24
            smooth: false
            renderStrategy: Canvas.Cooperative
            scale: slIconMa.pressed ? 0.88 : 1.0
            Behavior on scale {
                NumberAnimation {
                    duration: slIconMa.pressed ? 80 : 190
                    easing.type: slIconMa.pressed ? Easing.OutQuad : Easing.OutBack
                    easing.overshoot: slIconMa.pressed ? 0 : 1.4
                }
            }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.imageSmoothingEnabled = false;
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = (slRoot.iconType === "vol" && slRoot.muted) ? "#d97b6c" : "#e6cfa8";
                const s = 2;
                function r(x, y, w, h) { ctx.fillRect(x * s, y * s, w * s, h * s); }

                if (slRoot.iconType === "vol") {
                    r(1, 4, 3, 4);
                    r(4, 3, 1, 6);
                    r(5, 2, 1, 8);
                    r(6, 1, 1, 10);
                    if (slRoot.muted) {
                        r(8, 3, 1, 1); r(10, 3, 1, 1);
                        r(9, 4, 1, 2);
                        r(8, 6, 1, 1); r(10, 6, 1, 1);
                    } else {
                        r(8, 4, 1, 4);
                        r(10, 3, 1, 6);
                        r(9, 2, 1, 1);
                        r(9, 9, 1, 1);
                    }
                } else {
                    r(4, 4, 4, 4);
                    r(5, 1, 2, 2);
                    r(5, 9, 2, 2);
                    r(1, 5, 2, 2);
                    r(9, 5, 2, 2);
                    r(2, 2, 1, 1);
                    r(9, 2, 1, 1);
                    r(2, 9, 1, 1);
                    r(9, 9, 1, 1);
                }
            }

            MouseArea {
                id: slIconMa
                anchors.fill: parent
                enabled: slRoot.iconType === "vol"
                cursorShape: Qt.PointingHandCursor
                onClicked: slRoot.iconClicked()
            }
        }

        Item {
            id: trackZone
            anchors.top: slIcon.bottom
            anchors.topMargin: 10
            anchors.bottom: labelCol.top
            anchors.bottomMargin: 10
            anchors.horizontalCenter: parent.horizontalCenter
            width: 36

            Repeater {
                model: 9
                delegate: Item {
                    required property int index
                    y: Math.round((index / 8.0) * (trackZone.height - 2))
                    width: trackZone.width
                    height: 2
                    Rectangle { x: 2; width: 4; height: 2; color: "#a87e52" }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 2; width: 4; height: 2; color: "#a87e52" }
                }
            }

            Rectangle {
                id: groove
                anchors.centerIn: parent
                width: 10
                height: parent.height
                radius: 3
                color: "#2b180c"
                border.width: 1
                border.color: "#805635"

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 2
                    height: Math.max(0, Math.round((parent.height - 4) * slRoot.displayValue))
                    opacity: (slRoot.iconType === "vol" && slRoot.muted) ? 0.35 : 1.0
                    radius: 1
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: rootScope.colBrassHi }
                        GradientStop { position: 1.0; color: rootScope.colBrassMid }
                    }
                    Behavior on height {
                        enabled: !slRoot.dragging
                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }
            }

            Rectangle {
                id: thumb
                width: 24
                height: 12
                radius: 2
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round((1.0 - slRoot.displayValue) * (trackZone.height - height))
                color: rootScope.colBrassMid
                border.width: 2
                border.color: "#3d220e"
                scale: slRoot.dragging ? 1.1 : 1.0

                Behavior on y {
                    enabled: !slRoot.dragging
                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 2
                    height: 2
                    color: rootScope.colBrassHi
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor

                function updateFromY(my: real): void {
                    const ratio = 1.0 - Math.max(0, Math.min(1, my / Math.max(1, height)));
                    slRoot.dragValue = ratio;
                    slRoot.userChanged(ratio);
                }

                onPressed: (mouse) => {
                    slRoot.dragging = true;
                    updateFromY(mouse.y);
                }
                onPositionChanged: (mouse) => { if (pressed) updateFromY(mouse.y); }
                onReleased: slRoot.dragging = false
                onCanceled: slRoot.dragging = false
                onWheel: (wheel) => {
                    const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                    slRoot.userChanged(Math.max(0, Math.min(1, slRoot.displayValue + step)));
                }
            }
        }

        ColumnLayout {
            id: labelCol
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 8
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 0

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: slRoot.label
                textFormat: Text.PlainText
                font.family: rootScope.fontMono
                font.pixelSize: 10
                font.bold: true
                color: "#f0dec0"
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: (slRoot.iconType === "vol" && slRoot.muted)
                      ? "MUTE"
                      : (Math.round(slRoot.displayValue * 100) + "%")
                textFormat: Text.PlainText
                font.family: rootScope.fontMono
                font.pixelSize: 10
                font.bold: true
                color: (slRoot.iconType === "vol" && slRoot.muted) ? "#e89282" : "#d9bd92"
                Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }
        }
    }

    // =========================================================================
    // КОМПОНЕНТ 3: КВАДРАТНЫЕ КНОПКИ DND И NIGHT С iOS-ПЕРЕХОДОМ И КРОССФЕЙДОМ
    // =========================================================================
    component SquareToggleBtn: Rectangle {
        id: sqRoot
        property string title: "NIGHT"
        property string subtitle: "OFF"
        property bool active: false
        property string iconKind: "moon" // "bell" | "moon"
        property bool animateChanges: true
        property bool ready: false
        signal clicked()

        radius: 4
        color: active ? rootScope.colNightActive : (sqMa.containsMouse ? "#f8eed9" : rootScope.colParchCard)
        border.width: 2
        border.color: active ? rootScope.colNightActiveBorder : rootScope.colBorderInk
        scale: sqMa.pressed ? 0.92 : 1.0

        Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on scale {
            NumberAnimation {
                duration: sqMa.pressed ? 90 : 240
                easing.type: sqMa.pressed ? Easing.OutQuad : Easing.OutBack
                easing.overshoot: sqMa.pressed ? 0 : 1.35
            }
        }

        Component.onCompleted: Qt.callLater(() => sqRoot.ready = true)
        onActiveChanged: {
            if (ready && animateChanges) iconPop.restart();
        }
        onIconKindChanged: {
            inactiveIcon.requestPaint();
            activeIcon.requestPaint();
        }

        function drawSqIcon(ctx: var, cw: real, ch: real, isActive: bool): void {
            ctx.imageSmoothingEnabled = false;
            ctx.clearRect(0, 0, cw, ch);
            const s = 2;
            function r(x, y, w, h, c) {
                ctx.fillStyle = c;
                ctx.fillRect(x * s, y * s, w * s, h * s);
            }

            if (sqRoot.iconKind === "bell") {
                const stroke = isActive ? "#fce6c0" : "#b5966e";
                r(6, 1, 2, 2, stroke);
                r(4, 3, 6, 2, stroke);
                r(3, 5, 8, 5, stroke);
                r(2, 10, 10, 2, stroke);
                r(5, 12, 4, 2, stroke);
                const fill = isActive ? rootScope.colNightActive : rootScope.colParchCard;
                r(5, 5, 4, 5, fill);
                if (isActive) {
                    for (let i = 0; i < 10; i++) r(2 + i, 2 + i, 2, 1, "#ffdf9e");
                }
            } else {
                const moonMain = isActive ? "#f7cb52" : "#bfa075";
                const moonHi   = isActive ? "#fff0a6" : "#d9be95";
                r(5, 2, 4, 1, moonMain);
                r(4, 3, 3, 2, moonMain);
                r(3, 5, 3, 4, moonMain);
                r(4, 9, 3, 2, moonMain);
                r(5, 11, 5, 1, moonMain);
                r(8, 10, 3, 1, moonMain);
                r(4, 5, 1, 3, moonHi);
                r(5, 3, 2, 1, moonHi);
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: 2
            color: "transparent"
            border.width: 1
            border.color: sqRoot.active ? Qt.rgba(1, 0.85, 0.65, 0.28) : Qt.rgba(1, 1, 1, 0.5)
            Behavior on border.color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 3

            // Двухслойная иконка для плавного кроссфейда и микро-отклика при тапе
            Item {
                id: iconStack
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                Layout.alignment: Qt.AlignHCenter

                SequentialAnimation {
                    id: iconPop
                    NumberAnimation { target: iconStack; property: "scale"; from: 1.0; to: 1.18; duration: 105; easing.type: Easing.OutQuad }
                    NumberAnimation { target: iconStack; property: "scale"; to: 1.0; duration: 190; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                }

                Canvas {
                    id: inactiveIcon
                    anchors.fill: parent
                    smooth: false
                    renderStrategy: Canvas.Cooperative
                    opacity: sqRoot.active ? 0.0 : 1.0
                    scale: sqRoot.active ? 0.85 : 1.0
                    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: sqRoot.drawSqIcon(getContext("2d"), width, height, false)
                }

                Canvas {
                    id: activeIcon
                    anchors.fill: parent
                    smooth: false
                    renderStrategy: Canvas.Cooperative
                    opacity: sqRoot.active ? 1.0 : 0.0
                    scale: sqRoot.active ? 1.0 : 0.85
                    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: sqRoot.drawSqIcon(getContext("2d"), width, height, true)
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: sqRoot.title
                textFormat: Text.PlainText
                font.family: rootScope.fontDisplay
                font.pixelSize: 12
                font.bold: true
                color: sqRoot.active ? "#fff4df" : rootScope.colInkDark
                Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: sqRoot.subtitle
                textFormat: Text.PlainText
                font.family: rootScope.fontMono
                font.pixelSize: 10
                font.bold: true
                color: sqRoot.active ? "#f2c6a6" : rootScope.colInkMuted
                Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
        }

        MouseArea {
            id: sqMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: sqRoot.clicked()
        }
    }
}