// =========================================================================
// [FX] STUDENT COMPANION — Theme-Adaptive Canvas Accent Layer
// Modes: "screentone" (static 45° halftone), "speedlines" (Shuchusen rays),
//        "dndWedges" (theme-aware corner accent wedges with crisp diagonal edge).
// Zero Timers, zero layer.samples, repaints only on explicit state changes.
// =========================================================================
import QtQuick

Canvas {
    id: fx

    property string mode: "screentone" // "screentone" | "speedlines" | "dndWedges"
    property color inkColor: "#cba6f7"
    property color fillColor: "#141418"
    property string corner: "allCorners"
    property real baseOpacity: 0.14
    property int step: 8
    property real spreadFactor: 0.34
    property bool suppressed: false

    // Speedlines parameters
    property int level: 0          // 0=off, 1=T-15, 2=T-10, 3=T-05/END
    property int safeMarginX: 52
    property int safeMarginY: 16
    property int tickSeed: 0

    // DND corner wedge parameters
    property int wedgeLeg: 36

    visible: (mode === "speedlines") ? (level > 0 && !suppressed) : !suppressed

    onModeChanged: if (width > 0 && height > 0) requestPaint()
    onInkColorChanged: if (visible && width > 0 && height > 0) requestPaint()
    onFillColorChanged: if (visible && width > 0 && height > 0) requestPaint()
    onCornerChanged: if (visible && width > 0 && height > 0) requestPaint()
    onBaseOpacityChanged: if (visible && width > 0 && height > 0) requestPaint()
    onStepChanged: if (visible && width > 0 && height > 0) requestPaint()
    onSpreadFactorChanged: if (visible && width > 0 && height > 0) requestPaint()
    onSuppressedChanged: if (width > 0 && height > 0) requestPaint()
    onLevelChanged: if (width > 0 && height > 0) requestPaint()
    onTickSeedChanged: if (visible && width > 0 && height > 0) requestPaint()
    onWedgeLegChanged: if (visible && width > 0 && height > 0) requestPaint()
    onWidthChanged: if (width > 0 && height > 0) requestPaint()
    onHeightChanged: if (width > 0 && height > 0) requestPaint()
    onVisibleChanged: if (width > 0 && height > 0) requestPaint()

    function _rand(idx, salt) {
        const x = Math.sin((idx + 1) * 12.9898 + (salt + 1) * 78.233) * 43758.5453;
        return x - Math.floor(x);
    }

    function _paintScreentone(ctx) {
        const s = Math.max(5, step);
        const maxDist = Math.max(40, Math.hypot(width, height) * spreadFactor);
        ctx.fillStyle = inkColor;

        const anchors = [];
        if (corner === "topLeft" || corner === "allCorners") anchors.push({ x: 0, y: 0 });
        if (corner === "topRight" || corner === "allCorners") anchors.push({ x: width, y: 0 });
        if (corner === "bottomLeft" || corner === "allCorners") anchors.push({ x: 0, y: height });
        if (corner === "bottomRight" || corner === "allCorners") anchors.push({ x: width, y: height });
        if (anchors.length === 0) anchors.push({ x: width, y: height });

        const rows = Math.ceil(height / s) + 2;
        const cols = Math.ceil(width / s) + 2;
        for (let r = -1; r < rows; r++) {
            const y = r * s;
            const xOff = (Math.abs(r) % 2 === 1) ? s * 0.5 : 0;
            for (let c = -1; c < cols; c++) {
                const x = c * s + xOff;
                if (x < -s || x > width + s || y < -s || y > height + s) continue;
                let minDist = maxDist + 1;
                for (let i = 0; i < anchors.length; i++) {
                    const dx = x - anchors[i].x;
                    const dy = y - anchors[i].y;
                    const d = Math.sqrt(dx * dx + dy * dy);
                    if (d < minDist) minDist = d;
                }
                const k = Math.max(0.0, 1.0 - (minDist / maxDist));
                if (k <= 0.12) continue;
                const rad = 0.8 + 1.25 * k;
                ctx.globalAlpha = Math.max(0.0, Math.min(1.0, baseOpacity * (0.28 + 0.72 * k)));
                ctx.beginPath();
                ctx.arc(x, y, rad, 0, Math.PI * 2);
                ctx.fill();
            }
        }
    }

    function _paintSpeedlines(ctx) {
        if (level <= 0) return;
        const cx = width * 0.5;
        const cy = height * 0.5;
        const outerR = Math.hypot(cx, cy) + 24;

        const sx = Math.min(width * 0.28, Math.max(20, safeMarginX));
        const sy = Math.min(height * 0.26, Math.max(8, safeMarginY));
        const sw = Math.max(10, width - sx * 2);
        const sh = Math.max(10, height - sy * 2);

        ctx.save();
        // Opposite winding (outer CW + inner CCW) cuts out the safe text area under both clip rules.
        ctx.beginPath();
        ctx.moveTo(0, 0);
        ctx.lineTo(width, 0);
        ctx.lineTo(width, height);
        ctx.lineTo(0, height);
        ctx.closePath();
        ctx.moveTo(sx, sy);
        ctx.lineTo(sx, sy + sh);
        ctx.lineTo(sx + sw, sy + sh);
        ctx.lineTo(sx + sw, sy);
        ctx.closePath();
        ctx.clip();

        const rayCount = level === 1 ? 22 : (level === 2 ? 36 : 60);
        const alpha = level === 1 ? 0.22 : (level === 2 ? 0.36 : 0.64);
        ctx.fillStyle = inkColor;

        for (let i = 0; i < rayCount; i++) {
            const baseAngle = (i / rayCount) * Math.PI * 2;
            const r1 = _rand(i, tickSeed);
            const r2 = _rand(i + 17, tickSeed + 3);
            const r3 = _rand(i + 43, tickSeed + 9);

            if (level < 3) {
                const cornerness = Math.abs(Math.cos(baseAngle)) * Math.abs(Math.sin(baseAngle));
                if (cornerness < (level === 1 ? 0.28 : 0.16)) continue;
            }

            const angle = baseAngle + (r1 - 0.5) * (level === 3 ? 0.042 : 0.028);
            const half = level === 3 ? (0.004 + r2 * 0.010) : (0.003 + r2 * 0.006);
            const innerFactor = level === 1 ? (0.80 + r3 * 0.12) : (level === 2 ? (0.68 + r3 * 0.16) : (0.46 + r3 * 0.28));
            const innerR = outerR * innerFactor;

            ctx.globalAlpha = level === 3 ? Math.max(0.35, Math.min(0.75, alpha * (0.76 + 0.28 * r2))) : alpha;
            ctx.beginPath();
            ctx.moveTo(cx + Math.cos(angle - half) * outerR, cy + Math.sin(angle - half) * outerR);
            ctx.lineTo(cx + Math.cos(angle + half) * outerR, cy + Math.sin(angle + half) * outerR);
            ctx.lineTo(cx + Math.cos(angle) * innerR, cy + Math.sin(angle) * innerR);
            ctx.closePath();
            ctx.fill();
        }
        ctx.restore();
    }

    function _paintDndWedges(ctx) {
        const leg = Math.max(18, wedgeLeg);
        const drawCorner = (x0, y0, x1, y1, x2, y2) => {
            ctx.save();
            ctx.fillStyle = fillColor;
            ctx.globalAlpha = 0.22;
            ctx.beginPath();
            ctx.moveTo(x0, y0);
            ctx.lineTo(x1, y1);
            ctx.lineTo(x2, y2);
            ctx.closePath();
            ctx.fill();

            ctx.strokeStyle = inkColor;
            ctx.globalAlpha = 0.85;
            ctx.lineWidth = 2.0;
            ctx.beginPath();
            ctx.moveTo(x1, y1);
            ctx.lineTo(x2, y2);
            ctx.stroke();
            ctx.restore();
        };

        drawCorner(0, 0, leg, 0, 0, leg);
        drawCorner(width, 0, width - leg, 0, width, leg);
        drawCorner(0, height, leg, height, 0, height - leg);
        drawCorner(width, height, width - leg, height, width, height - leg);
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (!visible || suppressed || width <= 0 || height <= 0) return;
        if (mode === "screentone") _paintScreentone(ctx);
        else if (mode === "speedlines") _paintSpeedlines(ctx);
        else if (mode === "dndWedges") _paintDndWedges(ctx);
    }
}
