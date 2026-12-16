import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import ".."

RowLayout {
    required property var pomoRoot
    Layout.fillWidth: true
    spacing: 8

    // Орбитальный реактор с живыми песочными часами (44x44)
    Item {
        id: hgReactor
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44

        property real morphPulse: 1.0
        scale: (hgMouse.pressed ? 0.90 : (hgMouse.containsMouse ? 1.05 : 1.0)) * morphPulse
        Behavior on scale { NumberAnimation { duration: pomoRoot.animFast; easing.type: Easing.OutBack } }

        readonly property real arcRatio: pomoRoot.activeMode === "POMO"
                                       ? (1.0 - pomoRoot.timerProgress)
                                       : (pomoRoot.activeMode === "BREATH"
                                          ? pomoRoot.breathProgress
                                          : ((pomoRoot.swDeciseconds % 600) / 600.0))

        // Пульсирующий ореол активности
        Rectangle {
            anchors.centerIn: parent
            width: 44
            height: 44
            radius: 22
            color: Qt.alpha(pomoRoot.modeAccent, pomoRoot.isAnyRunning ? 0.14 : 0.04)
            border.width: 1
            border.color: pomoRoot.modeAccent
            opacity: pomoRoot.isAnyRunning ? 0.65 : 0.22
            scale: pomoRoot.isAnyRunning ? 1.04 : 0.94
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuad } }
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }

        // Внешняя орбита маркеров
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: (pomoRoot.isCurrentTab && pomoRoot.isAnyRunning) && Theme.uiAllowAnims
                from: 0; to: 360
                duration: pomoRoot.activeMode === "STOPWATCH" ? 2400 : 12000
                loops: Animation.Infinite
            }

            Repeater {
                model: 6
                delegate: Item {
                    anchors.fill: parent
                    rotation: index * 60
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 1.5
                        width: pomoRoot.isAnyRunning ? 3.2 : 2.0
                        height: 1.5
                        radius: 0.75
                        color: (hgMouse.containsMouse || pomoRoot.isAnyRunning) ? pomoRoot.modeAccent : Theme.uiMatrixOff
                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                    }
                }
            }
        }

        // Внутренняя встречная орбита
        Item {
            anchors.fill: parent
            anchors.margins: 4
            RotationAnimator on rotation {
                running: (pomoRoot.isCurrentTab && pomoRoot.isAnyRunning) && Theme.uiAllowAnims
                from: 360; to: 0
                duration: pomoRoot.activeMode === "STOPWATCH" ? 1800 : 8500
                loops: Animation.Infinite
            }

            Repeater {
                model: 4
                delegate: Item {
                    anchors.fill: parent
                    rotation: index * 90 + 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 1.5
                        height: 1.5
                        radius: 0.75
                        color: Theme.uiTextDim
                        opacity: 0.6
                    }
                }
            }
        }

        // Векторная дуга оставшегося времени
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                strokeWidth: 2.0
                strokeColor: Theme.uiMatrixOff
                fillColor: "transparent"
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
            }

            ShapePath {
                strokeWidth: 2.0
                strokeColor: pomoRoot.modeAccent
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                    startAngle: -90; sweepAngle: Math.max(6, parent.parent.arcRatio * 360)
                }
            }
        }

        // Центральная капсула с песочными часами (статичный Canvas + GPU-струйка)
        Rectangle {
            width: 28
            height: 28
            radius: 14
            anchors.centerIn: parent
            color: Theme.uiCard
            border.width: 1
            border.color: hgMouse.containsMouse ? pomoRoot.modeAccent : Theme.uiBorder
            Behavior on border.color { ColorAnimation { duration: pomoRoot.animSmooth } }

            Item {
                id: hourglassHolder
                anchors.centerIn: parent
                width: 20
                height: 22
                rotation: pomoRoot.hourglassFlipAngle

                readonly property real topFill: {
                    if (pomoRoot.activeMode === "POMO") return Math.max(0, Math.min(1, 1.0 - pomoRoot.timerProgress));
                    if (pomoRoot.activeMode === "BREATH") return Math.max(0, Math.min(1, pomoRoot.breathProgress));
                    return 1.0 - ((pomoRoot.swDeciseconds % 600) / 600.0);
                }
                readonly property real botFill: 1.0 - topFill
                readonly property bool flowing: pomoRoot.isAnyRunning && (pomoRoot.activeMode !== "POMO" || pomoRoot.timerLeft > 0)
                readonly property real streamEndY: Math.min(height - 3.0, (height - 2.5) - ((height * 0.5 - 2.5) * Math.pow(botFill, 0.68)) + 0.5)

                Canvas {
                    id: hourglassCanvas
                    anchors.fill: parent
                    antialiasing: true

                    readonly property real topFill: hourglassHolder.topFill
                    readonly property real botFill: hourglassHolder.botFill
                    readonly property bool flowing: hourglassHolder.flowing
                    readonly property color accentCol: pomoRoot.modeAccent

                    onTopFillChanged: if (pomoRoot.isCurrentTab) requestPaint()
                    onFlowingChanged: if (pomoRoot.isCurrentTab) requestPaint()
                    onAccentColChanged: if (pomoRoot.isCurrentTab) requestPaint()
                    onVisibleChanged: if (visible && pomoRoot.isCurrentTab) requestPaint()

                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        let cx = width / 2;
                        let cy = height / 2;
                        let topY = 2.5;
                        let botY = height - 2.5;
                        let halfW = 6.2;
                        let neckW = 1.1;
                        let bulbH = cy - topY;

                        // 1. Верхний песок
                        if (topFill > 0.01) {
                            ctx.save();
                            ctx.beginPath();
                            ctx.moveTo(cx - halfW, topY);
                            ctx.lineTo(cx + halfW, topY);
                            ctx.lineTo(cx + neckW, cy);
                            ctx.lineTo(cx - neckW, cy);
                            ctx.closePath();
                            ctx.clip();

                            let sandTopY = cy - bulbH * Math.pow(topFill, 0.62);
                            let dip = flowing ? 1.6 : 0.0;
                            ctx.fillStyle = accentCol;
                            ctx.beginPath();
                            ctx.moveTo(cx - halfW - 1, sandTopY);
                            ctx.quadraticCurveTo(cx, sandTopY + dip, cx + halfW + 1, sandTopY);
                            ctx.lineTo(cx + halfW + 1, cy + 1);
                            ctx.lineTo(cx - halfW - 1, cy + 1);
                            ctx.closePath();
                            ctx.fill();
                            ctx.restore();
                        }

                        // 2. Нижний песок — коническая горка
                        if (botFill > 0.01) {
                            ctx.save();
                            ctx.beginPath();
                            ctx.moveTo(cx - neckW, cy);
                            ctx.lineTo(cx + neckW, cy);
                            ctx.lineTo(cx + halfW, botY);
                            ctx.lineTo(cx - halfW, botY);
                            ctx.closePath();
                            ctx.clip();

                            let moundH = bulbH * Math.pow(botFill, 0.68);
                            let baseSandY = botY - moundH;
                            let peakY = Math.max(cy + 1.5, baseSandY - (flowing ? 2.0 : 0.8));

                            ctx.fillStyle = accentCol;
                            ctx.beginPath();
                            ctx.moveTo(cx - halfW - 1, botY + 1);
                            ctx.lineTo(cx - halfW - 1, baseSandY + 1.2);
                            ctx.quadraticCurveTo(cx, peakY, cx + halfW + 1, baseSandY + 1.2);
                            ctx.lineTo(cx + halfW + 1, botY + 1);
                            ctx.closePath();
                            ctx.fill();
                            ctx.restore();
                        }

                        // 3. Стеклянный контур колб
                        ctx.strokeStyle = Qt.alpha(Theme.uiText, 0.55);
                        ctx.lineWidth = 1.15;
                        ctx.lineJoin = "round";
                        ctx.beginPath();
                        ctx.moveTo(cx - halfW, topY);
                        ctx.lineTo(cx + halfW, topY);
                        ctx.lineTo(cx + neckW, cy);
                        ctx.lineTo(cx + halfW, botY);
                        ctx.lineTo(cx - halfW, botY);
                        ctx.lineTo(cx - neckW, cy);
                        ctx.closePath();
                        ctx.stroke();

                        // 4. Верхняя и нижняя крышки корпуса часов
                        ctx.strokeStyle = accentCol;
                        ctx.lineWidth = 1.8;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.moveTo(cx - halfW - 1.2, topY - 0.6);
                        ctx.lineTo(cx + halfW + 1.2, topY - 0.6);
                        ctx.moveTo(cx - halfW - 1.2, botY + 0.6);
                        ctx.lineTo(cx + halfW + 1.2, botY + 0.6);
                        ctx.stroke();
                    }
                }

                // Аппаратная GPU-струйка падающего песка и микро-песчинки
                Rectangle {
                    visible: hourglassHolder.flowing
                    x: hourglassHolder.width * 0.5 - 0.6
                    y: hourglassHolder.height * 0.5 - 0.5
                    width: 1.2
                    height: Math.max(1, hourglassHolder.streamEndY - y)
                    color: pomoRoot.modeAccent
                }

                Rectangle {
                    visible: hourglassHolder.flowing
                    x: hourglassHolder.width * 0.5 - 0.7
                    width: 1.4
                    height: 1.4
                    color: Theme.uiText
                    NumberAnimation on y {
                        running: pomoRoot.isCurrentTab && hourglassHolder.flowing
                        from: hourglassHolder.height * 0.5
                        to: Math.max(hourglassHolder.height * 0.5 + 1.5, hourglassHolder.streamEndY)
                        duration: 600
                        loops: Animation.Infinite
                    }
                }

                Rectangle {
                    visible: hourglassHolder.flowing
                    x: hourglassHolder.width * 0.5 - 0.7
                    width: 1.4
                    height: 1.4
                    color: Theme.uiText
                    SequentialAnimation on y {
                        running: pomoRoot.isCurrentTab && hourglassHolder.flowing
                        loops: Animation.Infinite
                        PauseAnimation { duration: 300 }
                        NumberAnimation {
                            from: hourglassHolder.height * 0.5
                            to: Math.max(hourglassHolder.height * 0.5 + 1.5, hourglassHolder.streamEndY)
                            duration: 600
                        }
                    }
                }
            }
        }

        WheelHandler {
            enabled: pomoRoot.activeMode === "POMO" && !pomoRoot.timerRunning
            onWheel: (event) => {
                let step = event.angleDelta.y > 0 ? 1 : -1;
                pomoRoot.setPomoPreset(Math.round(pomoRoot.timerTotal / 60) + step);
            }
        }

        MouseArea {
            id: hgMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) pomoRoot.resetPrimary();
                else pomoRoot.togglePrimaryRun();
            }
        }
    }

    // Дисплей времени + пресеты с упругой liquid-анимацией перехода между режимами
    ColumnLayout {
        id: timeMetaBox
        Layout.fillWidth: true
        spacing: 3

        property real liquidShiftX: 0
        property real liquidScaleX: 1.0
        property real liquidScaleY: 1.0
        property real liquidOpacity: 1.0

        opacity: liquidOpacity
        transform: [
            Translate { x: timeMetaBox.liquidShiftX },
            Scale {
                origin.x: timeMetaBox.width * 0.25
                origin.y: timeMetaBox.height * 0.5
                xScale: timeMetaBox.liquidScaleX
                yScale: timeMetaBox.liquidScaleY
            }
        ]

        ParallelAnimation {
            id: modeLiquidTransition
            NumberAnimation { target: timeMetaBox; property: "liquidShiftX"; from: 12; to: 0; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
            NumberAnimation { target: timeMetaBox; property: "liquidOpacity"; from: 0.15; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
            SequentialAnimation {
                ParallelAnimation {
                    NumberAnimation { target: timeMetaBox; property: "liquidScaleX"; from: 0.90; to: 1.05; duration: 150; easing.type: Easing.OutQuad }
                    NumberAnimation { target: timeMetaBox; property: "liquidScaleY"; from: 1.08; to: 0.96; duration: 150; easing.type: Easing.OutQuad }
                }
                ParallelAnimation {
                    NumberAnimation { target: timeMetaBox; property: "liquidScaleX"; to: 1.0; duration: 210; easing.type: Easing.OutBack }
                    NumberAnimation { target: timeMetaBox; property: "liquidScaleY"; to: 1.0; duration: 210; easing.type: Easing.OutBack }
                }
            }
            SequentialAnimation {
                NumberAnimation { target: hgReactor; property: "morphPulse"; to: 0.88; duration: 110; easing.type: Easing.OutQuad }
                NumberAnimation { target: hgReactor; property: "morphPulse"; to: 1.0; duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: timeReadout.implicitHeight

            Text {
                id: timeReadout
                text: pomoRoot.activeMode === "STOPWATCH"
                      ? pomoRoot.fmtStopwatch(pomoRoot.swDeciseconds)
                      : (pomoRoot.activeMode === "BREATH"
                         ? (pomoRoot.breathPhases[pomoRoot.breathPhaseIdx] + " • " + pomoRoot.breathSecLeft + "s")
                         : pomoRoot.fmtMMSS(pomoRoot.timerLeft))
                font.family: Theme.uiFontMono
                font.pixelSize: 20
                font.bold: true
                color: (pomoRoot.activeMode === "BREATH" && pomoRoot.breathRunning) ? pomoRoot.breathColor : Theme.uiText
                Behavior on color { ColorAnimation { duration: pomoRoot.animSmooth } }
            }

            WheelHandler {
                enabled: pomoRoot.activeMode === "POMO" && !pomoRoot.timerRunning
                onWheel: (event) => {
                    let step = event.angleDelta.y > 0 ? 1 : -1;
                    pomoRoot.setPomoPreset(Math.round(pomoRoot.timerTotal / 60) + step);
                }
            }
        }

        // Пресеты времени
        Row {
            visible: pomoRoot.activeMode === "POMO"
            spacing: 4
            Repeater {
                model: [25, 5, 15, 45]
                delegate: Rectangle {
                    width: 30; height: 15; radius: Theme.uiRad(4)
                    readonly property bool isActivePreset: pomoRoot.timerTotal === modelData * 60
                    color: isActivePreset ? Theme.uiAccent : (presetHover.hovered ? Qt.alpha(Theme.uiAccent, 0.14) : Theme.uiCard)
                    border.width: 1
                    border.color: (isActivePreset || presetHover.hovered) ? Theme.uiAccent : Theme.uiBorder
                    scale: presetMa.pressed ? 0.92 : 1.0

                    Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
                    Behavior on border.color { ColorAnimation { duration: pomoRoot.animFast } }
                    Behavior on scale { NumberAnimation { duration: pomoRoot.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData + "m"
                        font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                        color: parent.isActivePreset ? Theme.uiOnAccent : Theme.uiTextDim
                        Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
                    }

                    HoverHandler { id: presetHover }
                    MouseArea {
                        id: presetMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: pomoRoot.setPomoPreset(modelData)
                    }
                }
            }
        }

        // Индикатор фаз дыхания
        Row {
            visible: pomoRoot.activeMode === "BREATH"
            spacing: 4
            Repeater {
                model: ["IN", "HOLD", "OUT", "WAIT"]
                delegate: Rectangle {
                    width: 30; height: 15; radius: Theme.uiRad(4)
                    readonly property bool isPhaseNow: pomoRoot.breathPhaseIdx === index
                    color: isPhaseNow ? Theme.uiAccent : Theme.uiCard
                    border.width: 1
                    border.color: isPhaseNow ? Theme.uiAccent : Theme.uiBorder
                    Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
                    Behavior on border.color { ColorAnimation { duration: pomoRoot.animFast } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
                        color: parent.isPhaseNow ? Theme.uiOnAccent : Theme.uiTextDim
                    }
                }
            }
        }

        // Подпись для секундомера
        Text {
            visible: pomoRoot.activeMode === "STOPWATCH"
            text: pomoRoot.swRunning ? "RUNNING • 0.1s" : "CHRONOGRAPH • 0.1s"
            font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
            color: pomoRoot.swRunning ? Theme.uiAccent : Theme.uiTextDim
        }
    }

    // Кнопки START/PAUSE и RESET (исходные цвета и стиль)
    Rectangle {
        Layout.preferredWidth: 60
        Layout.preferredHeight: 38
        radius: Theme.uiRad(8)
        property bool runningNow: pomoRoot.activeMode === "POMO" ? pomoRoot.timerRunning : (pomoRoot.activeMode === "STOPWATCH" ? pomoRoot.swRunning : pomoRoot.breathRunning)
        color: runningNow ? "#F59E0B" : Theme.uiAccent
        border.width: 1
        border.color: startHover.hovered ? "#FFFFFF" : (runningNow ? "#FBBF24" : Theme.uiAccent)
        opacity: startHover.hovered ? 0.92 : 1.0
        scale: startMa.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: pomoRoot.animFast } }
        Behavior on opacity { NumberAnimation { duration: pomoRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: pomoRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            text: parent.runningNow ? "PAUSE" : "START"
            font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
            color: Theme.uiOnAccent
        }

        HoverHandler { id: startHover }
        MouseArea {
            id: startMa
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: pomoRoot.togglePrimaryRun()
        }
    }

    Rectangle {
        Layout.preferredWidth: 46
        Layout.preferredHeight: 38
        radius: Theme.uiRad(8)
        color: resetHover.hovered ? Qt.alpha(Theme.uiAccent, 0.12) : Theme.uiCard
        border.width: 1
        border.color: resetHover.hovered ? Theme.uiAccent : Theme.uiBorder
        scale: resetMa.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
        Behavior on border.color { ColorAnimation { duration: pomoRoot.animFast } }
        Behavior on scale { NumberAnimation { duration: pomoRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.centerIn: parent
            text: "RESET"
            font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
            color: resetHover.hovered ? Theme.uiAccent : Theme.uiText
            Behavior on color { ColorAnimation { duration: pomoRoot.animFast } }
        }

        HoverHandler { id: resetHover }
        MouseArea {
            id: resetMa
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: pomoRoot.resetPrimary()
        }
    }
}
