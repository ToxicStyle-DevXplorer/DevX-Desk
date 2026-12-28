pragma ComponentBehavior: Bound

// =========================================================================
// [FX] STUDENT COMPANION — Theme-Adaptive GPU / Canvas Accent Layer
// Modes: "dndWedges" (0-VRAM GPU corner wedges),
//        "screentone" (cached 4-bucket halftone Canvas),
//        "speedlines" (Shuchusen rays Canvas).
// Zero Timers, zero VRAM when suppressed or in dndWedges mode.
// =========================================================================
import QtQuick

Item {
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

    readonly property int _leg: Math.max(18, wedgeLeg)
    readonly property real _diag: Math.ceil(_leg * 1.41421356)
    readonly property color _wedgeFill: Qt.alpha(fillColor, 0.22)
    readonly property color _wedgeStroke: Qt.alpha(inkColor, 0.85)

    visible: (mode === "speedlines") ? (level > 0 && !suppressed) : !suppressed

    // --- Mode 1: GPU DND Corner Wedges (0 Canvas VRAM!) ---
    Loader {
        active: fx.visible && fx.mode === "dndWedges" && fx.width > 0 && fx.height > 0
        anchors.fill: parent
        sourceComponent: Item {
            anchors.fill: parent

            // Top-Left
            Item {
                x: 0; y: 0; width: fx._leg; height: fx._leg; clip: true
                Rectangle {
                    width: fx._diag; height: fx._diag
                    x: -width * 0.5; y: -height * 0.5
                    rotation: 45
                    color: fx._wedgeFill
                    border.width: 2
                    border.color: fx._wedgeStroke
                }
            }
            // Top-Right
            Item {
                anchors.right: parent.right; y: 0; width: fx._leg; height: fx._leg; clip: true
                Rectangle {
                    width: fx._diag; height: fx._diag
                    x: fx._leg - width * 0.5; y: -height * 0.5
                    rotation: 45
                    color: fx._wedgeFill
                    border.width: 2
                    border.color: fx._wedgeStroke
                }
            }
            // Bottom-Left
            Item {
                x: 0; anchors.bottom: parent.bottom; width: fx._leg; height: fx._leg; clip: true
                Rectangle {
                    width: fx._diag; height: fx._diag
                    x: -width * 0.5; y: fx._leg - height * 0.5
                    rotation: 45
                    color: fx._wedgeFill
                    border.width: 2
                    border.color: fx._wedgeStroke
                }
            }
            // Bottom-Right
            Item {
                anchors.right: parent.right; anchors.bottom: parent.bottom; width: fx._leg; height: fx._leg; clip: true
                Rectangle {
                    width: fx._diag; height: fx._diag
                    x: fx._leg - width * 0.5; y: fx._leg - height * 0.5
                    rotation: 45
                    color: fx._wedgeFill
                    border.width: 2
                    border.color: fx._wedgeStroke
                }
            }
        }
    }

    // --- Mode 2 & 3: Lazy Canvas for Screentone (GPU-cached) / Speedlines ---
    Loader {
        active: fx.visible && fx.mode !== "dndWedges" && fx.width > 0 && fx.height > 0
        anchors.fill: parent
        sourceComponent: Canvas {
            id: fxCanvas
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            layer.enabled: fx.mode === "screentone"

            readonly property string _m: fx.mode
            readonly property color _ink: fx.inkColor
            readonly property string _crn: fx.corner
            readonly property real _op: fx.baseOpacity
            readonly property int _st: fx.step
            readonly property real _sp: fx.spreadFactor
            readonly property int _lv: fx.level
            readonly property int _ts: fx.tickSeed

            on_MChanged: requestPaint()
            on_InkChanged: requestPaint()
            on_CrnChanged: requestPaint()
            on_OpChanged: requestPaint()
            on_StChanged: requestPaint()
            on_SpChanged: requestPaint()
            on_LvChanged: requestPaint()
            on_TsChanged: requestPaint()
            onWidthChanged: if (width > 0 && height > 0) requestPaint()
            onHeightChanged: if (width > 0 && height > 0) requestPaint()

            function _rand(idx: int, salt: int): real {
                const x = Math.sin((idx + 1) * 12.9898 + (salt + 1) * 78.233) * 43758.5453;
                return x - Math.floor(x);
            }

            function _paintScreentone(ctx): void {
                const s = Math.max(5, fx.step);
                const maxDist = Math.max(40, Math.hypot(width, height) * fx.spreadFactor);
                const maxDistSq = maxDist * maxDist;
                const invMaxDist = 1.0 / maxDist;
                ctx.fillStyle = fx.inkColor;

                const anchors = [];
                if (fx.corner === "topLeft" || fx.corner === "allCorners") anchors.push({ x: 0, y: 0 });
                if (fx.corner === "topRight" || fx.corner === "allCorners") anchors.push({ x: width, y: 0 });
                if (fx.corner === "bottomLeft" || fx.corner === "allCorners") anchors.push({ x: 0, y: height });
                if (fx.corner === "bottomRight" || fx.corner === "allCorners") anchors.push({ x: width, y: height });
                if (anchors.length === 0) anchors.push({ x: width, y: height });

                // Group dots into 4 alpha buckets -> 4 ctx.fill() calls instead of hundreds!
                const buckets = [[], [], [], []];
                const rows = Math.ceil(height / s) + 2;
                const cols = Math.ceil(width / s) + 2;
                for (let r = -1; r < rows; r++) {
                    const y = r * s;
                    const xOff = (Math.abs(r) % 2 === 1) ? s * 0.5 : 0;
                    for (let c = -1; c < cols; c++) {
                        const x = c * s + xOff;
                        if (x < -s || x > width + s || y < -s || y > height + s) continue;
                        let minDistSq = maxDistSq + 1;
                        for (let i = 0; i < anchors.length; i++) {
                            const dx = x - anchors[i].x;
                            const dy = y - anchors[i].y;
                            const dSq = dx * dx + dy * dy;
                            if (dSq < minDistSq) minDistSq = dSq;
                        }
                        if (minDistSq >= maxDistSq) continue;
                        const k = 1.0 - (Math.sqrt(minDistSq) * invMaxDist);
                        if (k <= 0.12) continue;
                        const rad = 0.8 + 1.25 * k;
                        const bIdx = Math.min(3, Math.floor(((k - 0.12) / 0.88) * 4));
                        buckets[bIdx].push(x, y, rad);
                    }
                }

                const alphas = [0.42, 0.62, 0.82, 1.0];
                const twoPi = Math.PI * 2;
                for (let b = 0; b < 4; b++) {
                    const pts = buckets[b];
                    if (pts.length === 0) continue;
                    ctx.globalAlpha = Math.max(0.0, Math.min(1.0, fx.baseOpacity * alphas[b]));
                    ctx.beginPath();
                    for (let i = 0; i < pts.length; i += 3) {
                        const px = pts[i], py = pts[i + 1], pr = pts[i + 2];
                        ctx.moveTo(px + pr, py);
                        ctx.arc(px, py, pr, 0, twoPi);
                    }
                    ctx.fill();
                }
            }

            function _paintSpeedlines(ctx): void {
                if (fx.level <= 0) return;
                const cx = width * 0.5;
                const cy = height * 0.5;
                const outerR = Math.hypot(cx, cy) + 24;

                const sx = Math.min(width * 0.28, Math.max(20, fx.safeMarginX));
                const sy = Math.min(height * 0.26, Math.max(8, fx.safeMarginY));
                const sw = Math.max(10, width - sx * 2);
                const sh = Math.max(10, height - sy * 2);

                ctx.save();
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

                const rayCount = fx.level === 1 ? 22 : (fx.level === 2 ? 36 : 60);
                const alpha = fx.level === 1 ? 0.22 : (fx.level === 2 ? 0.36 : 0.64);
                ctx.fillStyle = fx.inkColor;
                ctx.globalAlpha = alpha;
                ctx.beginPath();

                for (let i = 0; i < rayCount; i++) {
                    const baseAngle = (i / rayCount) * Math.PI * 2;
                    const r1 = _rand(i, fx.tickSeed);
                    const r2 = _rand(i + 17, fx.tickSeed + 3);
                    const r3 = _rand(i + 43, fx.tickSeed + 9);

                    if (fx.level < 3) {
                        const cornerness = Math.abs(Math.cos(baseAngle)) * Math.abs(Math.sin(baseAngle));
                        if (cornerness < (fx.level === 1 ? 0.28 : 0.16)) continue;
                    }

                    const angle = baseAngle + (r1 - 0.5) * (fx.level === 3 ? 0.042 : 0.028);
                    const half = fx.level === 3 ? (0.004 + r2 * 0.010) : (0.003 + r2 * 0.006);
                    const innerFactor = fx.level === 1 ? (0.80 + r3 * 0.12) : (fx.level === 2 ? (0.68 + r3 * 0.16) : (0.46 + r3 * 0.28));
                    const innerR = outerR * innerFactor;

                    ctx.moveTo(cx + Math.cos(angle - half) * outerR, cy + Math.sin(angle - half) * outerR);
                    ctx.lineTo(cx + Math.cos(angle + half) * outerR, cy + Math.sin(angle + half) * outerR);
                    ctx.lineTo(cx + Math.cos(angle) * innerR, cy + Math.sin(angle) * innerR);
                    ctx.closePath();
                }
                ctx.fill();
                ctx.restore();
            }

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                if (!fx.visible || fx.suppressed || width <= 0 || height <= 0) return;
                if (fx.mode === "screentone") _paintScreentone(ctx);
                else if (fx.mode === "speedlines") _paintSpeedlines(ctx);
            }
        }
    }
}
