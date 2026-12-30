pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: ornaments

    required property color obsidianColor
    required property color goldColor
    required property color goldDimColor
    required property color burgundyColor
    property real uiScale: 1.0
    property real astrolabeAngle: 0.0
    property bool animateWheel: true
    property bool perfMode: false
    property real vignetteStrength: 1.0

    readonly property real s: uiScale
    readonly property int px: Math.max(2, Math.round(2 * s))
    readonly property int wheelPx: Math.max(3, Math.round(3 * s))

    Behavior on astrolabeAngle {
        enabled: ornaments.animateWheel && !ornaments.perfMode
        NumberAnimation {
            id: astrolabeSpinAnim
            duration: 420
            easing.type: Easing.OutCubic
        }
    }

    // =========================================================================
    // 1. 16-BIT СТУПЕНЧАТАЯ ВИНЬЕТКА С ПИКСЕЛЬНЫМ ДИЗЕРИНГОМ (ЧИСТЫЙ ЦЕНТР)
    // =========================================================================
    Canvas {
        id: vignetteCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        opacity: ornaments.vignetteStrength
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        Connections {
            target: ornaments
            function onPxChanged(): void { vignetteCanvas.requestPaint(); }
        }

        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            ctx.imageSmoothingEnabled = false;
            ctx.clearRect(0, 0, width, height);

            const p = ornaments.px * 2;
            const cols = Math.ceil(width / p);
            const rows = Math.ceil(height / p);

            function hBand(y0, h, col) {
                if (h <= 0) return;
                ctx.fillStyle = col;
                ctx.fillRect(0, y0 * p, width, h * p);
            }

            function hDither(yRow, bandRows, col) {
                ctx.fillStyle = col;
                for (let r = 0; r < bandRows; r++) {
                    const gy = yRow + r;
                    for (let gx = (r % 2); gx < cols; gx += 2) {
                        ctx.fillRect(gx * p, gy * p, p, p);
                    }
                }
            }

            // Верхняя ступенчатая тень под пиксельным баннером
            const topH = Math.max(12, Math.floor(rows * 0.24));
            const t1 = Math.floor(topH * 0.28);
            const t2 = Math.floor(topH * 0.26);
            const t3 = Math.floor(topH * 0.24);
            hBand(0, t1, "rgba(8, 7, 13, 0.80)");
            hBand(t1, t2, "rgba(38, 11, 18, 0.54)");
            hBand(t1 + t2, t3, "rgba(24, 10, 16, 0.28)");
            hDither(t1 + t2 + t3, 2, "rgba(13, 12, 18, 0.24)");

            // Нижний горизонт под веером карт и астролябией
            const botH = Math.max(18, Math.floor(rows * 0.44));
            const botStart = rows - botH;
            const b1 = Math.floor(botH * 0.24);
            const b2 = Math.floor(botH * 0.26);
            const b3 = Math.floor(botH * 0.26);
            const b4 = botH - b1 - b2 - b3;
            hDither(botStart - 2, 2, "rgba(13, 12, 18, 0.22)");
            hBand(botStart, b1, "rgba(24, 10, 16, 0.28)");
            hBand(botStart + b1, b2, "rgba(59, 15, 24, 0.52)");
            hBand(botStart + b1 + b2, b3, "rgba(30, 10, 17, 0.78)");
            hBand(botStart + b1 + b2 + b3, b4, "rgba(8, 7, 13, 0.94)");

            // Узкие боковые затемняющие кромки, чтобы рамка читалась на светлых обоях
            const sideW = Math.max(6, Math.floor(cols * 0.055));
            ctx.fillStyle = "rgba(8, 7, 13, 0.62)";
            ctx.fillRect(0, 0, Math.floor(sideW * 0.45) * p, height);
            ctx.fillRect(width - Math.floor(sideW * 0.45) * p, 0, Math.floor(sideW * 0.45) * p, height);

            ctx.fillStyle = "rgba(38, 11, 18, 0.30)";
            ctx.fillRect(Math.floor(sideW * 0.45) * p, 0, Math.ceil(sideW * 0.55) * p, height);
            ctx.fillRect(width - sideW * p, 0, Math.ceil(sideW * 0.55) * p, height);
        }
    }

    // =========================================================================
    // 2. 16-BIT ПИКСЕЛЬНАЯ ЛАТУННАЯ АСТРОЛЯБИЯ И РОЗА ВЕТРОВ
    // =========================================================================
    Item {
        id: wheelHolder
        readonly property int rawDiam: Math.round(Math.min(ornaments.width * 0.36, ornaments.height * 0.64))
        readonly property int wheelDiam: Math.max(ornaments.wheelPx * 40, Math.floor(rawDiam / (ornaments.wheelPx * 2)) * (ornaments.wheelPx * 2))
        width: wheelDiam
        height: wheelDiam
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.bottom
        anchors.verticalCenterOffset: Math.round(wheelDiam * 0.18)
        opacity: 0.92
        visible: !ornaments.perfMode

        Canvas {
            id: astrolabeCanvas
            anchors.fill: parent
            rotation: ornaments.astrolabeAngle
            transformOrigin: Item.Center
            renderStrategy: Canvas.Cooperative
            layer.enabled: astrolabeSpinAnim.running
            layer.smooth: false
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            Connections {
                target: ornaments
                function onWheelPxChanged(): void { astrolabeCanvas.requestPaint(); }
            }

            onPaint: {
                if (width <= 0 || height <= 0) return;
                const ctx = getContext("2d");
                ctx.imageSmoothingEnabled = false;
                ctx.clearRect(0, 0, width, height);

                const p = ornaments.wheelPx;
                const grid = Math.floor(width / p);
                const half = Math.floor(grid / 2);
                const rOuter = Math.max(20, Math.floor(half * 0.96));
                const rBevel = Math.floor(rOuter * 0.94);
                const rZodOuter = Math.floor(rOuter * 0.89);
                const rZodInner = Math.floor(rOuter * 0.74);
                const rSkyRing = Math.floor(rOuter * 0.69);
                const rMidRing = Math.floor(rOuter * 0.50);
                const rInnerRing = Math.floor(rOuter * 0.28);

                function dot(gx, gy, col) {
                    ctx.fillStyle = col;
                    ctx.fillRect(gx * p, gy * p, p, p);
                }

                function fillDisc(r, col) {
                    ctx.fillStyle = col;
                    const r2 = r * r;
                    for (let dy = -r; dy <= r; dy++) {
                        const dx = Math.floor(Math.sqrt(Math.max(0, r2 - dy * dy)));
                        ctx.fillRect((half - dx) * p, (half + dy) * p, (dx * 2 + 1) * p, p);
                    }
                }

                function strokeCircle(r, col) {
                    ctx.fillStyle = col;
                    let x = r;
                    let y = 0;
                    let err = 1 - x;
                    while (x >= y) {
                        ctx.fillRect((half + x) * p, (half + y) * p, p, p);
                        ctx.fillRect((half + y) * p, (half + x) * p, p, p);
                        ctx.fillRect((half - y) * p, (half + x) * p, p, p);
                        ctx.fillRect((half - x) * p, (half + y) * p, p, p);
                        ctx.fillRect((half - x) * p, (half - y) * p, p, p);
                        ctx.fillRect((half - y) * p, (half - x) * p, p, p);
                        ctx.fillRect((half + y) * p, (half - x) * p, p, p);
                        ctx.fillRect((half + x) * p, (half - y) * p, p, p);
                        y++;
                        if (err < 0) {
                            err += 2 * y + 1;
                        } else {
                            x--;
                            err += 2 * (y - x + 1);
                        }
                    }
                }

                function drawLine(x0, y0, x1, y1, col, dashStep) {
                    ctx.fillStyle = col;
                    let dx = Math.abs(x1 - x0);
                    let dy = Math.abs(y1 - y0);
                    let sx = x0 < x1 ? 1 : -1;
                    let sy = y0 < y1 ? 1 : -1;
                    let err = dx - dy;
                    let step = 0;
                    while (true) {
                        if (!dashStep || (step % dashStep === 0)) {
                            ctx.fillRect(x0 * p, y0 * p, p, p);
                        }
                        if (x0 === x1 && y0 === y1) break;
                        const e2 = err * 2;
                        if (e2 > -dy) { err -= dy; x0 += sx; }
                        if (e2 < dx)  { err += dx; y0 += sy; }
                        step++;
                    }
                }

                function fillTriangle(ax, ay, bx, by, cx, cy, col) {
                    ctx.fillStyle = col;
                    let pts = [
                        { x: Math.round(ax), y: Math.round(ay) },
                        { x: Math.round(bx), y: Math.round(by) },
                        { x: Math.round(cx), y: Math.round(cy) }
                    ];
                    pts.sort((u, v) => u.y - v.y);
                    const p0 = pts[0], p1 = pts[1], p2 = pts[2];
                    if (p0.y === p2.y) return;

                    function interpX(u, v, y) {
                        if (v.y === u.y) return u.x;
                        return u.x + (v.x - u.x) * ((y - u.y) / (v.y - u.y));
                    }

                    for (let y = p0.y; y <= p2.y; y++) {
                        const xLong = interpX(p0, p2, y);
                        const xShort = (y < p1.y) ? interpX(p0, p1, y) : interpX(p1, p2, y);
                        const xMin = Math.round(Math.min(xLong, xShort));
                        const xMax = Math.round(Math.max(xLong, xShort));
                        ctx.fillRect(xMin * p, y * p, (xMax - xMin + 1) * p, p);
                    }
                }

                // 2.1. Внешний латунный корпус с пиксельной обводкой
                fillDisc(rOuter, "#0d0c12");
                fillDisc(rOuter - 1, "#8f7222");
                fillDisc(rOuter - 2, "#d4af37");
                strokeCircle(rBevel, "#f6df8f");

                // 2.2. Винно-бордовый пояс зодиака
                fillDisc(rZodOuter, "#3b0f18");
                strokeCircle(rZodOuter, "#f4dc86");
                strokeCircle(rZodOuter - 1, "#240a11");

                // 2.3. Внутренняя обсидиановая звёздная чаша
                fillDisc(rZodInner, "#0d0c12");
                fillDisc(Math.floor(rZodInner * 0.56), "#1a0d15");
                fillDisc(rInnerRing, "#2a0e17");

                strokeCircle(rZodInner, "#d4af37");
                strokeCircle(rSkyRing, "rgba(212, 175, 55, 0.50)");
                strokeCircle(rMidRing, "rgba(183, 143, 44, 0.30)");
                strokeCircle(rInnerRing, "#d4af37");

                // 2.4. Градуировка шкалы (72 пиксельных деления)
                for (let a = 0; a < 72; a++) {
                    const ang = (a * 5) * Math.PI / 180;
                    const isSector = (a % 6 === 0);
                    const isMid = (a % 3 === 0);
                    const rA = rBevel - 1;
                    const rB = isSector ? rZodInner : (isMid ? rZodOuter : rOuter - 4);
                    drawLine(
                        half + Math.round(Math.cos(ang) * rA),
                        half + Math.round(Math.sin(ang) * rA),
                        half + Math.round(Math.cos(ang) * rB),
                        half + Math.round(Math.sin(ang) * rB),
                        isSector ? "#f4dc86" : "rgba(212, 175, 55, 0.45)",
                        0
                    );
                }

                // 2.5. 12 пиксельных рунических символов 5x5 в поясе зодиака
                const runes = [
                    ["#...#", ".#.#.", "..#..", "..#..", "..#.."],
                    [".###.", "#...#", ".###.", "#...#", ".###."],
                    ["#####", "..#..", "..#..", "..#..", "#####"],
                    [".###.", "#....", ".###.", "....#", ".###."],
                    ["..#..", ".#.#.", "#...#", ".#.#.", "..#.."],
                    ["#...#", "##.##", "#.#.#", "#...#", "#...#"],
                    ["..#..", ".###.", "#####", ".....", "#####"],
                    ["#..##", "#.#..", "###..", "#.#..", "#..##"],
                    ["..###", "...##", "..#.#", ".#...", "#...."],
                    ["#####", "...#.", "..#..", ".#...", "#####"],
                    [".#.#.", "#.#.#", ".....", ".#.#.", "#.#.#"],
                    ["#...#", ".#.#.", "#####", ".#.#.", "#...#"]
                ];
                const rRune = Math.round((rZodOuter + rZodInner) * 0.5);
                for (let g = 0; g < 12; g++) {
                    const ang = ((g * 30) + 15) * Math.PI / 180;
                    const rcx = half + Math.round(Math.cos(ang) * rRune) - 2;
                    const rcy = half + Math.round(Math.sin(ang) * rRune) - 2;
                    const pat = runes[g];
                    for (let ry = 0; ry < 5; ry++) {
                        for (let rx = 0; rx < 5; rx++) {
                            if (pat[ry][rx] === "#") dot(rcx + rx, rcy + ry, "#f4dc86");
                        }
                    }
                }

                // 2.6. Небесные меридианы и пиксельные звёзды внутри чаши
                for (let m = 0; m < 12; m++) {
                    const ang = (m * 30) * Math.PI / 180;
                    drawLine(
                        half + Math.round(Math.cos(ang) * rInnerRing),
                        half + Math.round(Math.sin(ang) * rInnerRing),
                        half + Math.round(Math.cos(ang) * rSkyRing),
                        half + Math.round(Math.sin(ang) * rSkyRing),
                        "rgba(212, 175, 55, 0.25)",
                        2
                    );
                }

                const stars = [];
                for (let k = 0; k < 18; k++) {
                    const ang = (k * 20 + ((k * 7) % 9) - 4) * Math.PI / 180;
                    const rr = rInnerRing + Math.round((rSkyRing - rInnerRing) * (0.20 + ((k * 13) % 8) * 0.095));
                    stars.push([half + Math.round(Math.cos(ang) * rr), half + Math.round(Math.sin(ang) * rr), k % 3 === 0]);
                }
                for (let k = 0; k < stars.length; k++) {
                    if (k % 3 !== 2) {
                        const a = stars[k];
                        const b = stars[(k + 1) % stars.length];
                        drawLine(a[0], a[1], b[0], b[1], "rgba(244, 220, 134, 0.26)", 2);
                    }
                }
                for (let k = 0; k < stars.length; k++) {
                    const st = stars[k];
                    if (st[2]) {
                        dot(st[0] - 1, st[1], "#b78f2c");
                        dot(st[0] + 1, st[1], "#b78f2c");
                        dot(st[0], st[1] - 1, "#b78f2c");
                        dot(st[0], st[1] + 1, "#b78f2c");
                    }
                    dot(st[0], st[1], "#f5ebd6");
                }

                // 2.7. 8-лучевая пиксельная роза ветров (светлая + теневая грань)
                function drawStarRay(ang, len, halfBase) {
                    const tipX = half + Math.cos(ang) * len;
                    const tipY = half + Math.sin(ang) * len;
                    const leftX = half + Math.cos(ang - Math.PI * 0.5) * halfBase;
                    const leftY = half + Math.sin(ang - Math.PI * 0.5) * halfBase;
                    const rightX = half + Math.cos(ang + Math.PI * 0.5) * halfBase;
                    const rightY = half + Math.sin(ang + Math.PI * 0.5) * halfBase;

                    fillTriangle(half, half, leftX, leftY, tipX, tipY, "#f6df8f");
                    fillTriangle(half, half, rightX, rightY, tipX, tipY, "#8f7222");
                    drawLine(Math.round(leftX), Math.round(leftY), Math.round(tipX), Math.round(tipY), "#4c3910", 0);
                    drawLine(Math.round(rightX), Math.round(rightY), Math.round(tipX), Math.round(tipY), "#4c3910", 0);
                }

                for (let d = 0; d < 4; d++) {
                    drawStarRay((d * 90 + 45) * Math.PI / 180, rSkyRing * 0.62, Math.max(3, rInnerRing * 0.24));
                }
                for (let c = 0; c < 4; c++) {
                    drawStarRay((c * 90) * Math.PI / 180, rSkyRing * 0.94, Math.max(4, rInnerRing * 0.34));
                }

                // Центральный пиксельный медальон оси с рубином
                const hubR = Math.max(4, Math.round(rInnerRing * 0.26));
                fillDisc(hubR + 1, "#2a1a12");
                fillDisc(hubR, "#d4af37");
                fillDisc(Math.max(2, Math.round(hubR * 0.55)), "#7d1c2e");
                dot(half - 1, half - 1, "#f8b4c0");
            }
        }
    }

    // =========================================================================
    // 3. 16-BIT ДВОЙНАЯ РАМКА, УГЛОВЫЕ ОРНАМЕНТЫ, ЗАСТЁЖКИ И СОЗВЕЗДИЯ
    // =========================================================================
    Canvas {
        id: frameCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        Connections {
            target: ornaments
            function onPxChanged(): void { frameCanvas.requestPaint(); }
        }

        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            ctx.imageSmoothingEnabled = false;
            ctx.clearRect(0, 0, width, height);

            const p = ornaments.px;
            const cols = Math.floor(width / p);
            const rows = Math.floor(height / p);
            const m1 = 6;
            const m2 = 10;

            function rect(gx, gy, gw, gh, col) {
                if (gw <= 0 || gh <= 0) return;
                ctx.fillStyle = col;
                ctx.fillRect(gx * p, gy * p, gw * p, gh * p);
            }

            function drawPixelLine(x0, y0, x1, y1, col, dashStep) {
                ctx.fillStyle = col;
                let dx = Math.abs(x1 - x0);
                let dy = Math.abs(y1 - y0);
                let sx = x0 < x1 ? 1 : -1;
                let sy = y0 < y1 ? 1 : -1;
                let err = dx - dy;
                let step = 0;
                while (true) {
                    if (!dashStep || (step % dashStep === 0)) {
                        ctx.fillRect(x0 * p, y0 * p, p, p);
                    }
                    if (x0 === x1 && y0 === y1) break;
                    const e2 = err * 2;
                    if (e2 > -dy) { err -= dy; x0 += sx; }
                    if (e2 < dx)  { err += dx; y0 += sy; }
                    step++;
                }
            }

            function drawPixelDiamond(cx, cy, r, fillCol, hiCol, borderCol) {
                for (let dy = -r; dy <= r; dy++) {
                    const span = r - Math.abs(dy);
                    for (let dx = -span; dx <= span; dx++) {
                        const isEdge = Math.abs(dx) === span;
                        let col = fillCol;
                        if (isEdge) col = borderCol;
                        else if (dx <= 0 && dy < 0 && hiCol) col = hiCol;
                        rect(cx + dx, cy + dy, 1, 1, col);
                    }
                }
            }

            // 3.1. Двойная 16-bit рамка по периметру с тёмной контрастной подложкой
            const w1 = cols - m1 * 2;
            const h1 = rows - m1 * 2;
            // Обсидиановая подложка под внешней золотой линией
            rect(m1 - 1, m1 - 1, w1 + 2, 3, "rgba(8, 7, 13, 0.85)");
            rect(m1 - 1, rows - m1 - 2, w1 + 2, 3, "rgba(8, 7, 13, 0.85)");
            rect(m1 - 1, m1 - 1, 3, h1 + 2, "rgba(8, 7, 13, 0.85)");
            rect(cols - m1 - 2, m1 - 1, 3, h1 + 2, "rgba(8, 7, 13, 0.85)");

            // Основная золотая линия рамки
            rect(m1, m1, w1, 1, "#d4af37");
            rect(m1 + 24, m1, Math.max(0, w1 - 48), 1, "#f4dc86");
            rect(m1, rows - m1 - 1, w1, 1, "#b78f2c");
            rect(m1, m1, 1, h1, "#d4af37");
            rect(cols - m1 - 1, m1, 1, h1, "#b78f2c");

            // Внутренняя тонкая бронзовая рамка
            const w2 = cols - m2 * 2;
            const h2 = rows - m2 * 2;
            rect(m2, m2, w2, 1, "rgba(183, 143, 44, 0.62)");
            rect(m2, rows - m2 - 1, w2, 1, "rgba(183, 143, 44, 0.62)");
            rect(m2, m2, 1, h2, "rgba(183, 143, 44, 0.62)");
            rect(cols - m2 - 1, m2, 1, h2, "rgba(183, 143, 44, 0.62)");

            // 3.2. Четыре симметричных 16-bit угловых орнамента с рубином
            function drawCorner(sx, sy, ox, oy) {
                function cDot(dx, dy, col) {
                    rect(ox + dx * sx, oy + dy * sy, 1, 1, col);
                }

                // Спрайт 16x16 золотой филиграни в углу
                const pat = [
                    "OOOOOOOOOOOOOOOO",
                    "OddddddddddddG..",
                    "OdGGGOOGGGGG.G..",
                    "OdG..R..G....G..",
                    "OdG.RRR.G.GG.O..",
                    "OdG..R..G.G..G..",
                    "OdGGGGGGG....G..",
                    "OdO...G..OO.....",
                    "OdO...G..O.G....",
                    "OdG.......GG....",
                    "OdG..GG.........",
                    "OdG..G..........",
                    "OdG.............",
                    "OGGGGG..........",
                    "O...............",
                    "O..............."
                ];
                const mapCol = {
                    "O": "#f6df8f",
                    "G": "#d4af37",
                    "d": "#1a1109",
                    "R": "#a8293e"
                };

                for (let r = 0; r < pat.length; r++) {
                    for (let c = 0; c < pat[r].length; c++) {
                        const ch = pat[r][c];
                        if (ch === ".") continue;
                        cDot(c, r, mapCol[ch]);
                    }
                }

                // Продолжение ступенчатых усов вдоль краёв
                for (let i = 16; i < 36; i++) {
                    cDot(i, 0, (i % 4 === 0) ? "#f6df8f" : "#d4af37");
                    cDot(0, i, (i % 4 === 0) ? "#f6df8f" : "#d4af37");
                    if (i % 6 === 2) {
                        cDot(i, 2, "#8f7222");
                        cDot(2, i, "#8f7222");
                    }
                }
                cDot(36, 1, "#f6df8f");
                cDot(1, 36, "#f6df8f");
            }

            drawCorner(1, 1, m1, m1);
            drawCorner(-1, 1, cols - m1 - 1, m1);
            drawCorner(1, -1, m1, rows - m1 - 1);
            drawCorner(-1, -1, cols - m1 - 1, rows - m1 - 1);

            // 3.3. Боковые пиксельные ромб-застёжки по вертикальному центру
            function drawSideClasp(edgeX, midY, dir) {
                for (let sign = -1; sign <= 1; sign += 2) {
                    rect(edgeX + dir * 1, midY + sign * 7, 2, 1, "#d4af37");
                    rect(edgeX + dir * 3, midY + sign * 9, 1, 4, "#f4dc86");
                    rect(edgeX + dir * 2, midY + sign * 13, 1, 3, "#d4af37");
                    rect(edgeX + dir * 1, midY + sign * 16, 1, 2, "#8f7222");
                }
                drawPixelDiamond(edgeX, midY, 5, "#0d0c12", "#1a1118", "#d4af37");
                drawPixelDiamond(edgeX, midY, 3, "#7d1c2e", "#c8465d", "#f6df8f");
            }

            const midRow = Math.floor(rows / 2);
            drawSideClasp(m1, midRow, 1);
            drawSideClasp(cols - m1 - 1, midRow, -1);

            // 3.4. Нижние ступенчатые крылья вокруг основания астролябии
            if (!ornaments.perfMode) {
                const wheelCols = Math.floor(wheelHolder.wheelDiam / p);
                const halfCols = Math.floor(cols / 2);
                const baseRow = rows - m1 - 1;
                for (let dir = -1; dir <= 1; dir += 2) {
                    const startX = halfCols + dir * Math.round(wheelCols * 0.46);
                    for (let i = 0; i < 26; i++) {
                        const gx = startX + dir * i;
                        const lift = (i < 10) ? Math.floor(i * 0.6) : Math.max(0, 6 - Math.floor((i - 10) * 0.4));
                        rect(gx, baseRow - 3 - lift, 1, 1, (i % 3 === 0) ? "#f6df8f" : "#d4af37");
                        rect(gx, baseRow - 2 - lift, 1, 1, "#4c3910");
                    }
                    drawPixelDiamond(startX + dir * 10, baseRow - 9, 2, "#7d1c2e", "#f8b4c0", "#f6df8f");
                    rect(startX + dir * 27, baseRow - 3, 2, 2, "#f6df8f");
                }
            }

            // 3.5. Пиксельные созвездия и золотая пыль в верхних углах
            function drawPixelStar(gx, gy, size) {
                if (size >= 2) {
                    rect(gx - 2, gy, 5, 1, "rgba(212, 175, 55, 0.55)");
                    rect(gx, gy - 2, 1, 5, "rgba(212, 175, 55, 0.55)");
                    rect(gx - 1, gy, 3, 1, "#f4dc86");
                    rect(gx, gy - 1, 1, 3, "#f4dc86");
                    rect(gx, gy, 1, 1, "#f5ebd6");
                } else {
                    rect(gx, gy, 1, 1, "#f4dc86");
                }
            }

            function drawConstellation(pts, edges, baseX, baseY) {
                for (let i = 0; i < edges.length; i++) {
                    const a = pts[edges[i][0]];
                    const b = pts[edges[i][1]];
                    drawPixelLine(baseX + a[0], baseY + a[1], baseX + b[0], baseY + b[1], "rgba(212, 175, 55, 0.36)", 2);
                }
                for (let i = 0; i < pts.length; i++) {
                    drawPixelStar(baseX + pts[i][0], baseY + pts[i][1], pts[i][2]);
                }
            }

            if (!ornaments.perfMode) {
                const leftPts = [
                    [10, 22, 2], [36, 12, 1], [60, 28, 2],
                    [32, 52, 1], [78, 44, 2], [96, 18, 1], [18, 72, 1]
                ];
                const leftEdges = [[0, 1], [1, 2], [2, 3], [3, 0], [2, 4], [2, 5], [3, 6]];
                drawConstellation(leftPts, leftEdges, m2 + 12, m2 + 12);

                const rightPts = [
                    [84, 16, 2], [60, 30, 1], [36, 18, 1],
                    [72, 56, 2], [46, 66, 1], [20, 44, 2], [92, 74, 1]
                ];
                const rightEdges = [[0, 1], [1, 2], [1, 3], [3, 4], [1, 5], [3, 6], [4, 5]];
                drawConstellation(rightPts, rightEdges, cols - m2 - 110, m2 + 10);

                // Пиксельные искры в тёмных углах
                const dust = [
                    [0.06, 0.14], [0.11, 0.21], [0.04, 0.27],
                    [0.94, 0.13], [0.89, 0.20], [0.95, 0.28],
                    [0.08, 0.83], [0.13, 0.88], [0.06, 0.78]
                ];
                for (let i = 0; i < dust.length; i++) {
                    rect(Math.round(cols * dust[i][0]), Math.round(rows * dust[i][1]), 1, 1, "rgba(246, 223, 143, 0.65)");
                }
            }
        }
    }
}