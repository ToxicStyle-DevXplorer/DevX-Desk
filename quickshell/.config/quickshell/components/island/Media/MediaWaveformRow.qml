import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../../theme"
import "../../../../services"
import ".."

RowLayout {
    required property var mediaRoot
    Layout.fillWidth: true
    spacing: mediaRoot.gridGap

    Text {
        Layout.preferredWidth: 28
        text: waveMa.containsMouse && mediaRoot.durationSec > 0
              ? mediaRoot.fmtTime((waveMa.mouseX / Math.max(1, waveMa.width)) * mediaRoot.durationSec)
              : mediaRoot.fmtTime(mediaRoot.positionSec)
        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
        color: waveMa.containsMouse ? Theme.accentPrimary : Theme.textSecondary
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Item {
        id: waveContainer
        Layout.fillWidth: true
        Layout.preferredHeight: 24

        property real flowPhase: 0.0
        property real energySmooth: mediaRoot.isPlaying ? 1.0 : 0.0
        property real hoverSmooth: waveMa.containsMouse ? 1.0 : 0.0
        property real smoothProgress: mediaRoot.playbackProgress

        Behavior on energySmooth { NumberAnimation { duration: 360; easing.type: Easing.OutExpo } }
        Behavior on hoverSmooth { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on smoothProgress {
            enabled: !waveMa.pressed
            NumberAnimation { duration: 140; easing.type: Easing.OutQuad }
        }

        onSmoothProgressChanged: if (mediaRoot.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
        onEnergySmoothChanged: if (mediaRoot.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
        onHoverSmoothChanged: if (mediaRoot.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()
        onWidthChanged: if (mediaRoot.isCurrentTab && waveCanvas.visible) waveCanvas.requestPaint()

        Timer {
            interval: 33 // ~30 FPS плавный поток волны
            running: mediaRoot.isCurrentTab && (waveContainer.energySmooth > 0.01 || waveContainer.hoverSmooth > 0.01)
            repeat: true
            onTriggered: {
                waveContainer.flowPhase += 0.16 + mediaRoot.bassEnergy * 0.14;
                waveCanvas.requestPaint();
            }
        }

        Canvas {
            id: waveCanvas
            anchors.fill: parent
            antialiasing: true

            property var _cachedGrad: null
            property real _gradHeadX: -1
            property color _gradAcc: "transparent"

            onPaint: {
                let ctx = getContext("2d");
                let w = width;
                let h = height;
                ctx.clearRect(0, 0, w, h);
                if (w <= 4 || h <= 4) return;

                let midY = h * 0.5;
                let prog = Math.max(0, Math.min(1, waveContainer.smoothProgress));
                let headX = prog * w;
                let energy = waveContainer.energySmooth;
                let hover = waveContainer.hoverSmooth;
                let mx = waveMa.mouseX;
                let my = waveMa.mouseY;
                let acc = Theme.accentPrimary;
                let offCol = Theme.matrixOff;
                let bars = mediaRoot.cavaBars;
                let bLen = bars ? bars.length : 0;

                function sampleY(x, phaseShift, ampScale) {
                    let ratio = x / w;
                    let barIdx = bLen > 0 ? Math.min(bLen - 1, Math.floor(ratio * bLen)) : 0;
                    let spec = bLen > 0 ? (bars[barIdx] || 0.2) : 0.2;

                    // Затухание амплитуды у краёв и усиление ближе к головке
                    let edgeEnv = Math.sin(Math.PI * Math.min(1, Math.max(0, ratio)));
                    let wave = Math.sin(x * 0.085 - waveContainer.flowPhase + phaseShift) * 0.65
                             + Math.cos(x * 0.17 + waveContainer.flowPhase * 1.3 - phaseShift) * 0.35;
                    let disp = wave * (2.0 + spec * 7.5) * edgeEnv * energy * ampScale;

                    // Магнитное притяжение струны к курсору мыши
                    if (hover > 0.01) {
                        let dx = x - mx;
                        let dist = Math.abs(dx);
                        if (dist < 42) {
                            let pull = Math.pow(1.0 - dist / 42.0, 2) * hover;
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

                // 1. Будущий трек: минималистичный Glyph-горизонт из микроточек
                let dotStep = 8;
                for (let dx = Math.ceil((headX + 5) / dotStep) * dotStep; dx < w - 2; dx += dotStep) {
                    let ripple = Math.sin(dx * 0.12 - waveContainer.flowPhase * 0.8) * 1.2 * energy;
                    let distCursor = hover > 0.01 ? Math.abs(dx - mx) : 999;
                    let nearCursor = distCursor < 28 ? (1.0 - distCursor / 28.0) * hover : 0;

                    ctx.beginPath();
                    ctx.arc(dx, midY + ripple, 1.0 + nearCursor * 0.9, 0, Math.PI * 2);
                    ctx.fillStyle = nearCursor > 0.1
                        ? Qt.rgba(acc.r, acc.g, acc.b, 0.35 + nearCursor * 0.55)
                        : Qt.rgba(offCol.r, offCol.g, offCol.b, 0.55);
                    ctx.fill();
                }

                // 2. Пройденный трек: двухфазный плазменный филамент (без save/clip/restore)
                let orbY = midY;
                if (headX > 1) {
                    if (energy > 0.04) {
                        drawSmoothCurve(headX, 1.8, 0.72);
                        ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.28 * energy);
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

                    // Шлейф из 3 кинетических микро-искр позади головки
                    if (energy > 0.1) {
                        for (let k = 1; k <= 3; k++) {
                            let tx = headX - k * 6.5;
                            if (tx > 2) {
                                let ty = sampleY(tx, 0.0, 1.0);
                                ctx.beginPath();
                                ctx.arc(tx, ty, 1.5 - k * 0.3, 0, Math.PI * 2);
                                ctx.fillStyle = Qt.rgba(1, 1, 1, (0.55 - k * 0.14) * energy);
                                ctx.fill();
                            }
                        }
                    }
                } else {
                    orbY = sampleY(headX, 0.0, 1.0);
                }

                // 3. Гравитационное кольцо-индикатор в точке воспроизведения
                let orbR = 3.4 + hover * 1.6 + (mediaRoot.bassEnergy * 1.2 * energy);

                // Мягкое внешнее гало
                ctx.beginPath();
                ctx.arc(headX, orbY, orbR + 3.0, 0, Math.PI * 2);
                ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.16 + hover * 0.14);
                ctx.fill();

                // Корпус кольца
                ctx.beginPath();
                ctx.arc(headX, orbY, orbR, 0, Math.PI * 2);
                ctx.fillStyle = Theme.bgElevated;
                ctx.fill();
                ctx.lineWidth = 1.6;
                ctx.strokeStyle = acc;
                ctx.stroke();

                // Яркое ядро внутри кольца
                ctx.beginPath();
                ctx.arc(headX, orbY, 1.3 + hover * 0.4, 0, Math.PI * 2);
                ctx.fillStyle = Theme.textPrimary;
                ctx.fill();
            }
        }

        // Тонкий вертикальный прицел при наведении мышью для точной перемотки
        Rectangle {
            visible: waveMa.containsMouse && mediaRoot.durationSec > 0
            x: Math.max(0, Math.min(parent.width - 1, waveMa.mouseX))
            y: 2
            width: 1
            height: parent.height - 4
            color: Theme.accentPrimary
            opacity: 0.45
        }

        MouseArea {
            id: waveMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: (mouse) => {
                waveCanvas.requestPaint();
                if (pressed) mediaRoot.seekToRatio(mouse.x / Math.max(1, width));
            }
            onPressed: (mouse) => mediaRoot.seekToRatio(mouse.x / Math.max(1, width))
            onExited: waveCanvas.requestPaint()
        }
    }

    Text {
        Layout.preferredWidth: 28
        horizontalAlignment: Text.AlignRight
        text: mediaRoot.fmtTime(mediaRoot.durationSec)
        font.family: Theme.fontMono; font.pixelSize: 8
        color: Theme.textSecondary
    }
}
