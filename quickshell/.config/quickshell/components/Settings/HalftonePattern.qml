pragma ComponentBehavior: Bound
import QtQuick

Canvas {
    id: ht
    property var ui
    property real patternOpacity: 0.075
    property int step: 8
    property bool cornerFade: true
    visible: ui && !ui.perfMode && !ui.solidSurfaces && ui.isManga
    layer.enabled: visible
    renderStrategy: Canvas.Cooperative
    property color dotColor: ui ? ui.cText : "#ffffff"

    onDotColorChanged: if (visible) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onWidthChanged: if (visible) requestPaint()
    onHeightChanged: if (visible) requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (!visible || width <= 0 || height <= 0) return;
        ctx.fillStyle = dotColor;
        const s = step;
        const maxD = Math.sqrt(width * width + height * height) * 0.65;
        const maxDSq = maxD * maxD;
        const invMaxD = maxD > 0 ? (1.0 / maxD) : 0.0;
        const twoPi = Math.PI * 2;
        for (let y = 0; y < height + s; y += s) {
            const rowIdx = Math.round(y / s);
            const xOff = (rowIdx % 2 === 1) ? s * 0.5 : 0;
            for (let x = -s; x < width + s; x += s) {
                const px = x + xOff;
                let k = 1.0;
                if (cornerFade) {
                    const dx = width - px;
                    const dy = y;
                    const distSq = dx * dx + dy * dy;
                    if (distSq >= maxDSq) continue;
                    k = 1.0 - Math.sqrt(distSq) * invMaxD;
                }
                if (k > 0.08) {
                    const rad = 1.0 + 0.8 * k;
                    ctx.globalAlpha = patternOpacity * (0.35 + 0.65 * k);
                    ctx.beginPath();
                    ctx.arc(px, y, rad, 0, twoPi);
                    ctx.fill();
                }
            }
        }
    }
}
