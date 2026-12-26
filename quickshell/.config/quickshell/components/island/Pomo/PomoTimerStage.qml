pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../../../theme"

RowLayout {
    id: stageRow
    required property var pomoRoot
    readonly property var sty: pomoRoot.sty
    Layout.fillWidth: true
    spacing: 8

    readonly property var pomoPresets: [25, 5, 15, 45]
    readonly property var breathShortLabels: ["IN", "HOLD", "OUT", "WAIT"]

    // Орбитальный реактор с живыми песочными часами (44x44)
    Item {
        id: hgReactor
        Layout.preferredWidth: 44
        Layout.preferredHeight: 44

        property real morphPulse: 1.0
        scale: (hgMouse.pressed ? 0.90 : (hgHover.hovered ? 1.05 : 1.0)) * morphPulse
        Behavior on scale { enabled: stageRow.sty.allowAnims; NumberAnimation { duration: stageRow.pomoRoot.animFast; easing.type: Easing.OutBack } }

        readonly property real arcRatio: stageRow.pomoRoot.activeMode === "POMO"
                                       ? (1.0 - stageRow.pomoRoot.timerProgress)
                                       : (stageRow.pomoRoot.activeMode === "BREATH"
                                          ? stageRow.pomoRoot.breathProgress
                                          : ((stageRow.pomoRoot.swDeciseconds % 600) / 600.0))

        // Пульсирующий ореол активности
        Rectangle {
            anchors.centerIn: parent
            width: 44
            height: 44
            radius: 22
            color: Qt.alpha(stageRow.pomoRoot.modeAccent, stageRow.pomoRoot.isAnyRunning ? 0.14 : 0.04)
            border.width: 1
            border.color: stageRow.pomoRoot.modeAccent
            opacity: stageRow.pomoRoot.isAnyRunning ? 0.65 : 0.22
            scale: stageRow.pomoRoot.isAnyRunning ? 1.04 : 0.94
            Behavior on scale { enabled: stageRow.sty.allowAnims; NumberAnimation { duration: 240; easing.type: Easing.OutQuad } }
            Behavior on opacity { enabled: stageRow.sty.allowAnims; NumberAnimation { duration: 200 } }
        }

        // Внешняя орбита маркеров
        Item {
            anchors.fill: parent
            RotationAnimator on rotation {
                running: stageRow.pomoRoot.isCurrentTab && stageRow.pomoRoot.isAnyRunning && stageRow.sty.allowAnims
                from: 0; to: 360
                duration: stageRow.pomoRoot.activeMode === "STOPWATCH" ? 2400 : 12000
                loops: Animation.Infinite
            }

            Repeater {
                model: 6
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 60
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 1.5
                        width: 2.6
                        height: 1.5
                        radius: 0.75
                        scale: stageRow.pomoRoot.isAnyRunning ? 1.2 : 0.8
                        color: (hgHover.hovered || stageRow.pomoRoot.isAnyRunning) ? stageRow.pomoRoot.modeAccent : stageRow.sty.matrixOff
                        Behavior on scale { enabled: stageRow.sty.allowAnims; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                    }
                }
            }
        }

        // Внутренняя встречная орбита
        Item {
            anchors.fill: parent
            anchors.margins: 4
            RotationAnimator on rotation {
                running: stageRow.pomoRoot.isCurrentTab && stageRow.pomoRoot.isAnyRunning && stageRow.sty.allowAnims
                from: 360; to: 0
                duration: stageRow.pomoRoot.activeMode === "STOPWATCH" ? 1800 : 8500
                loops: Animation.Infinite
            }

            Repeater {
                model: 4
                delegate: Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 90 + 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        width: 1.5
                        height: 1.5
                        radius: 0.75
                        color: stageRow.sty.textDim
                        opacity: 0.6
                    }
                }
            }
        }

        // Векторная дуга оставшегося времени (явный id hgReactor.arcRatio)
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                strokeWidth: 2.0
                strokeColor: stageRow.sty.matrixOff
                fillColor: "transparent"
                PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
            }

            ShapePath {
                strokeWidth: 2.0
                strokeColor: stageRow.pomoRoot.modeAccent
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                    startAngle: -90; sweepAngle: Math.max(6, (Number(hgReactor.arcRatio) || 0) * 360)
                }
            }
        }

        // Центральная капсула с песочными часами (Canvas.Cooperative + GPU-струйка)
        Rectangle {
            width: 28
            height: 28
            radius: 14
            anchors.centerIn: parent
            color: stageRow.sty.card
            border.width: 1
            border.color: hgHover.hovered ? stageRow.pomoRoot.modeAccent : stageRow.sty.border
            Behavior on border.color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animSmooth } }

            Item {
                id: hourglassHolder
                anchors.centerIn: parent
                width: 20
                height: 22
                rotation: stageRow.pomoRoot.hourglassFlipAngle

                readonly property real topFill: {
                    if (stageRow.pomoRoot.activeMode === "POMO") return Math.max(0, Math.min(1, 1.0 - stageRow.pomoRoot.timerProgress));
                    if (stageRow.pomoRoot.activeMode === "BREATH") return Math.max(0, Math.min(1, stageRow.pomoRoot.breathProgress));
                    return 1.0 - ((stageRow.pomoRoot.swDeciseconds % 600) / 600.0);
                }
                readonly property real botFill: 1.0 - topFill
                readonly property bool flowing: stageRow.pomoRoot.isAnyRunning && (stageRow.pomoRoot.activeMode !== "POMO" || stageRow.pomoRoot.timerLeft > 0)
                readonly property real streamEndY: Math.min(height - 3.0, (height - 2.5) - ((height * 0.5 - 2.5) * Math.pow(botFill, 0.68)) + 0.5)

                Canvas {
                    id: hourglassCanvas
                    anchors.fill: parent
                    antialiasing: true
                    renderStrategy: Canvas.Cooperative

                    readonly property real topFill: hourglassHolder.topFill
                    readonly property real botFill: hourglassHolder.botFill
                    readonly property bool flowing: hourglassHolder.flowing
                    readonly property color accentCol: stageRow.pomoRoot.modeAccent

                    onTopFillChanged: if (stageRow.pomoRoot.isCurrentTab && visible) requestPaint()
                    onFlowingChanged: if (stageRow.pomoRoot.isCurrentTab && visible) requestPaint()
                    onAccentColChanged: if (stageRow.pomoRoot.isCurrentTab && visible) requestPaint()
                    onVisibleChanged: if (visible && stageRow.pomoRoot.isCurrentTab) requestPaint()

                    onPaint: {
                        if (!visible || width <= 0 || height <= 0) return;
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        let cx = width / 2;
                        let cy = height / 2;
                        let topY = 2.5;
                        let botY = height - 2.5;
                        let halfW = 6.2;
                        let neckW = 1.1;
                        let bulbH = cy - topY;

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

                        ctx.strokeStyle = Qt.alpha(stageRow.sty.text, 0.55);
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

                // Аппаратная GPU-струйка падающего песка и микро-песчинки (GPU Translate)
                Rectangle {
                    visible: hourglassHolder.flowing
                    x: hourglassHolder.width * 0.5 - 0.6
                    y: hourglassHolder.height * 0.5 - 0.5
                    width: 1.2
                    height: Math.max(1, hourglassHolder.streamEndY - y)
                    color: stageRow.pomoRoot.modeAccent
                }

                Rectangle {
                    visible: hourglassHolder.flowing && stageRow.sty.allowAnims
                    x: hourglassHolder.width * 0.5 - 0.7
                    y: 0
                    width: 1.4
                    height: 1.4
                    color: stageRow.sty.text
                    transform: Translate {
                        id: grain1Tr
                        y: hourglassHolder.height * 0.5
                        NumberAnimation on y {
                            running: stageRow.pomoRoot.isCurrentTab && hourglassHolder.flowing && stageRow.sty.allowAnims
                            from: hourglassHolder.height * 0.5
                            to: Math.max(hourglassHolder.height * 0.5 + 1.5, hourglassHolder.streamEndY)
                            duration: 600
                            loops: Animation.Infinite
                        }
                    }
                }

                Rectangle {
                    visible: hourglassHolder.flowing && stageRow.sty.allowAnims
                    x: hourglassHolder.width * 0.5 - 0.7
                    y: 0
                    width: 1.4
                    height: 1.4
                    color: stageRow.sty.text
                    transform: Translate {
                        id: grain2Tr
                        y: hourglassHolder.height * 0.5
                        SequentialAnimation on y {
                            running: stageRow.pomoRoot.isCurrentTab && hourglassHolder.flowing && stageRow.sty.allowAnims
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
        }

        HoverHandler { id: hgHover; enabled: stageRow.pomoRoot.isCurrentTab }
        WheelHandler {
            enabled: stageRow.pomoRoot.isCurrentTab && stageRow.pomoRoot.activeMode === "POMO" && !stageRow.pomoRoot.timerRunning
            onWheel: (event) => {
                let step = event.angleDelta.y > 0 ? 1 : -1;
                stageRow.pomoRoot.setPomoPreset(Math.round(stageRow.pomoRoot.timerTotal / 60) + step);
            }
        }
        MouseArea {
            id: hgMouse
            anchors.fill: parent
            hoverEnabled: false
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) stageRow.pomoRoot.resetPrimary();
                else stageRow.pomoRoot.togglePrimaryRun();
            }
        }
    }

    // Дисплей времени + пресеты с упругой liquid-анимацией перехода (в области видимости stageRow)
    Item {
        id: timeMetaBox
        Layout.fillWidth: true
        Layout.preferredHeight: timeMetaCol.implicitHeight

        property real liquidShiftX: 0
        property real liquidScaleX: 1.0
        property real liquidScaleY: 1.0
        property real liquidOpacity: 1.0

        Connections {
            target: stageRow.pomoRoot
            function onActiveModeChanged(): void {
                if (stageRow.sty.allowAnims) {
                    modeLiquidTransition.restart();
                } else {
                    timeMetaBox.liquidShiftX = 0;
                    timeMetaBox.liquidScaleX = 1.0;
                    timeMetaBox.liquidScaleY = 1.0;
                    timeMetaBox.liquidOpacity = 1.0;
                    hgReactor.morphPulse = 1.0;
                }
            }
        }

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

        ColumnLayout {
            id: timeMetaCol
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 3
            opacity: timeMetaBox.liquidOpacity
            transform: [
                Translate { x: timeMetaBox.liquidShiftX },
                Scale {
                    origin.x: timeMetaCol.width * 0.25
                    origin.y: timeMetaCol.height * 0.5
                    xScale: timeMetaBox.liquidScaleX
                    yScale: timeMetaBox.liquidScaleY
                }
            ]

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: timeReadout.implicitHeight

                Text {
                    id: timeReadout
                    text: stageRow.pomoRoot.activeMode === "STOPWATCH"
                          ? stageRow.pomoRoot.fmtStopwatch(stageRow.pomoRoot.swDeciseconds)
                          : (stageRow.pomoRoot.activeMode === "BREATH"
                             ? (stageRow.pomoRoot.breathPhases[stageRow.pomoRoot.breathPhaseIdx] + " • " + stageRow.pomoRoot.breathSecLeft + "s")
                             : stageRow.pomoRoot.fmtMMSS(stageRow.pomoRoot.timerLeft))
                    textFormat: Text.PlainText
                    font.family: stageRow.sty.fontMono
                    font.pixelSize: 20
                    font.bold: true
                    font.features: ({ "tnum": 1 })
                    color: (stageRow.pomoRoot.activeMode === "BREATH" && stageRow.pomoRoot.breathRunning) ? stageRow.pomoRoot.breathColor : stageRow.sty.text
                    Behavior on color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animSmooth } }
                }

                WheelHandler {
                    enabled: stageRow.pomoRoot.isCurrentTab && stageRow.pomoRoot.activeMode === "POMO" && !stageRow.pomoRoot.timerRunning
                    onWheel: (event) => {
                        let step = event.angleDelta.y > 0 ? 1 : -1;
                        stageRow.pomoRoot.setPomoPreset(Math.round(stageRow.pomoRoot.timerTotal / 60) + step);
                    }
                }
            }

            // Пресеты времени (статичная модель)
            Row {
                visible: stageRow.pomoRoot.activeMode === "POMO"
                spacing: 4
                Repeater {
                    model: stageRow.pomoPresets
                    delegate: Rectangle {
                        id: presetChip
                        required property int modelData
                        width: 30; height: 15; radius: stageRow.sty.rad(4)
                        readonly property bool isActivePreset: stageRow.pomoRoot.timerTotal === modelData * 60
                        color: isActivePreset ? stageRow.sty.accent : (presetHover.hovered ? Qt.alpha(stageRow.sty.accent, 0.14) : stageRow.sty.card)
                        border.width: 1
                        border.color: (isActivePreset || presetHover.hovered) ? stageRow.sty.accent : stageRow.sty.border
                        scale: presetMa.pressed ? 0.92 : 1.0

                        Behavior on color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animFast } }
                        Behavior on border.color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animFast } }
                        Behavior on scale { enabled: stageRow.sty.allowAnims; NumberAnimation { duration: stageRow.pomoRoot.animFast; easing.type: Easing.OutQuint } }

                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: presetChip.modelData + "m"
                            textFormat: Text.PlainText
                            font.family: stageRow.sty.fontMono; font.pixelSize: 7; font.bold: true
                            color: presetChip.isActivePreset ? stageRow.sty.onAccent : stageRow.sty.textDim
                            Behavior on color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animFast } }
                        }

                        HoverHandler { id: presetHover; enabled: stageRow.pomoRoot.isCurrentTab && stageRow.pomoRoot.activeMode === "POMO" }
                        MouseArea {
                            id: presetMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: stageRow.pomoRoot.setPomoPreset(presetChip.modelData)
                        }
                    }
                }
            }

            // Индикатор фаз дыхания (статичная модель)
            Row {
                visible: stageRow.pomoRoot.activeMode === "BREATH"
                spacing: 4
                Repeater {
                    model: stageRow.breathShortLabels
                    delegate: Rectangle {
                        id: brChip
                        required property string modelData
                        required property int index
                        width: 30; height: 15; radius: stageRow.sty.rad(4)
                        readonly property bool isPhaseNow: stageRow.pomoRoot.breathPhaseIdx === index
                        color: isPhaseNow ? stageRow.sty.accent : stageRow.sty.card
                        border.width: 1
                        border.color: isPhaseNow ? stageRow.sty.accent : stageRow.sty.border
                        Behavior on color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animFast } }
                        Behavior on border.color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animFast } }

                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: brChip.modelData
                            textFormat: Text.PlainText
                            font.family: stageRow.sty.fontMono; font.pixelSize: 7; font.bold: true
                            color: brChip.isPhaseNow ? stageRow.sty.onAccent : stageRow.sty.textDim
                        }
                    }
                }
            }

            // Подпись для секундомера
            Text {
                visible: stageRow.pomoRoot.activeMode === "STOPWATCH"
                text: stageRow.pomoRoot.swRunning ? "RUNNING • 0.1s" : "CHRONOGRAPH • 0.1s"
                textFormat: Text.PlainText
                font.family: stageRow.sty.fontMono; font.pixelSize: 7; font.bold: true
                color: stageRow.pomoRoot.swRunning ? stageRow.sty.accent : stageRow.sty.textDim
            }
        }
    }

    // Кнопки START/PAUSE и RESET
    Rectangle {
        id: startBtn
        Layout.preferredWidth: 60
        Layout.preferredHeight: 38
        radius: stageRow.sty.rad(8)
        readonly property bool runningNow: stageRow.pomoRoot.isAnyRunning
        color: runningNow ? stageRow.sty.warningSolid : stageRow.sty.accent
        border.width: 1
        border.color: startHover.hovered ? "#FFFFFF" : (runningNow ? stageRow.sty.warningSolid : stageRow.sty.accent)
        opacity: startHover.hovered ? 0.92 : 1.0
        scale: startMa.pressed ? 0.93 : 1.0

        Behavior on color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animFast } }
        Behavior on border.color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animFast } }
        Behavior on opacity { enabled: stageRow.sty.allowAnims; NumberAnimation { duration: stageRow.pomoRoot.animFast } }
        Behavior on scale { enabled: stageRow.sty.allowAnims; NumberAnimation { duration: stageRow.pomoRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: startBtn.runningNow ? "PAUSE" : "START"
            textFormat: Text.PlainText
            font.family: stageRow.sty.fontMono; font.pixelSize: 9; font.bold: true
            color: stageRow.sty.onAccent
        }

        HoverHandler { id: startHover; enabled: stageRow.pomoRoot.isCurrentTab }
        MouseArea {
            id: startMa
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            onClicked: stageRow.pomoRoot.togglePrimaryRun()
        }
    }

    Rectangle {
        Layout.preferredWidth: 46
        Layout.preferredHeight: 38
        radius: stageRow.sty.rad(8)
        color: resetHover.hovered ? Qt.alpha(stageRow.sty.accent, 0.12) : stageRow.sty.card
        border.width: 1
        border.color: resetHover.hovered ? stageRow.sty.accent : stageRow.sty.border
        scale: resetMa.pressed ? 0.93 : 1.0

        Behavior on color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animFast } }
        Behavior on border.color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animFast } }
        Behavior on scale { enabled: stageRow.sty.allowAnims; NumberAnimation { duration: stageRow.pomoRoot.animFast; easing.type: Easing.OutQuint } }

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "RESET"
            textFormat: Text.PlainText
            font.family: stageRow.sty.fontMono; font.pixelSize: 8; font.bold: true
            color: resetHover.hovered ? stageRow.sty.accent : stageRow.sty.text
            Behavior on color { enabled: stageRow.sty.allowAnims; ColorAnimation { duration: stageRow.pomoRoot.animFast } }
        }

        HoverHandler { id: resetHover; enabled: stageRow.pomoRoot.isCurrentTab }
        MouseArea {
            id: resetMa
            anchors.fill: parent
            hoverEnabled: false
            cursorShape: Qt.PointingHandCursor
            onClicked: stageRow.pomoRoot.resetPrimary()
        }
    }
}
