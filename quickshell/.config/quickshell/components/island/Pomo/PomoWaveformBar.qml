pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../theme"

RowLayout {
    id: pomoWaveRow
    required property var pomoRoot
    readonly property var sty: pomoRoot.sty
    Layout.fillWidth: true
    spacing: pomoRoot.gridGap

    readonly property real barRatio: {
        if (pomoRoot.activeMode === "POMO") return pomoRoot.timerProgress;
        if (pomoRoot.activeMode === "BREATH") return pomoRoot.breathProgress;
        return (pomoRoot.swDeciseconds % 600) / 600.0;
    }

    Text {
        Layout.preferredWidth: 28
        text: (waveMa.containsMouse && pomoWaveRow.pomoRoot.activeMode === "POMO" && pomoWaveRow.pomoRoot.timerTotal > 0)
              ? pomoWaveRow.pomoRoot.fmtMMSS(Math.round((waveMa.mouseX / Math.max(1, waveMa.width)) * pomoWaveRow.pomoRoot.timerTotal))
              : (pomoWaveRow.pomoRoot.activeMode === "POMO"
                 ? pomoWaveRow.pomoRoot.fmtMMSS(Math.max(0, pomoWaveRow.pomoRoot.timerTotal - pomoWaveRow.pomoRoot.timerLeft))
                 : (pomoWaveRow.pomoRoot.activeMode === "BREATH"
                    ? pomoWaveRow.pomoRoot.breathPhases[pomoWaveRow.pomoRoot.breathPhaseIdx]
                    : pomoWaveRow.pomoRoot.fmtMMSS(Math.floor(pomoWaveRow.pomoRoot.swDeciseconds / 10))))
        textFormat: Text.PlainText
        font.family: pomoWaveRow.sty.fontMono; font.pixelSize: 8; font.bold: true
        color: (waveMa.containsMouse && pomoWaveRow.pomoRoot.activeMode === "POMO") ? pomoWaveRow.sty.accent : pomoWaveRow.sty.textDim
        Behavior on color { enabled: pomoWaveRow.sty.allowAnims; ColorAnimation { duration: 150 } }
    }

    Item {
        id: waveContainer
        Layout.fillWidth: true
        Layout.preferredHeight: 24

        property real flowPhase: 0.0
        property real energySmooth: pomoWaveRow.pomoRoot.isAnyRunning ? 1.0 : 0.0
        property real hoverSmooth: waveMa.containsMouse ? 1.0 : 0.0
        property real smoothProgress: pomoWaveRow.barRatio
        property real _accumDt: 0.0

        Behavior on energySmooth { enabled: pomoWaveRow.sty.allowAnims; NumberAnimation { duration: 360; easing.type: Easing.OutExpo } }
        Behavior on hoverSmooth { enabled: pomoWaveRow.sty.allowAnims; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on smoothProgress {
            enabled: pomoWaveRow.sty.allowAnims && !waveMa.pressed
            NumberAnimation {
                duration: pomoWaveRow.pomoRoot.activeMode === "BREATH" ? 900 : 140
                easing.type: pomoWaveRow.pomoRoot.activeMode === "BREATH" ? Easing.InOutSine : Easing.OutQuad
            }
        }

        onSmoothProgressChanged: if (pomoWaveRow.pomoRoot.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
        onEnergySmoothChanged: if (pomoWaveRow.pomoRoot.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
        onHoverSmoothChanged: if (pomoWaveRow.pomoRoot.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
        onWidthChanged: if (pomoWaveRow.pomoRoot.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()

        // VSync FrameAnimation вместо Timer(33)
        FrameAnimation {
            running: pomoWaveRow.pomoRoot.isCurrentTab
                     && waveContainer.visible
                     && pomoWaveRow.sty.allowAnims
                     && (waveContainer.energySmooth > 0.01 || waveContainer.hoverSmooth > 0.01)
            onTriggered: {
                let dt = Math.min(0.05, frameTime);
                waveContainer.flowPhase += dt * (pomoWaveRow.pomoRoot.activeMode === "STOPWATCH" ? 7.2 : 5.4);
                waveContainer._accumDt += dt;
                if (waveContainer._accumDt >= 0.025) {
                    waveContainer._accumDt = 0.0;
                    waveCanvas.requestPaint();
                }
            }
        }

        Canvas {
            id: waveCanvas
            anchors.fill: parent
            antialiasing: true
            renderStrategy: Canvas.Cooperative

            property var _cachedGrad: null
            property real _gradHeadX: -1
            property color _gradAcc: "transparent"

            onPaint: {
                if (!visible) return;
                let w = width;
                let h = height;
                if (w <= 4 || h <= 4) return;
                let ctx = getContext("2d");
                ctx.clearRect(0, 0, w, h);

                let midY = h * 0.5;
                let prog = Math.max(0, Math.min(1, waveContainer.smoothProgress));
                let headX = prog * w;
                let energy = waveContainer.energySmooth;
                let hover = waveContainer.hoverSmooth;
                let mx = waveMa.mouseX;
                let my = waveMa.mouseY;
                let acc = pomoWaveRow.pomoRoot.modeAccent;
                let offCol = pomoWaveRow.sty.matrixOff;
                let cardCol = pomoWaveRow.sty.card;
                let textCol = pomoWaveRow.sty.text;
                let phase = waveContainer.flowPhase;

                let offDotCol = Qt.rgba(offCol.r, offCol.g, offCol.b, 0.55);
                let secFilamentCol = Qt.rgba(acc.r, acc.g, acc.b, 0.28 * energy);
                let haloCol = Qt.rgba(acc.r, acc.g, acc.b, 0.16 + hover * 0.14);

                function sampleY(x, phaseShift, ampScale) {
                    let ratio = x / w;
                    let edgeEnv = Math.sin(Math.PI * Math.min(1, Math.max(0, ratio)));
                    let harmonic = 0.35 + 0.22 * Math.sin(ratio * 14.0 - phase * 0.7);
                    let wave = Math.sin(x * 0.085 - phase + phaseShift) * 0.65
                             + Math.cos(x * 0.17 + phase * 1.3 - phaseShift) * 0.35;
                    let disp = wave * (2.0 + harmonic * 7.5) * edgeEnv * energy * ampScale;

                    if (hover > 0.01) {
                        let dist = Math.abs(x - mx);
                        if (dist < 42) {
                            let t = 1.0 - dist / 42.0;
                            let pull = t * t * hover;
                            let targetPullY = Math.max(-7, Math.min(7, (my - midY) * 0.75));
                            disp += targetPullY * pull;
                        }
                    }
                    return midY + disp;
                }

                function drawSmoothCurve(maxX, phaseShift, ampScale) {
                    let step = 8;
                    let prevX = 0;
                    let prevY = sampleY(0, phaseShift, ampScale);
                    ctx.beginPath();
                    ctx.moveTo(prevX, prevY);
                    for (let x = step; x < maxX; x += step) {
                        let curY = sampleY(x, phaseShift, ampScale);
                        let midX = (prevX + x) * 0.5;
                        ctx.quadraticCurveTo(prevX, prevY, midX, (prevY + curY) * 0.5);
                        prevX = x;
                        prevY = curY;
                    }
                    let endY = sampleY(maxX, phaseShift, ampScale);
                    ctx.quadraticCurveTo(prevX, prevY, maxX, endY);
                    return endY;
                }

                // 1. Батчинг далёких микроточек в один fill()
                let dotStep = 8;
                let startDotX = Math.ceil((headX + 5) / dotStep) * dotStep;
                ctx.beginPath();
                for (let dx = startDotX; dx < w - 2; dx += dotStep) {
                    let distCursor = hover > 0.01 ? Math.abs(dx - mx) : 999;
                    if (distCursor < 28 && (1.0 - distCursor / 28.0) * hover > 0.1) continue;
                    let dy = midY + Math.sin(dx * 0.12 - phase * 0.8) * 1.2 * energy;
                    ctx.moveTo(dx + 1.0, dy);
                    ctx.arc(dx, dy, 1.0, 0, Math.PI * 2);
                }
                ctx.fillStyle = offDotCol;
                ctx.fill();

                if (hover > 0.01) {
                    for (let dx = startDotX; dx < w - 2; dx += dotStep) {
                        let distCursor = Math.abs(dx - mx);
                        if (distCursor >= 28) continue;
                        let nearCursor = (1.0 - distCursor / 28.0) * hover;
                        if (nearCursor <= 0.1) continue;
                        let dy = midY + Math.sin(dx * 0.12 - phase * 0.8) * 1.2 * energy;
                        ctx.beginPath();
                        ctx.arc(dx, dy, 1.0 + nearCursor * 0.9, 0, Math.PI * 2);
                        ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.35 + nearCursor * 0.55);
                        ctx.fill();
                    }
                }

                // 2. Пройденный отрезок: двухфазный плазменный филамент
                let orbY = midY;
                if (headX > 1) {
                    if (energy > 0.04) {
                        drawSmoothCurve(headX, 1.8, 0.72);
                        ctx.strokeStyle = secFilamentCol;
                        ctx.lineWidth = 1.2;
                        ctx.stroke();
                    }

                    if (!_cachedGrad || Math.abs(headX - _gradHeadX) > 4 || _gradAcc !== acc) {
                        let grad = ctx.createLinearGradient(0, 0, Math.max(12, headX), 0);
                        grad.addColorStop(0.0, Qt.rgba(acc.r, acc.g, acc.b, 0.28));
                        grad.addColorStop(0.65, Qt.rgba(acc.r, acc.g, acc.b, 0.82));
                        grad.addColorStop(1.0, Qt.rgba(acc.r, acc.g, acc.b, 1.0));
                        _cachedGrad = grad;
                        _gradHeadX = headX;
                        _gradAcc = acc;
                    }

                    orbY = drawSmoothCurve(headX, 0.0, 1.0);
                    ctx.strokeStyle = _cachedGrad;
                    ctx.lineWidth = 2.0 + hover * 0.4;
                    ctx.lineCap = "round";
                    ctx.stroke();

                    if (energy > 0.1) {
                        for (let k = 1; k <= 3; k++) {
                            let tx = headX - k * 6.5;
                            if (tx > 2) {
                                let ty = sampleY(tx, 0.0, 1.0);
                                ctx.beginPath();
                                ctx.arc(tx, ty, 1.5 - k * 0.3, 0, Math.PI * 2);
                                ctx.fillStyle = Qt.alpha(textCol, (0.55 - k * 0.14) * energy);
                                ctx.fill();
                            }
                        }
                    }
                } else {
                    orbY = sampleY(headX, 0.0, 1.0);
                }

                let pulse = 0.5 + 0.5 * Math.sin(phase * 0.8);
                let orbR = 3.4 + hover * 1.6 + (pulse * 0.9 * energy);

                ctx.beginPath();
                ctx.arc(headX, orbY, orbR + 3.0, 0, Math.PI * 2);
                ctx.fillStyle = haloCol;
                ctx.fill();

                ctx.beginPath();
                ctx.arc(headX, orbY, orbR, 0, Math.PI * 2);
                ctx.fillStyle = cardCol;
                ctx.fill();
                ctx.lineWidth = 1.6;
                ctx.strokeStyle = acc;
                ctx.stroke();

                ctx.beginPath();
                ctx.arc(headX, orbY, 1.3 + hover * 0.4, 0, Math.PI * 2);
                ctx.fillStyle = textCol;
                ctx.fill();
            }
        }

        // Тонкий вертикальный прицел (GPU Translate)
        Rectangle {
            visible: waveMa.containsMouse && pomoWaveRow.pomoRoot.activeMode === "POMO" && pomoWaveRow.pomoRoot.timerTotal > 0
            x: 0
            y: 2
            width: 1
            height: parent.height - 4
            color: pomoWaveRow.sty.accent
            opacity: 0.45
            transform: Translate { x: Math.max(0, Math.min(waveContainer.width - 1, waveMa.mouseX)) }
        }

        MouseArea {
            id: waveMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pomoWaveRow.pomoRoot.activeMode === "POMO" ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPositionChanged: (mouse) => {
                waveCanvas.requestPaint();
                if (pressed && pomoWaveRow.pomoRoot.activeMode === "POMO") {
                    pomoWaveRow.pomoRoot.scrubPomoRatio(mouse.x / Math.max(1, width));
                }
            }
            onPressed: (mouse) => {
                if (pomoWaveRow.pomoRoot.activeMode === "POMO") {
                    pomoWaveRow.pomoRoot.scrubPomoRatio(mouse.x / Math.max(1, width));
                }
            }
            onExited: waveCanvas.requestPaint()
        }
    }

    Text {
        Layout.preferredWidth: 28
        horizontalAlignment: Text.AlignRight
        text: pomoWaveRow.pomoRoot.activeMode === "POMO"
              ? pomoWaveRow.pomoRoot.fmtMMSS(pomoWaveRow.pomoRoot.timerTotal)
              : (pomoWaveRow.pomoRoot.activeMode === "BREATH" ? (pomoWaveRow.pomoRoot.breathSecLeft + "s") : "1:00")
        textFormat: Text.PlainText
        font.family: pomoWaveRow.sty.fontMono; font.pixelSize: 8
        color: pomoWaveRow.sty.textDim
    }
}
