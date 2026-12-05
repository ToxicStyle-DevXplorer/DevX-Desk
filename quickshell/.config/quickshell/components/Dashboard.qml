import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: dashWindow

    readonly property bool isOpen: SystemState.dashboardOpen

    visible: isOpen || dashCard.opacity > 0.01
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"

    // --- Анимационные и интерактивные состояния ---
    property real logoSpinAngle: 0
    property bool drawerOpen: false
    property int drawerTab: 0 // 0 = CORES, 1 = PROCS, 2 = POWER & SYS
    property real drawerHeight: drawerOpen ? 88 : 0

    Behavior on drawerHeight {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    // --- Расширенная телеметрия ---
    property var coreLoads: []
    property var _prevCoreTotals: []
    property var _prevCoreIdles: []
    property string cpuFreqGhz: "-- GHz"
    property string zramText: "0G"

    property string hostName: "arch"
    property string kernelShort: "linux"
    property string loadAvgText: "0.00 0.00 0.00"

    property string diskReadRate: "0.0M/s"
    property string diskWriteRate: "0.0M/s"
    property real _prevReadSectors: -1
    property real _prevWriteSectors: -1
    property double _lastIoSampleMs: 0
    property string homeFreeSpace: "--"

    property int igpuTemp: -1
    property int nvmeTemp: -1
    property int fanRpm: 0

    property string powerWattsText: "--"
    property string batTimeLeft: "--"
    property int batHealthPct: -1
    property int failedUnitsCount: 0
    property var topRamProcs: []

    readonly property int ramPercentSafe: SystemState.ramTotalGb > 0
                                          ? Math.min(100, Math.max(0, Math.round((SystemState.ramUsedGb / SystemState.ramTotalGb) * 100)))
                                          : 0
    readonly property real compositeLoad: Math.max(0.05, Math.min(1.0, (SystemState.cpuUsage * 0.6 + ramPercentSafe * 0.4) / 100.0))

    function thermalColor(val) {
        if (val >= 85) return "#F43F5E";
        if (val >= 60) return "#F59E0B";
        return Theme.accentPrimary;
    }

    function spinReactorLogo(deg) {
        let step = deg || 360;
        glyphSpinAnim.from = dashWindow.logoSpinAngle;
        glyphSpinAnim.to = dashWindow.logoSpinAngle + step;
        glyphSpinAnim.restart();
    }

    function refreshTelemetry() {
        spinReactorLogo(360);
        _prevReadSectors = -1;
        _prevWriteSectors = -1;
        if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
        cpuCanvas.requestPaint();
        ramCanvas.requestPaint();
        reactorCanvas.requestPaint();
    }

    NumberAnimation {
        id: glyphSpinAnim
        target: dashWindow
        property: "logoSpinAngle"
        duration: 440
        easing.type: Easing.OutBack
    }

    onIsOpenChanged: {
        if (isOpen) {
            _prevReadSectors = -1;
            _prevWriteSectors = -1;
            if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
            dashScope.forceActiveFocus();
            cpuCanvas.requestPaint();
            ramCanvas.requestPaint();
            reactorCanvas.requestPaint();
        } else {
            drawerOpen = false;
        }
    }

    Connections {
        target: SystemState
        function onCpuHistoryChanged() { if (dashWindow.visible) cpuCanvas.requestPaint(); }
        function onRamHistoryChanged() { if (dashWindow.visible) ramCanvas.requestPaint(); }
        function onCpuUsageChanged() { if (dashWindow.visible) reactorCanvas.requestPaint(); }
        function onRamUsedGbChanged() { if (dashWindow.visible) reactorCanvas.requestPaint(); }
    }

    // =========================================================================
    // ЖИВОЙ ОПРОС РАСШИРЕННОЙ ТЕЛЕМЕТРИИ (ТОЛЬКО КОГДА ДАШБОРД ОТКРЫТ)
    // =========================================================================
    Process {
        id: dashTelemetryProc
        command: ["sh", "-c",
            "awk '" +
            "  FILENAME==\"/proc/stat\" && $1 ~ /^cpu[0-9]+$/ { tot=0; for(i=2;i<=NF;i++) tot+=$i; cores=cores tot \":\" $5 \" \" } " +
            "  FILENAME==\"/proc/cpuinfo\" && /^cpu MHz/ { fsum+=$4; fn++ } " +
            "  FILENAME==\"/proc/meminfo\" && $1==\"SwapTotal:\" { st=$2 } " +
            "  FILENAME==\"/proc/meminfo\" && $1==\"SwapFree:\" { sf=$2 } " +
            "  FILENAME==\"/proc/diskstats\" && $3 ~ /^(nvme0n1|sda|vda)$/ { dr+=$6; dw+=$10 } " +
            "  END { " +
            "    printf \"%s\\n\", cores; " +
            "    if(fn>0) printf \"%.2f GHz\\n\", (fsum/fn)/1000; else print \"-- GHz\"; " +
            "    if(st>0) printf \"%.1fG\\n\", (st-sf)/1048576; else print \"0G\"; " +
            "    printf \"%s|%s\\n\", dr+0, dw+0; " +
            "  }' /proc/stat /proc/cpuinfo /proc/meminfo /proc/diskstats; " +
            "read -r L1 L2 L3 _ < /proc/loadavg; " +
            "read -r _ _ KVER _ < /proc/version; " +
            "HOST=$(uname -n 2>/dev/null || echo host); " +
            "DF_H=$(df -h /home 2>/dev/null | awk 'NR==2 {print $4}'); " +
            "IGPU=-1; NVME=-1; FAN=0; " +
            "for d in /sys/class/hwmon/hwmon*; do " +
            "  [ -r \"$d/name\" ] || continue; " +
            "  read -r HNAME < \"$d/name\"; " +
            "  [ \"$HNAME\" = 'amdgpu' ] && [ -r \"$d/temp1_input\" ] && read -r IGPU < \"$d/temp1_input\"; " +
            "  [ \"$HNAME\" = 'nvme' ] && [ -r \"$d/temp1_input\" ] && read -r NVME < \"$d/temp1_input\"; " +
            "  [ -r \"$d/fan1_input\" ] && read -r FAN < \"$d/fan1_input\"; " +
            "done; " +
            "BAT_DIR=$(echo /sys/class/power_supply/BAT* | awk '{print $1}'); " +
            "WATTS='--'; BTIME='--'; HEALTH=-1; " +
            "if [ -d \"$BAT_DIR\" ]; then " +
            "  read -r PW < \"$BAT_DIR/power_now\" 2>/dev/null || PW=0; " +
            "  if [ \"${PW:-0}\" -le 0 ] 2>/dev/null; then " +
            "    read -r CUR < \"$BAT_DIR/current_now\" 2>/dev/null || CUR=0; " +
            "    read -r VOL < \"$BAT_DIR/voltage_now\" 2>/dev/null || VOL=0; " +
            "    PW=$(( (CUR * VOL) / 1000000 )); " +
            "  fi; " +
            "  read -r EN < \"$BAT_DIR/energy_now\" 2>/dev/null || read -r EN < \"$BAT_DIR/charge_now\" 2>/dev/null || EN=0; " +
            "  read -r EF < \"$BAT_DIR/energy_full\" 2>/dev/null || read -r EF < \"$BAT_DIR/charge_full\" 2>/dev/null || EF=1; " +
            "  read -r ED < \"$BAT_DIR/energy_full_design\" 2>/dev/null || read -r ED < \"$BAT_DIR/charge_full_design\" 2>/dev/null || ED=0; " +
            "  read -r ST < \"$BAT_DIR/status\" 2>/dev/null || ST=''; " +
            "  [ \"${EF:-0}\" -gt 0 ] && [ \"${ED:-0}\" -gt 0 ] 2>/dev/null && HEALTH=$((EF * 100 / ED)); " +
            "  if [ \"${PW:-0}\" -gt 0 ] 2>/dev/null; then " +
            "    W_INT=$(( PW / 100000 )); " +
            "    W_VAL=\"$((W_INT / 10)).$((W_INT % 10))\"; " +
            "    if [ \"$ST\" = 'Charging' ]; then " +
            "      WATTS=\"+${W_VAL}W\"; " +
            "      DIFF=$(( EF > EN ? EF - EN : 0 )); " +
            "      MINS=$(( (DIFF * 60) / PW )); " +
            "    else " +
            "      WATTS=\"-${W_VAL}W\"; " +
            "      MINS=$(( (EN * 60) / PW )); " +
            "    fi; " +
            "    H=$((MINS/60)); M=$((MINS%60)); " +
            "    [ $H -gt 0 ] && BTIME=\"${H}h${M}m\" || BTIME=\"${M}m\"; " +
            "  fi; " +
            "fi; " +
            "TOP=$(ps -eo comm,%mem,rss --sort=-rss --no-headers | head -n 4 | awk '{printf \"%s:%s%%:%.0fM|\", $1, $2, $3/1024}'); " +
            "FAIL=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l); " +
            "printf \"%s|%s|%s %s %s\\n%s|%s|%s|%s\\n%s|%s|%s|%s\\n%s\\n\" \"$HOST\" \"$KVER\" \"$L1\" \"$L2\" \"$L3\" \"${DF_H:---}\" \"$IGPU\" \"$NVME\" \"$FAN\" \"$WATTS\" \"$BTIME\" \"$HEALTH\" \"$FAIL\" \"$TOP\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 7) return;

                let corePairs = lines[0].trim().split(" ").filter(s => s.indexOf(":") !== -1);
                let count = corePairs.length;
                let newLoads = new Array(count);
                let newTotals = new Array(count);
                let newIdles = new Array(count);

                for (let i = 0; i < count; i++) {
                    let sep = corePairs[i].indexOf(":");
                    let tot = Number(corePairs[i].slice(0, sep)) || 0;
                    let idl = Number(corePairs[i].slice(sep + 1)) || 0;
                    newTotals[i] = tot;
                    newIdles[i] = idl;
                    if (dashWindow._prevCoreTotals.length > i) {
                        let dTot = tot - dashWindow._prevCoreTotals[i];
                        let dIdl = idl - dashWindow._prevCoreIdles[i];
                        newLoads[i] = dTot > 0 ? Math.max(0.06, Math.min(1.0, (dTot - dIdl) / dTot)) : 0.06;
                    } else {
                        newLoads[i] = 0.1;
                    }
                }
                if (count > 0) {
                    dashWindow.coreLoads = newLoads;
                    dashWindow._prevCoreTotals = newTotals;
                    dashWindow._prevCoreIdles = newIdles;
                }

                dashWindow.cpuFreqGhz = lines[1].trim();
                dashWindow.zramText = lines[2].trim();

                let nowMs = Date.now();
                let dk = lines[3].split("|");
                if (dk.length >= 2) {
                    let rSec = Number(dk[0]) || 0;
                    let wSec = Number(dk[1]) || 0;
                    if (dashWindow._prevReadSectors >= 0 && dashWindow._lastIoSampleMs > 0) {
                        let dtSec = Math.max(0.5, (nowMs - dashWindow._lastIoSampleMs) / 1000.0);
                        let rMb = Math.max(0, ((rSec - dashWindow._prevReadSectors) * 512) / (dtSec * 1048576));
                        let wMb = Math.max(0, ((wSec - dashWindow._prevWriteSectors) * 512) / (dtSec * 1048576));
                        dashWindow.diskReadRate = rMb.toFixed(1) + "M/s";
                        dashWindow.diskWriteRate = wMb.toFixed(1) + "M/s";
                    }
                    dashWindow._prevReadSectors = rSec;
                    dashWindow._prevWriteSectors = wSec;
                    dashWindow._lastIoSampleMs = nowMs;
                }

                let sysInfo = lines[4].split("|");
                if (sysInfo.length >= 3) {
                    dashWindow.hostName = sysInfo[0].trim();
                    let fullK = sysInfo[1].trim();
                    dashWindow.kernelShort = fullK.indexOf("cachyos") !== -1 ? "cachyos" : (fullK.indexOf("zen") !== -1 ? "zen" : fullK.split("-")[0]);
                    dashWindow.loadAvgText = sysInfo[2].trim();
                }

                let hwInfo = lines[5].split("|");
                if (hwInfo.length >= 4) {
                    dashWindow.homeFreeSpace = hwInfo[0].trim();
                    let rawIgpu = parseInt(hwInfo[1], 10);
                    let rawNvme = parseInt(hwInfo[2], 10);
                    dashWindow.igpuTemp = rawIgpu > 0 ? Math.round(rawIgpu / 1000) : -1;
                    dashWindow.nvmeTemp = rawNvme > 0 ? Math.round(rawNvme / 1000) : -1;
                    dashWindow.fanRpm = parseInt(hwInfo[3], 10) || 0;
                }

                let pwrInfo = lines[6].split("|");
                if (pwrInfo.length >= 4) {
                    dashWindow.powerWattsText = pwrInfo[0].trim();
                    dashWindow.batTimeLeft = pwrInfo[1].trim();
                    let hVal = parseInt(pwrInfo[2], 10);
                    dashWindow.batHealthPct = !isNaN(hVal) ? hVal : -1;
                    dashWindow.failedUnitsCount = parseInt(pwrInfo[3], 10) || 0;
                }

                if (lines.length >= 8 && lines[7].trim().length > 0) {
                    let tList = [];
                    let tRaw = lines[7].trim().split("|").filter(s => s.length > 0);
                    for (let j = 0; j < tRaw.length; j++) {
                        let p = tRaw[j].split(":");
                        tList.push({ name: p[0], pct: p[1] || "", rss: p[2] || "" });
                    }
                    dashWindow.topRamProcs = tList;
                }
            }
        }
    }

    Timer {
        interval: 1500
        running: dashWindow.isOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!dashTelemetryProc.running) dashTelemetryProc.running = true;
        }
    }

    // =========================================================================
    // ФОНОВОЕ ЗАТЕМНЕНИЕ
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        color: "#99000000"
        opacity: dashCard.opacity

        MouseArea {
            anchors.fill: parent
            onClicked: SystemState.dashboardOpen = false
        }
    }

    FocusScope {
        id: dashScope
        anchors.fill: parent
        focus: dashWindow.isOpen

        Keys.onEscapePressed: {
            if (dashWindow.drawerOpen) dashWindow.drawerOpen = false;
            else SystemState.dashboardOpen = false;
        }
        Keys.onTabPressed: dashWindow.drawerOpen = !dashWindow.drawerOpen
        Keys.onDigit1Pressed: SystemState.runQuickAction("screenshot")
        Keys.onDigit2Pressed: SystemState.runQuickAction("record")
        Keys.onDigit3Pressed: SystemState.runQuickAction("wallpapers")
        Keys.onDigit4Pressed: SystemState.runQuickAction("colorpicker")
        Keys.onDigit5Pressed: SystemState.runQuickAction("clearclip")
        Keys.onDigit6Pressed: SystemState.runQuickAction("reload")
        Keys.onLeftPressed: if (dashWindow.drawerOpen) dashWindow.drawerTab = (dashWindow.drawerTab + 2) % 3
        Keys.onRightPressed: if (dashWindow.drawerOpen) dashWindow.drawerTab = (dashWindow.drawerTab + 1) % 3

        // Мягкое фоновое свечение под панелью
        Rectangle {
            anchors.centerIn: dashCard
            width: dashCard.width + 64
            height: dashCard.height + 64
            radius: Theme.radiusOuter + 24
            color: dashWindow.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
            opacity: dashCard.opacity * 0.09
            scale: dashCard.scale

            Behavior on color { ColorAnimation { duration: 300 } }
        }

        // =====================================================================
        // ГЛАВНАЯ КАРТОЧКА ДАШБОРДА
        // =====================================================================
        Rectangle {
            id: dashCard
            anchors.centerIn: parent
            width: Math.min(parent.width - 64, 716)
            height: dashCol.implicitHeight + 36
            radius: Theme.radiusOuter
            color: Theme.bgBase
            border.width: 1
            border.color: Theme.borderActive
            antialiasing: true

            opacity: dashWindow.isOpen ? 1.0 : 0.0
            scale: dashWindow.isOpen ? 1.0 : 0.93

            Behavior on opacity { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: dashCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 18
                spacing: 12

                // =============================================================
                // 1. ШАПКА С ИНТЕРАКТИВНЫМ ЛОГОТИПОМ-РЕАКТОРОМ (44x44)
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Интерактивный логотип-реактор (44x44)
                    Item {
                        id: reactorLogo
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        Layout.alignment: Qt.AlignVCenter

                        readonly property color ringColor: dashWindow.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))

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

                                // Трек-кольцо
                                ctx.beginPath();
                                ctx.arc(cx, cy, 19.5, 0, Math.PI * 2);
                                ctx.strokeStyle = "rgba(255, 255, 255, 0.08)";
                                ctx.lineWidth = 2;
                                ctx.stroke();

                                // Дуга совокупной нагрузки
                                var startAngle = -Math.PI * 0.5;
                                var endAngle = startAngle + (Math.PI * 2 * dashWindow.compositeLoad);
                                ctx.beginPath();
                                ctx.arc(cx, cy, 19.5, startAngle, endAngle);
                                ctx.strokeStyle = reactorLogo.ringColor;
                                ctx.lineWidth = 2.4;
                                ctx.lineCap = "round";
                                ctx.stroke();

                                // Внутренний контур ядра
                                ctx.beginPath();
                                ctx.arc(cx, cy, 13.5, 0, Math.PI * 2);
                                ctx.fillStyle = Qt.rgba(reactorLogo.ringColor.r, reactorLogo.ringColor.g, reactorLogo.ringColor.b, 0.10);
                                ctx.fill();
                                ctx.strokeStyle = Qt.rgba(reactorLogo.ringColor.r, reactorLogo.ringColor.g, reactorLogo.ringColor.b, 0.35);
                                ctx.lineWidth = 1;
                                ctx.stroke();
                            }
                        }

                        // Орбитальные маркеры
                        Item {
                            anchors.fill: parent

                            RotationAnimator on rotation {
                                from: 0
                                to: 360
                                duration: (dashTelemetryProc.running || SystemState.cpuUsage >= 75) ? 1800 : 7500
                                loops: Animation.Infinite
                                running: dashWindow.isOpen
                            }

                            Rectangle {
                                width: 3.5
                                height: 3.5
                                radius: 1.75
                                color: reactorLogo.ringColor
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top
                                anchors.topMargin: 1
                            }

                            Rectangle {
                                width: 2.5
                                height: 2.5
                                radius: 1.25
                                color: Qt.rgba(1, 1, 1, 0.4)
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 1
                            }
                        }

                        // Центральный глиф
                        Text {
                            anchors.centerIn: parent
                            text: "󰍛"
                            font.family: Theme.fontMono
                            font.pixelSize: 16
                            color: reactorHover.hovered ? Theme.textPrimary : reactorLogo.ringColor
                            rotation: dashWindow.logoSpinAngle
                            scale: reactorMouse.pressed ? 0.86 : (reactorHover.hovered ? 1.08 : 1.0)

                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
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
                                    dashWindow.refreshTelemetry();
                                } else if (mouse.button === Qt.RightButton) {
                                    dashWindow.drawerOpen = !dashWindow.drawerOpen;
                                    dashWindow.spinReactorLogo(180);
                                } else if (mouse.button === Qt.MiddleButton && typeof SystemState.openTaskManager === "function") {
                                    SystemState.dashboardOpen = false;
                                    SystemState.openTaskManager();
                                }
                            }
                        }
                    }

                    // Заголовок и строка окружения
                    Column {
                        Layout.fillWidth: true
                        spacing: 2

                        Row {
                            spacing: 8
                            Text {
                                text: "DEVX // TELEMETRY DASHBOARD"
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Rectangle {
                                visible: dashWindow.failedUnitsCount > 0
                                anchors.verticalCenter: parent.verticalCenter
                                radius: 4
                                width: warnTxt.implicitWidth + 10
                                height: 15
                                color: Qt.rgba(0.96, 0.25, 0.37, 0.18)
                                border.width: 1
                                border.color: "#F43F5E"

                                Text {
                                    id: warnTxt
                                    anchors.centerIn: parent
                                    text: dashWindow.failedUnitsCount + " FAILED UNIT"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: "#F43F5E"
                                }
                            }
                        }

                        Text {
                            text: dashWindow.hostName + " · " + dashWindow.kernelShort + " · LOAD " + dashWindow.loadAvgText
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            color: Theme.textSecondary
                        }
                    }

                    // Пилюля Uptime
                    Rectangle {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: upTxt.implicitWidth + 14
                        radius: 12
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        Text {
                            id: upTxt
                            anchors.centerIn: parent
                            text: "UP " + (SystemState.uptimeStr || "0m").toUpperCase()
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.textSecondary
                        }
                    }

                    // Кнопка выдвижного блока DETAILS
                    Rectangle {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: detTxt.implicitWidth + 14
                        radius: 12
                        color: dashWindow.drawerOpen ? Theme.accentPrimary : (detMouse.containsMouse ? Theme.bgElevated : Theme.bgCard)
                        border.width: 1
                        border.color: dashWindow.drawerOpen ? Theme.accentPrimary : (detMouse.containsMouse ? Theme.borderActive : Theme.borderDefault)

                        scale: detMouse.pressed ? 0.94 : 1.0
                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            id: detTxt
                            anchors.centerIn: parent
                            text: dashWindow.drawerOpen ? "DETAILS ▴" : "DETAILS ▾"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                            color: dashWindow.drawerOpen ? Theme.bgBase : Theme.textPrimary
                        }

                        MouseArea {
                            id: detMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dashWindow.drawerOpen = !dashWindow.drawerOpen
                        }
                    }

                    // Кнопка закрытия
                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 13
                        color: closeMouse.containsMouse ? Theme.bgElevated : Theme.bgCard
                        border.width: 1
                        border.color: closeMouse.containsMouse ? Theme.borderActive : Theme.borderDefault

                        scale: closeMouse.pressed ? 0.9 : 1.0
                        Behavior on scale { NumberAnimation { duration: 100 } }

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            rotation: closeMouse.containsMouse ? 90 : 0
                            color: closeMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                            Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.dashboardOpen = false
                        }
                    }
                }

                // =============================================================
                // 2. ЖИВЫЕ ОСЦИЛЛОГРАФЫ CPU И MEMORY
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Карточка CPU
                    Rectangle {
                        Layout.fillWidth: true
                        height: 142
                        radius: Theme.radiusInner
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "CPU LOAD"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                                Text {
                                    text: "· " + dashWindow.cpuFreqGhz
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.textSecondary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: SystemState.cpuUsage + "%"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: dashWindow.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))
                                }
                            }

                            Canvas {
                                id: cpuCanvas
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                antialiasing: true

                                readonly property color traceCol: dashWindow.thermalColor(Math.max(SystemState.cpuTemp, SystemState.cpuUsage))

                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()

                                onPaint: {
                                    let w = width;
                                    let h = height;
                                    if (w <= 4 || h <= 4) return;
                                    let ctx = getContext("2d");
                                    ctx.clearRect(0, 0, w, h);

                                    // Координатная сетка
                                    ctx.strokeStyle = "rgba(255, 255, 255, 0.05)";
                                    ctx.lineWidth = 1;
                                    for (let r = 1; r <= 3; r++) {
                                        let gy = Math.round((h / 4) * r) + 0.5;
                                        ctx.beginPath();
                                        ctx.moveTo(0, gy);
                                        ctx.lineTo(w, gy);
                                        ctx.stroke();
                                    }

                                    let data = SystemState.cpuHistory;
                                    if (!data || data.length < 2) return;
                                    let step = w / (data.length - 1);

                                    // Градиентная заливка под графиком
                                    let grad = ctx.createLinearGradient(0, 0, 0, h);
                                    grad.addColorStop(0, Qt.rgba(traceCol.r, traceCol.g, traceCol.b, 0.24));
                                    grad.addColorStop(1, Qt.rgba(traceCol.r, traceCol.g, traceCol.b, 0.01));

                                    ctx.beginPath();
                                    ctx.moveTo(0, h);
                                    for (let i = 0; i < data.length; i++) {
                                        let x = i * step;
                                        let y = h - (Math.min(100, Math.max(0, data[i])) / 100) * (h - 8) - 4;
                                        ctx.lineTo(x, y);
                                    }
                                    ctx.lineTo(w, h);
                                    ctx.closePath();
                                    ctx.fillStyle = grad;
                                    ctx.fill();

                                    // Линия осциллографа
                                    ctx.strokeStyle = traceCol;
                                    ctx.lineWidth = 2;
                                    ctx.lineJoin = "round";
                                    ctx.beginPath();
                                    let lastX = 0;
                                    let lastY = h;
                                    for (let j = 0; j < data.length; j++) {
                                        let x = j * step;
                                        let y = h - (Math.min(100, Math.max(0, data[j])) / 100) * (h - 8) - 4;
                                        if (j === 0) ctx.moveTo(x, y);
                                        else ctx.lineTo(x, y);
                                        lastX = x;
                                        lastY = y;
                                    }
                                    ctx.stroke();

                                    // Светящаяся точка луча на краю
                                    ctx.beginPath();
                                    ctx.arc(lastX - 2, lastY, 3, 0, Math.PI * 2);
                                    ctx.fillStyle = traceCol;
                                    ctx.fill();
                                }
                            }
                        }
                    }

                    // Карточка MEMORY
                    Rectangle {
                        Layout.fillWidth: true
                        height: 142
                        radius: Theme.radiusInner
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "MEMORY"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                                Text {
                                    text: "· ZRAM " + dashWindow.zramText
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.textSecondary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: SystemState.ramUsedGb.toFixed(1) + " / " + SystemState.ramTotalGb.toFixed(1) + " GB"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: "#38BDF8"
                                }
                            }

                            Canvas {
                                id: ramCanvas
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                antialiasing: true

                                readonly property color traceCol: "#38BDF8"

                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()

                                onPaint: {
                                    let w = width;
                                    let h = height;
                                    if (w <= 4 || h <= 4) return;
                                    let ctx = getContext("2d");
                                    ctx.clearRect(0, 0, w, h);

                                    ctx.strokeStyle = "rgba(255, 255, 255, 0.05)";
                                    ctx.lineWidth = 1;
                                    for (let r = 1; r <= 3; r++) {
                                        let gy = Math.round((h / 4) * r) + 0.5;
                                        ctx.beginPath();
                                        ctx.moveTo(0, gy);
                                        ctx.lineTo(w, gy);
                                        ctx.stroke();
                                    }

                                    let data = SystemState.ramHistory;
                                    if (!data || data.length < 2) return;
                                    let step = w / (data.length - 1);

                                    let grad = ctx.createLinearGradient(0, 0, 0, h);
                                    grad.addColorStop(0, Qt.rgba(traceCol.r, traceCol.g, traceCol.b, 0.22));
                                    grad.addColorStop(1, Qt.rgba(traceCol.r, traceCol.g, traceCol.b, 0.01));

                                    ctx.beginPath();
                                    ctx.moveTo(0, h);
                                    for (let i = 0; i < data.length; i++) {
                                        let x = i * step;
                                        let y = h - (Math.min(100, Math.max(0, data[i])) / 100) * (h - 8) - 4;
                                        ctx.lineTo(x, y);
                                    }
                                    ctx.lineTo(w, h);
                                    ctx.closePath();
                                    ctx.fillStyle = grad;
                                    ctx.fill();

                                    ctx.strokeStyle = traceCol;
                                    ctx.lineWidth = 2;
                                    ctx.lineJoin = "round";
                                    ctx.beginPath();
                                    let lastX = 0;
                                    let lastY = h;
                                    for (let j = 0; j < data.length; j++) {
                                        let x = j * step;
                                        let y = h - (Math.min(100, Math.max(0, data[j])) / 100) * (h - 8) - 4;
                                        if (j === 0) ctx.moveTo(x, y);
                                        else ctx.lineTo(x, y);
                                        lastX = x;
                                        lastY = y;
                                    }
                                    ctx.stroke();

                                    ctx.beginPath();
                                    ctx.arc(lastX - 2, lastY, 3, 0, Math.PI * 2);
                                    ctx.fillStyle = traceCol;
                                    ctx.fill();
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // 3. DOT-MATRIX ШКАЛЫ ТЕМПЕРАТУРЫ И ХРАНИЛИЩА
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Температура CPU / iGPU / NVMe
                    Rectangle {
                        Layout.fillWidth: true
                        height: 66
                        radius: Theme.radiusInner
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 7

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Text {
                                    text: "THERMAL"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                                Text {
                                    visible: dashWindow.igpuTemp >= 0 || dashWindow.nvmeTemp >= 0
                                    text: (dashWindow.igpuTemp >= 0 ? ("· GPU " + dashWindow.igpuTemp + "°") : "")
                                          + (dashWindow.nvmeTemp >= 0 ? (" · NVMe " + dashWindow.nvmeTemp + "°") : "")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    color: Theme.textSecondary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: SystemState.cpuTemp + "°C"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: dashWindow.thermalColor(SystemState.cpuTemp)
                                }
                            }

                            Row {
                                spacing: 4
                                Layout.alignment: Qt.AlignHCenter
                                Repeater {
                                    model: 24
                                    delegate: Rectangle {
                                        readonly property bool lit: ((index + 1) * (100 / 24)) <= SystemState.cpuTemp
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: lit ? dashWindow.thermalColor(SystemState.cpuTemp) : Theme.matrixOff
                                        Behavior on color { ColorAnimation { duration: 160 } }
                                    }
                                }
                            }
                        }
                    }

                    // Диск / и I/O
                    Rectangle {
                        Layout.fillWidth: true
                        height: 66
                        radius: Theme.radiusInner
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 7

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Text {
                                    text: "STORAGE"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textSecondary
                                }
                                Text {
                                    text: "· /home " + dashWindow.homeFreeSpace
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    color: Theme.textSecondary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: SystemState.diskLabel + " (" + SystemState.diskPercent + "%)"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: SystemState.diskPercent >= 90 ? "#F43F5E" : Theme.textPrimary
                                }
                            }

                            Row {
                                spacing: 4
                                Layout.alignment: Qt.AlignHCenter
                                Repeater {
                                    model: 24
                                    delegate: Rectangle {
                                        readonly property bool lit: ((index + 1) * (100 / 24)) <= SystemState.diskPercent
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: lit ? (SystemState.diskPercent >= 90 ? "#F43F5E" : Theme.accentPrimary) : Theme.matrixOff
                                        Behavior on color { ColorAnimation { duration: 160 } }
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // 4. ВЫДВИЖНАЯ ПАНЕЛЬ DETAILS (CORES / PROCS / POWER & SYS)
                // =============================================================
                Rectangle {
                    visible: dashWindow.drawerHeight > 1
                    Layout.fillWidth: true
                    Layout.preferredHeight: dashWindow.drawerHeight
                    radius: Theme.radiusInner
                    color: Theme.bgCard
                    border.width: 1
                    border.color: Theme.borderActive
                    clip: true

                    WheelHandler {
                        onWheel: (event) => {
                            let dir = event.angleDelta.y > 0 ? -1 : 1;
                            dashWindow.drawerTab = (dashWindow.drawerTab + dir + 3) % 3;
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        // Вкладки выдвижного блока
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: ["01·CORES", "02·PROCS", "03·POWER & I/O"]
                                delegate: Rectangle {
                                    radius: 5
                                    implicitWidth: tabLbl.implicitWidth + 12
                                    implicitHeight: 18
                                    color: dashWindow.drawerTab === index ? Theme.accentPrimary : Theme.bgElevated

                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        id: tabLbl
                                        anchors.centerIn: parent
                                        text: modelData
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: dashWindow.drawerTab === index ? Theme.bgBase : Theme.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: dashWindow.drawerTab = index
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: "R:" + dashWindow.diskReadRate + " · W:" + dashWindow.diskWriteRate
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                color: Theme.textSecondary
                            }
                        }

                        // Контент вкладок
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            // Вкладка 0: Поядерная матрица CPU
                            RowLayout {
                                anchors.fill: parent
                                visible: dashWindow.drawerTab === 0
                                spacing: 4

                                Repeater {
                                    model: dashWindow.coreLoads
                                    delegate: Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 3
                                            color: Theme.bgElevated
                                        }

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            radius: 3
                                            height: Math.max(4, Math.round(parent.height * Math.max(0.08, Math.min(1.0, modelData))))
                                            color: modelData >= 0.85 ? "#F43F5E" : (modelData >= 0.6 ? "#F59E0B" : Theme.accentPrimary)
                                            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                        }
                                    }
                                }
                            }

                            // Вкладка 1: Топ-4 процесса по RAM
                            RowLayout {
                                anchors.fill: parent
                                visible: dashWindow.drawerTab === 1
                                spacing: 8

                                Repeater {
                                    model: dashWindow.topRamProcs
                                    delegate: Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 6
                                        color: Theme.bgElevated

                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - 10
                                            spacing: 2

                                            Text {
                                                text: modelData.name
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                font.bold: index === 0
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                                width: parent.width
                                                horizontalAlignment: Text.AlignHCenter
                                            }

                                            Text {
                                                text: modelData.rss + " (" + modelData.pct + ")"
                                                font.family: Theme.fontMono
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: index === 0 ? "#38BDF8" : Theme.accentPrimary
                                                width: parent.width
                                                horizontalAlignment: Text.AlignHCenter
                                            }
                                        }
                                    }
                                }
                            }

                            // Вкладка 2: Питание, кулер и статус systemd
                            RowLayout {
                                anchors.fill: parent
                                visible: dashWindow.drawerTab === 2
                                spacing: 12

                                Text {
                                    text: "DRAW: " + dashWindow.powerWattsText
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: "#38BDF8"
                                }

                                Text {
                                    text: "· ETA: " + dashWindow.batTimeLeft
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.textPrimary
                                }

                                Text {
                                    visible: dashWindow.batHealthPct >= 0
                                    text: "· HEALTH: " + dashWindow.batHealthPct + "%"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: dashWindow.batHealthPct >= 80 ? "#22C55E" : "#F59E0B"
                                }

                                Text {
                                    text: "· FAN: " + (dashWindow.fanRpm > 0 ? (dashWindow.fanRpm + " RPM") : "AUTO")
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    color: Theme.textSecondary
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: dashWindow.failedUnitsCount > 0
                                          ? ("SYSTEMD: " + dashWindow.failedUnitsCount + " FAILED")
                                          : "SYSTEMD: OK"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: dashWindow.failedUnitsCount > 0 ? "#F43F5E" : "#22C55E"
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // 5. 6 ТАКТИЛЬНЫХ БЫСТРЫХ ДЕЙСТВИЙ (КЛАВИШИ 1–6)
                // =============================================================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [
                            { "id": "screenshot",  "key": "1", "icon": "󰄀", "label": "SHOT" },
                            { "id": "record",      "key": "2", "icon": "󰑋", "label": SystemState.isRecording ? "STOP REC" : "REC" },
                            { "id": "wallpapers",  "key": "3", "icon": "󰸉", "label": "WALLS" },
                            { "id": "colorpicker", "key": "4", "icon": "󰈊", "label": "PICKER" },
                            { "id": "clearclip",   "key": "5", "icon": "󰃢", "label": "WIPE CLIP" },
                            { "id": "reload",      "key": "6", "icon": "󰑓", "label": "RELOAD" }
                        ]

                        delegate: Rectangle {
                            readonly property bool isRecActive: modelData.id === "record" && SystemState.isRecording
                            Layout.fillWidth: true
                            height: 48
                            radius: Theme.radiusInner
                            color: isRecActive ? "#F43F5E" : (actionMouse.containsMouse ? Theme.bgElevated : Theme.bgCard)
                            border.width: 1
                            border.color: isRecActive ? "#F43F5E" : (actionMouse.containsMouse ? Theme.accentPrimary : Theme.borderDefault)

                            scale: actionMouse.pressed ? 0.93 : (actionMouse.containsMouse ? 1.02 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Behavior on border.color { ColorAnimation { duration: 140 } }

                            // Индекс горячей клавиши в углу плитки
                            Text {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 5
                                text: modelData.key
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                color: isRecActive ? Theme.bgBase : Theme.textSecondary
                                opacity: 0.7
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 3

                                Row {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 4

                                    Rectangle {
                                        visible: isRecActive
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 5
                                        height: 5
                                        radius: 2.5
                                        color: Theme.bgBase

                                        SequentialAnimation on opacity {
                                            running: isRecActive && dashWindow.isOpen
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 0.25; duration: 400 }
                                            NumberAnimation { to: 1.0; duration: 400 }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon
                                        font.family: Theme.fontMono
                                        font.pixelSize: 15
                                        color: isRecActive ? Theme.bgBase : Theme.accentPrimary
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.label
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: isRecActive ? Theme.bgBase : Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: actionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemState.runQuickAction(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}