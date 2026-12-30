pragma ComponentBehavior: Bound

import QtQuick

// 128-bit Pixel Wall Shatter transition:
// Freezes the outgoing wallpaper, carves glowing pixel cracks from center,
// then breaks 6x4 wall blocks outward/downward to reveal the new wallpaper behind.
Item {
    id: fxRoot

    required property string oldSource
    required property int srcW
    required property int srcH
    property int px: 2
    property int triggerGen: 0
    property real elapsed: 0.0
    readonly property real totalDur: 0.68
    readonly property int gridCols: 6
    readonly property int gridRows: 4

    signal finished()

    readonly property var shardSpecs: {
        const out = [];
        for (let r = 0; r < gridRows; r++) {
            for (let c = 0; c < gridCols; c++) {
                const idx = r * gridCols + c;
                const nx = (c + 0.5) / gridCols - 0.5;
                const ny = (r + 0.5) / gridRows - 0.5;
                const dist = Math.hypot(nx * 1.35, ny);
                const h1 = (((idx * 1664525 + 1013904223) >>> 0) % 1000) / 1000.0;
                const h2 = (((idx * 22695477 + 1) >>> 0) % 1000) / 1000.0;
                out.push({
                    "col": c,
                    "row": r,
                    "delay": Math.min(0.14, dist * 0.19 + h1 * 0.025),
                    "vx": (nx * 460.0) + (h1 - 0.5) * 140.0,
                    "vy": -150.0 + ny * 180.0 - h2 * 130.0,
                    "rotSpd": (nx >= 0 ? 1 : -1) * (32.0 + h2 * 58.0),
                    "shakePhase": h1 * 6.283185
                });
            }
        }
        return out;
    }

    readonly property var dustSpecs: {
        const out = [];
        const cols = ["#fff8dc", "#f6df8f", "#d4af37", "#c8b594", "#a89270"];
        for (let i = 0; i < 18; i++) {
            const h1 = (((i * 214013 + 2531011) >>> 0) % 1000) / 1000.0;
            const h2 = (((i * 1103515245 + 12345) >>> 0) % 1000) / 1000.0;
            const ang = (i / 18.0) * 6.283185 + (h1 - 0.5) * 0.35;
            const spd = 220.0 + h2 * 420.0;
            out.push({
                "nx": 0.5 + Math.cos(ang) * 0.08 * h1,
                "ny": 0.5 + Math.sin(ang) * 0.08 * h2,
                "vx": Math.cos(ang) * spd,
                "vy": Math.sin(ang) * spd - 120.0,
                "sz": (i % 3 === 0) ? 3 : 2,
                "col": cols[i % cols.length]
            });
        }
        return out;
    }

    function restartFX(): void {
        fxRoot.elapsed = 0.0;
        wallCracksCanvas.requestPaint();
        shatterAnim.running = true;
    }

    onTriggerGenChanged: restartFX()
    Component.onCompleted: restartFX()
    Component.onDestruction: shatterAnim.running = false

    FrameAnimation {
        id: shatterAnim
        running: false
        onTriggered: {
            const dt = Math.min(0.05, frameTime);
            fxRoot.elapsed += dt;
            if (fxRoot.elapsed <= 0.16) {
                wallCracksCanvas.requestPaint();
            }
            if (fxRoot.elapsed >= fxRoot.totalDur) {
                shatterAnim.running = false;
                fxRoot.finished();
            }
        }
    }

    // Wall blocks (6x4 = 24 tiles slicing the outgoing wallpaper)
    Repeater {
        model: fxRoot.shardSpecs
        delegate: Item {
            id: wallTile
            required property var modelData

            readonly property real tileW: fxRoot.width / fxRoot.gridCols
            readonly property real tileH: fxRoot.height / fxRoot.gridRows
            readonly property real tileX: modelData.col * tileW
            readonly property real tileY: modelData.row * tileH
            readonly property real lt: Math.max(0.0, fxRoot.elapsed - 0.12 - modelData.delay)
            readonly property bool trembling: fxRoot.elapsed > 0.04 && lt === 0.0
            readonly property real tremorX: trembling ? Math.round(Math.sin(fxRoot.elapsed * 92.0 + modelData.shakePhase) * 2.0) : 0.0
            readonly property real tremorY: trembling ? Math.round(Math.cos(fxRoot.elapsed * 84.0 + modelData.shakePhase) * 2.0) : 0.0

            x: tileX
            y: tileY
            width: Math.ceil(tileW) + 1
            height: Math.ceil(tileH) + 1
            clip: true
            visible: opacity > 0.01
            rotation: wallTile.lt > 0.0 ? (wallTile.modelData.rotSpd * wallTile.lt) : 0.0
            scale: wallTile.lt > 0.0 ? Math.max(0.58, 1.0 - wallTile.lt * 0.60) : 1.0
            opacity: Math.max(0.0, 1.0 - Math.max(0.0, wallTile.lt - 0.14) / 0.28)
            transform: Translate {
                x: wallTile.lt > 0.0 ? (wallTile.modelData.vx * wallTile.lt) : wallTile.tremorX
                y: wallTile.lt > 0.0 ? (wallTile.modelData.vy * wallTile.lt + 1280.0 * wallTile.lt * wallTile.lt) : wallTile.tremorY
            }

            Image {
                x: -wallTile.tileX
                y: -wallTile.tileY
                width: fxRoot.width
                height: fxRoot.height
                source: fxRoot.oldSource
                fillMode: Image.PreserveAspectCrop
                cache: true
                asynchronous: false
                smooth: true
                mipmap: true
                sourceSize: Qt.size(Math.max(1, fxRoot.srcW), Math.max(1, fxRoot.srcH))
            }

            // Crisp pixel fracture rim (flashes bright gold the moment the block cracks free)
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                visible: fxRoot.elapsed > 0.05
                border.width: Math.max(1, fxRoot.px)
                border.color: (wallTile.lt > 0.0 && wallTile.lt < 0.08) ? "#f6df8f" : "#1e1009"
                opacity: wallTile.lt > 0.0 ? 0.90 : Math.min(0.65, fxRoot.elapsed * 6.0)
            }
        }
    }

    // Center-out pixel fracture cracks drawn during the initial freeze phase (0..0.16s)
    Canvas {
        id: wallCracksCanvas
        anchors.fill: parent
        visible: fxRoot.elapsed < 0.18
        opacity: Math.max(0.0, 1.0 - Math.max(0.0, fxRoot.elapsed - 0.12) / 0.06)
        renderStrategy: Canvas.Cooperative

        onPaint: {
            if (!visible || width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            if (!ctx) return;
            ctx.reset();
            ctx.imageSmoothingEnabled = false;

            const p = Math.max(2, fxRoot.px);
            const prog = Math.min(1.0, fxRoot.elapsed / 0.125);
            if (prog <= 0.02) return;

            const cx = Math.floor(width * 0.5);
            const cy = Math.floor(height * 0.5);
            const maxR = Math.hypot(width, height) * 0.58 * prog;

            function drawCrackRay(ang, lenMul, seed) {
                const steps = 18;
                const stepLen = (maxR * lenMul) / steps;
                for (let i = 0; i < steps; i++) {
                    const f = i / steps;
                    const jitter = Math.sin(i * 2.7 + seed) * 14.0 + Math.cos(i * 4.3 + seed * 1.7) * 7.0;
                    const jitterNext = Math.sin((i + 1) * 2.7 + seed) * 14.0 + Math.cos((i + 1) * 4.3 + seed * 1.7) * 7.0;
                    const pxX = Math.round((cx + Math.cos(ang) * (i * stepLen) - Math.sin(ang) * jitter) / p) * p;
                    const pyY = Math.round((cy + Math.sin(ang) * (i * stepLen) + Math.cos(ang) * jitter) / p) * p;
                    const nextX = Math.round((cx + Math.cos(ang) * ((i + 1) * stepLen) - Math.sin(ang) * jitterNext) / p) * p;
                    const nextY = Math.round((cy + Math.sin(ang) * ((i + 1) * stepLen) + Math.cos(ang) * jitterNext) / p) * p;
                    const segSteps = Math.max(1, Math.ceil(Math.hypot(nextX - pxX, nextY - pyY) / p));
                    const wPx = f < 0.35 ? p * 3 : (f < 0.72 ? p * 2 : p);
                    for (let s = 0; s < segSteps; s++) {
                        const k = s / segSteps;
                        const rx = Math.round((pxX + (nextX - pxX) * k) / p) * p;
                        const ry = Math.round((pyY + (nextY - pyY) * k) / p) * p;
                        ctx.fillStyle = "#140d0a";
                        ctx.fillRect(rx - p, ry - p, wPx + p * 2, wPx + p * 2);
                        ctx.fillStyle = f < 0.45 ? "#fff8dc" : "#f6df8f";
                        ctx.fillRect(rx, ry, wPx, wPx);
                    }
                }
            }

            const rays = [0.22, 0.96, 1.78, 2.55, 3.38, 4.16, 4.98, 5.74];
            for (let r = 0; r < rays.length; r++) {
                drawCrackRay(rays[r], (r % 2 === 0) ? 1.0 : 0.78, r * 3.1 + 0.7);
            }
        }
    }

    // 18 pixel debris / spark chips bursting out as the wall fractures
    Repeater {
        model: fxRoot.dustSpecs
        delegate: Rectangle {
            id: dustChip
            required property var modelData
            readonly property real dt: Math.max(0.0, fxRoot.elapsed - 0.10)
            visible: dt > 0.0 && opacity > 0.01
            width: modelData.sz * fxRoot.px
            height: modelData.sz * fxRoot.px
            color: modelData.col
            opacity: Math.max(0.0, 1.0 - dt / 0.46)
            transform: Translate {
                x: dustChip.modelData.nx * fxRoot.width + dustChip.modelData.vx * dustChip.dt
                y: dustChip.modelData.ny * fxRoot.height + dustChip.modelData.vy * dustChip.dt + 840.0 * dustChip.dt * dustChip.dt
            }
        }
    }
}
