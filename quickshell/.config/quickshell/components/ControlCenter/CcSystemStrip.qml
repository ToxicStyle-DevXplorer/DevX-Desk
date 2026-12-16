import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    id: sysStrip
    required property var cc
    readonly property real t: cc.shardT(0.24)

    Layout.fillWidth: true
    Layout.preferredHeight: 56
    radius: cc.uiRadInner
    color: cc.uiCard
    border.width: 1
    border.color: (stripHover.hovered || fractureFlash > 0.1) ? cc.uiAccent : cc.uiBorderDefault
    clip: true
    antialiasing: true

    property real fractureFlash: 0.0

    opacity: t
    scale: (0.96 + 0.04 * t) * (stripMouse.pressed ? 0.97 : 1.0)
    transform: Translate { y: (1.0 - sysStrip.t) * 10 }
    Behavior on border.color { ColorAnimation { duration: cc.uiDur(140) } }

    Connections {
        target: cc
        function onClipboardResonance(sourceId) {
            if (sourceId === "strip" && cc.uiFxEnabled) fractureAnim.restart();
        }
    }

    SequentialAnimation {
        id: fractureAnim
        NumberAnimation { target: sysStrip; property: "fractureFlash"; to: 1.0; duration: 55; easing.type: Easing.OutQuad }
        NumberAnimation { target: sysStrip; property: "fractureFlash"; to: 0.0; duration: 170; easing.type: Easing.InQuad }
    }

    HoverHandler { id: stripHover }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, cc.uiRadInner - 1)
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, (cc.uiIsDark ? 0.06 : 0.25) + sysStrip.fractureFlash * 0.25)
        z: 1
    }
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.leftMargin: 10
        width: 96
        height: 1
        z: 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.35) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        anchors.fill: parent
        visible: !cc.perfMode
        z: 2
        readonly property real fOp: Math.min(1.0, (stripHover.hovered ? 0.85 : 0.26) + sysStrip.fractureFlash * 0.74)
        Rectangle { x: 3; y: 7; width: 10; height: 1; rotation: -45; color: cc.uiAccent; opacity: parent.fOp }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3; anchors.bottomMargin: 7; width: 10; height: 1; rotation: -45; color: cc.uiAccent; opacity: parent.fOp }
    }

    MouseArea {
        id: stripMouse
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        z: 3
        onClicked: (mouse) => {
            if (mouse.button === Qt.MiddleButton || (mouse.modifiers & Qt.ControlModifier)) {
                const stats = "CPU: " + SystemState.cpuUsage + "% (" + SystemState.cpuTemp + "°C) | " +
                              "RAM: " + SystemState.ramPercent + "% (" + SystemState.ramUsedGb + "G) | " +
                              "DISK: " + SystemState.diskPercent + "% | " +
                              "BAT: " + SystemState.batteryPercent + "% (" + SystemState.batteryStatus + ")";
                cc.copyText(stats, "STATS", "strip");
            } else {
                SystemState.openTaskManager();
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 8
        z: 4

        Repeater {
            model: ["CPU", "RAM", "DISK", "BAT"]

            delegate: Row {
                id: metricRow
                required property string modelData
                readonly property int pct: modelData === "CPU" ? SystemState.cpuUsage
                                         : (modelData === "RAM" ? SystemState.ramPercent
                                         : (modelData === "DISK" ? SystemState.diskPercent
                                         : SystemState.batteryPercent))
                readonly property string sub: modelData === "CPU" ? (SystemState.cpuTemp + "°C")
                                            : (modelData === "RAM" ? (SystemState.ramUsedGb + "G")
                                            : (modelData === "DISK" ? (SystemState.diskPercent + "%")
                                            : (SystemState.batteryStatus === "Charging" ? "CHG" : "DIS")))
                readonly property bool critical: modelData === "CPU" ? (SystemState.cpuUsage >= 80 || SystemState.cpuTemp >= 80)
                                               : (modelData === "RAM" ? (SystemState.ramPercent >= 85)
                                               : (modelData === "DISK" ? (SystemState.diskPercent >= 90)
                                               : (SystemState.batteryPercent <= 20 && SystemState.batteryStatus !== "Charging")))
                Layout.fillWidth: true
                spacing: 7

                Canvas {
                    id: ringCanvas
                    width: 46
                    height: 46
                    anchors.verticalCenter: parent.verticalCenter

                    readonly property int val: metricRow.pct
                    readonly property bool isCritical: metricRow.critical
                    readonly property color ringColor: isCritical ? "#ff3355" : cc.uiAccent
                    readonly property color trackColor: cc.uiElevated
                    property real pulsePhase: 0.0

                    // Пульсация раздробленных колец (только когда открыто и критично)
                    SequentialAnimation on pulsePhase {
                        running: ringCanvas.isCritical && SystemState.controlCenterOpen && cc.openProg > 0.90 && ringCanvas.visible && !cc.perfMode
                        loops: Animation.Infinite
                        NumberAnimation { to: 1.0; duration: 540; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.0; duration: 540; easing.type: Easing.InOutSine }
                    }

                    Connections {
                        target: SystemState
                        function onControlCenterOpenChanged() {
                            if (SystemState.controlCenterOpen) ringCanvas.requestPaint();
                        }
                    }

                    onValChanged: if (SystemState.controlCenterOpen && visible) requestPaint()
                    onIsCriticalChanged: if (SystemState.controlCenterOpen && visible) requestPaint()
                    onRingColorChanged: if (SystemState.controlCenterOpen && visible) requestPaint()
                    onTrackColorChanged: if (SystemState.controlCenterOpen && visible) requestPaint()
                    onPulsePhaseChanged: if (isCritical && SystemState.controlCenterOpen && visible) requestPaint()
                    onVisibleChanged: if (visible && SystemState.controlCenterOpen) requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const cx = width / 2;
                        const cy = height / 2;
                        const r = 13.5 + (isCritical ? pulsePhase * 1.0 : 0);
                        const clamped = Math.min(100, Math.max(0, val));
                        const startAngle = -Math.PI / 2;
                        const sweep = Math.PI * 2 * (clamped / 100.0);
                        const endAngle = startAngle + sweep;

                        // Фоновое кольцо
                        ctx.lineWidth = 3;
                        ctx.strokeStyle = trackColor;
                        ctx.beginPath();
                        ctx.arc(cx, cy, 13.5, 0, Math.PI * 2);
                        ctx.stroke();

                        if (clamped <= 0) return;

                        if (isCritical) {
                            const segCount = 7;
                            const gapRad = 0.16;
                            const segStep = (Math.PI * 2) / segCount;
                            const activeSegs = Math.max(1, Math.ceil((clamped / 100.0) * segCount));

                            // Мягкий внешний ореол без тяжёлого shadowBlur
                            ctx.strokeStyle = ringColor;
                            ctx.lineCap = "butt";
                            ctx.globalAlpha = 0.22 + pulsePhase * 0.14;
                            ctx.lineWidth = 6;
                            for (let s = 0; s < activeSegs; s++) {
                                const a0 = startAngle + s * segStep + gapRad * 0.5;
                                const a1 = startAngle + (s + 1) * segStep - gapRad * 0.5;
                                const segR = r + ((s % 2 === 0) ? 0.6 : -0.4);
                                ctx.beginPath();
                                ctx.arc(cx, cy, segR, a0, a1);
                                ctx.stroke();
                            }

                            // Чёткие кристаллические сегменты
                            ctx.globalAlpha = 0.78 + pulsePhase * 0.22;
                            ctx.lineWidth = 3.2;
                            for (let s = 0; s < activeSegs; s++) {
                                const a0 = startAngle + s * segStep + gapRad * 0.5;
                                const a1 = startAngle + (s + 1) * segStep - gapRad * 0.5;
                                const segR = r + ((s % 2 === 0) ? 0.6 : -0.4);
                                ctx.beginPath();
                                ctx.arc(cx, cy, segR, a0, a1);
                                ctx.stroke();
                            }
                            ctx.globalAlpha = 1.0;
                        } else {
                            // Хроматическое эхо-кольцо (TikTok Edit RGB aura)
                            ctx.globalAlpha = 0.26;
                            ctx.lineWidth = 7.5;
                            ctx.strokeStyle = ringColor;
                            ctx.lineCap = "round";
                            ctx.beginPath();
                            ctx.arc(cx, cy, 13.5, startAngle, endAngle);
                            ctx.stroke();

                            ctx.globalAlpha = 0.38;
                            ctx.lineWidth = 1.6;
                            ctx.strokeStyle = "#05d9e8";
                            ctx.beginPath();
                            ctx.arc(cx + 0.9, cy, 13.8, startAngle, endAngle);
                            ctx.stroke();

                            ctx.strokeStyle = "#ff2a6d";
                            ctx.beginPath();
                            ctx.arc(cx - 0.9, cy, 13.2, startAngle, endAngle);
                            ctx.stroke();

                            // Основная неоновая дуга
                            ctx.globalAlpha = 1.0;
                            ctx.lineWidth = 3.2;
                            ctx.strokeStyle = ringColor;
                            ctx.beginPath();
                            ctx.arc(cx, cy, 13.5, startAngle, endAngle);
                            ctx.stroke();

                            // Белая искра на острие дуги + ореол
                            const tipX = cx + Math.cos(endAngle) * 13.5;
                            const tipY = cy + Math.sin(endAngle) * 13.5;
                            ctx.globalAlpha = 0.45;
                            ctx.fillStyle = "#ffffff";
                            ctx.beginPath();
                            ctx.arc(tipX, tipY, 3.2, 0, Math.PI * 2);
                            ctx.fill();
                            ctx.globalAlpha = 1.0;
                            ctx.beginPath();
                            ctx.arc(tipX, tipY, 1.7, 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: metricRow.pct + "%"
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(8)
                        font.bold: true
                        color: metricRow.critical ? "#ff3355" : cc.uiText
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Text {
                        text: metricRow.modelData
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(9)
                        font.bold: true
                        color: metricRow.critical ? "#ff3355" : cc.uiText
                    }
                    Text {
                        text: metricRow.sub
                        font.family: cc.uiFontMono
                        font.pixelSize: cc.uiFs(8)
                        color: cc.uiTextDim
                    }
                }
            }
        }

        Text {
            text: "󰍉"
            font.family: cc.uiFontMono
            font.pixelSize: 13
            color: cc.uiAccent
        }
    }
}