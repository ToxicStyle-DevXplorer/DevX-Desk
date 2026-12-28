pragma ComponentBehavior: Bound

import QtQuick



Item {

    id: bannerRoot



    required property int mainTab

    required property bool allowAnims

    property real windSpeedFactor: 1.0

    signal tabSelected(int idx)



    // Единый квадратный пиксель (1:1) под любую ширину окна (включая Fullscreen / Ultrawide)

    readonly property int gridH: 96

    readonly property real pixelSize: Math.max(1.0, height / gridH)

    readonly property int gridW: Math.max(360, Math.ceil(width / pixelSize))



    // Общие координаты трёх мельниц (используются и в Canvas, и в вращающихся лопастях)

    readonly property int millLeftX:   Math.round(gridW * 0.18)

    readonly property int millCenterX: Math.round(gridW * 0.50)

    readonly property int millRightX:  Math.round(gridW * 0.80)



    readonly property var tabs: [

        { idx: 0, title: "NETWORK",   kind: "net" },

        { idx: 1, title: "BLUETOOTH", kind: "bt"  },

        { idx: 2, title: "VPN HUB",   kind: "vpn" }

    ]



    clip: true



    // 128-битный панорамный пиксельный пейзаж с квадратными пикселями (1:1)

    Canvas {

        id: sceneCanvas

        anchors.fill: parent

        antialiasing: false

        smooth: false

        Component.onCompleted: requestPaint()

        onWidthChanged: requestPaint()

        onHeightChanged: requestPaint()



        onPaint: {

            if (width <= 0 || height <= 0) return;

            const ctx = getContext("2d");

            const GH = bannerRoot.gridH;

            const ps = bannerRoot.pixelSize;

            const GW = bannerRoot.gridW;



            ctx.clearRect(0, 0, width, height);



            // Квадратный пиксель (sx === sy === ps) без субпиксельных щелей

            function px(gx, gy, gw, gh, col) {

                const x0 = Math.floor(gx * ps);

                const y0 = Math.floor(gy * ps);

                const x1 = Math.ceil((gx + gw) * ps);

                const y1 = Math.ceil((gy + gh) * ps);

                if (x1 <= x0 || y1 <= y0) return;

                ctx.fillStyle = col;

                ctx.fillRect(x0, y0, x1 - x0, y1 - y0);

            }



            // 4x4 Bayer-матрица для чистого 128-битного дизеринга

            const bayer4 = [

                 0,  8,  2, 10,

                12,  4, 14,  6,

                 3, 11,  1,  9,

                15,  7, 13,  5

            ];



            function ditherBand(yStart, h, colA, colB) {

                px(0, yStart, GW, h, colA);

                for (let row = 0; row < h; row++) {

                    const thr = Math.floor(((row + 1) / (h + 1)) * 16);

                    const gy = yStart + row;

                    for (let gx = 0; gx < GW; gx++) {

                        if (bayer4[(gy & 3) * 4 + (gx & 3)] < thr) {

                            px(gx, gy, 1, 1, colB);

                        }

                    }

                }

            }



            function drawCloud(cx, cy, puffs) {

                // Нижняя тёплая тень облака

                for (let i = 0; i < puffs.length; i++) {

                    const p = puffs[i];

                    px(cx + p[0], cy + p[1] + 1, p[2], p[3], "#EFC886");

                }

                // Средний кремовый слой

                for (let i = 0; i < puffs.length; i++) {

                    const p = puffs[i];

                    px(cx + p[0], cy + p[1], p[2], p[3] - 1, "#FBE8BA");

                }

                // Верхний светлый блик (свет сверху-слева)

                for (let i = 0; i < puffs.length; i++) {

                    const p = puffs[i];

                    if (p[2] > 3 && p[3] > 2) {

                        px(cx + p[0] + 1, cy + p[1], p[2] - 2, Math.max(1, p[3] - 3), "#FFFBE8");

                    }

                }

            }



            function drawShrub(cx, baseY, r, pal) {

                const blobs = [

                    [-r, -Math.round(r * 0.65), Math.round(r * 0.72)],

                    [ r, -Math.round(r * 0.58), Math.round(r * 0.68)],

                    [ 0, -Math.round(r * 0.92), Math.round(r * 0.85)]

                ];

                // Тёмный контур

                for (let i = 0; i < blobs.length; i++) {

                    const b = blobs[i];

                    const rr = b[2] + 1;

                    for (let dy = -rr; dy <= rr; dy++) {

                        const gy = baseY + b[1] + dy;

                        if (gy > baseY) continue;

                        const span = Math.floor(Math.sqrt(Math.max(0, rr * rr - dy * dy)));

                        px(cx + b[0] - span, gy, span * 2 + 1, 1, "#3A200E");

                    }

                }

                // Заливка с направленным светом сверху-слева

                for (let i = 0; i < blobs.length; i++) {

                    const b = blobs[i];

                    const rr = b[2];

                    for (let dy = -rr; dy <= rr; dy++) {

                        const gy = baseY + b[1] + dy;

                        if (gy > baseY) continue;

                        const span = Math.floor(Math.sqrt(Math.max(0, rr * rr - dy * dy)));

                        for (let dx = -span; dx <= span; dx++) {

                            const gx = cx + b[0] + dx;

                            const lit = (-dx - dy * 1.15) / (rr * 1.4);

                            const d = ((gx + gy) & 1) ? 0.12 : -0.12;

                            let c = pal[1];

                            if (lit + d > 0.42) c = pal[0];

                            else if (lit + d < -0.30) c = pal[3];

                            else if (lit + d < -0.05) c = pal[2];

                            px(gx, gy, 1, 1, c);

                        }

                    }

                }

            }



            function drawRock(x, y, rw, rh) {

                for (let dy = 0; dy < rh; dy++) {

                    const t = dy / Math.max(1, rh - 1);

                    const insetL = Math.round(Math.max(0, (0.55 - t) * rw * 0.45));

                    const insetR = Math.round(Math.max(0, (0.35 - t) * rw * 0.35));

                    const x0 = x + insetL;

                    const w = Math.max(2, rw - insetL - insetR);

                    px(x0 - 1, y + dy, w + 2, 1, "#36271C");

                    for (let dx = 0; dx < w; dx++) {

                        let col = "#878175";

                        if (dy <= 1 || (dx < w * 0.45 && dy < rh * 0.45)) col = "#ADA79B";

                        else if (dy >= rh - 2 || dx > w * 0.72) col = "#5E584E";

                        px(x0 + dx, y + dy, 1, 1, col);

                    }

                }

                px(x - 1, y + rh, rw + 2, 1, "#36271C");

                px(x + 2, y + rh + 1, rw + 1, 1, "rgba(58, 34, 16, 0.35)");

            }



            function drawHaystack(cx, baseY) {

                // Тень от стога

                px(cx - 4, baseY + 1, 12, 1, "rgba(58, 34, 16, 0.28)");

                for (let dy = 0; dy < 7; dy++) {

                    const w = dy < 2 ? 10 : (dy < 4 ? 8 : (dy < 6 ? 6 : 4));

                    const x0 = cx - Math.floor(w / 2);

                    const gy = baseY - dy;

                    px(x0 - 1, gy, w + 2, 1, "#4A2E14");

                    for (let dx = 0; dx < w; dx++) {

                        let col = "#D8A644";

                        if (dx < w * 0.35) col = "#F0C968";

                        else if (dx > w * 0.68) col = "#A97626";

                        if (((dx + dy) & 1) === 0 && dy > 0 && dy < 5) col = "#C48F34";

                        px(x0 + dx, gy, 1, 1, col);

                    }

                }

                px(cx - 2, baseY - 7, 4, 1, "#4A2E14");

            }



            function drawAutumnTree(cx, baseY, sc) {

                const s = sc || 1.0;

                const trunkH = Math.round(13 * s);

                const trunkW = Math.max(4, Math.round(6 * s));

                const halfT = Math.floor(trunkW / 2);



                // Тень на траве (вниз-вправо)

                px(cx - Math.round(5 * s), baseY + 1, Math.round(19 * s), 2, "rgba(58, 34, 16, 0.28)");

                px(cx - Math.round(2 * s), baseY + 3, Math.round(15 * s), 1, "rgba(58, 34, 16, 0.20)");



                // Ствол и корни

                px(cx - halfT - 1, baseY - 1, trunkW + 2, 2, "#351D0E");

                px(cx - halfT, baseY - trunkH, trunkW, trunkH, "#351D0E");

                px(cx - halfT + 1, baseY - trunkH + 1, Math.max(1, Math.floor((trunkW - 2) / 2)), trunkH - 1, "#875730");

                px(cx, baseY - trunkH + 1, 1, trunkH - 1, "#6B4020");

                px(cx + Math.max(1, halfT - 2), baseY - trunkH + 1, 1, trunkH - 1, "#4F2D15");

                // Ветви

                px(cx - Math.round(5 * s), baseY - trunkH, Math.round(3 * s), 2, "#4F2D15");

                px(cx + Math.round(2 * s), baseY - trunkH - 1, Math.round(3 * s), 2, "#4F2D15");



                // Многослойная осенняя крона (кластеры листьев)

                const rawClusters = [

                    [-7, -18, 6], [ 7, -17, 6],

                    [-5, -24, 6], [ 5, -23, 6],

                    [ 0, -27, 7], [ 0, -19, 7]

                ];

                const leafPal = ["#F7BD50", "#EC8F31", "#D15E22", "#A43A1B", "#732413"];



                // Внешний тёмный пиксельный контур кроны

                for (let i = 0; i < rawClusters.length; i++) {

                    const ox = Math.round(rawClusters[i][0] * s);

                    const oy = Math.round(rawClusters[i][1] * s);

                    const rr = Math.max(3, Math.round(rawClusters[i][2] * s)) + 1;

                    for (let dy = -rr; dy <= rr; dy++) {

                        const span = Math.floor(Math.sqrt(Math.max(0, rr * rr - dy * dy)));

                        px(cx + ox - span, baseY + oy + dy, span * 2 + 1, 1, "#3A1E0E");

                    }

                }

                // Листва с объёмным светом сверху-слева и пиксельной текстурой

                for (let i = 0; i < rawClusters.length; i++) {

                    const ox = Math.round(rawClusters[i][0] * s);

                    const oy = Math.round(rawClusters[i][1] * s);

                    const rr = Math.max(3, Math.round(rawClusters[i][2] * s));

                    for (let dy = -rr; dy <= rr; dy++) {

                        const span = Math.floor(Math.sqrt(Math.max(0, rr * rr - dy * dy)));

                        for (let dx = -span; dx <= span; dx++) {

                            const gx = cx + ox + dx;

                            const gy = baseY + oy + dy;

                            const globalLit = (-(ox + dx) * 0.55 - (oy + Math.round(21 * s) + dy) * 0.95) / (13.0 * s);

                            const localLit  = (-dx - dy) / (rr * 1.6);

                            const grain = (((gx * 7 + gy * 13) & 3) - 1.5) * 0.12;

                            const v = globalLit * 0.65 + localLit * 0.35 + grain;

                            let col = leafPal[2];

                            if (v > 0.58) col = leafPal[0];

                            else if (v > 0.22) col = leafPal[1];

                            else if (v < -0.34) col = leafPal[4];

                            else if (v < -0.08) col = leafPal[3];

                            px(gx, gy, 1, 1, col);

                        }

                    }

                }

            }



            function drawFence(x0, x1, baseY) {

                const step = 4;

                px(x0 + 1, baseY + 1, x1 - x0 + 1, 1, "rgba(58, 34, 16, 0.25)");

                px(x0, baseY - 5, x1 - x0 + 2, 1, "#3A200E");

                px(x0, baseY - 4, x1 - x0 + 2, 1, "#8A592E");

                px(x0, baseY - 2, x1 - x0 + 2, 1, "#3A200E");

                px(x0, baseY - 1, x1 - x0 + 2, 1, "#784A24");

                for (let fx = x0; fx <= x1; fx += step) {

                    px(fx - 1, baseY - 7, 3, 8, "#3A200E");

                    px(fx,     baseY - 6, 1, 6, "#966335");

                }

            }



            function drawMill(cx, baseY, sc, isHero) {

                const baseW = Math.round(21 * sc);

                const topW  = Math.round(13 * sc);

                const stoneH = Math.round(7 * sc);

                const wallH  = Math.round(18 * sc);

                const roofH  = Math.round(11 * sc);

                const totalTower = stoneH + wallH;



                // Тень от мельницы вниз-вправо

                px(cx - Math.round(baseW * 0.45), baseY + 1, Math.round(baseW * 1.35), 2, "rgba(58, 34, 16, 0.28)");

                px(cx + 2, baseY + 3, Math.round(baseW * 0.90), 1, "rgba(58, 34, 16, 0.18)");



                if (isHero) {

                    // Левый сарайчик

                    const sx0 = cx - 20;

                    px(sx0 - 1, baseY - 10, 12, 11, "#3A200E");

                    px(sx0,     baseY - 9,  10, 9,  "#E3D4B5");

                    px(sx0 + 7, baseY - 9,  3,  9,  "#C5B18C");

                    for (let ry = 0; ry < 4; ry++) {

                        px(sx0 - 2 + ry, baseY - 10 - ry, 13 - ry, 1, "#3A200E");

                        px(sx0 - 1 + ry, baseY - 9 - ry,  11 - ry, 1, ry < 2 ? "#B54B2B" : "#96391F");

                    }

                    px(sx0 + 3, baseY - 5, 3, 5, "#5A3418");

                    px(sx0 + 4, baseY - 4, 1, 4, "#7B4A24");



                    // Правая пристройка-домик

                    const rx0 = cx + 9;

                    px(rx0,     baseY - 10, 11, 11, "#3A200E");

                    px(rx0 + 1, baseY - 9,  9,  9,  "#EFE3C8");

                    px(rx0 + 7, baseY - 9,  3,  9,  "#CBB794");

                    for (let ry = 0; ry < 4; ry++) {

                        px(rx0 - 1, baseY - 10 - ry, 12 - ry, 1, "#3A200E");

                        px(rx0,     baseY - 9 - ry,  10 - ry, 1, ry % 2 === 0 ? "#BD5230" : "#993B20");

                    }

                    px(rx0 + 4, baseY - 6, 3, 3, "#3A200E");

                    px(rx0 + 5, baseY - 5, 1, 1, "#D8B36A");



                    // Заборы по бокам центральной мельницы

                    drawFence(cx - 32, cx - 21, baseY);

                    drawFence(cx + 20, cx + 34, baseY);

                } else {

                    const bPal = ["#E38530", "#C45B24", "#9E3E1B", "#732712"];

                    drawShrub(cx - Math.round(baseW * 0.56), baseY, Math.round(5 * sc), bPal);

                    drawShrub(cx + Math.round(baseW * 0.56), baseY, Math.round(4.5 * sc), bPal);

                }



                // Башня (каменный фундамент + белёные стены)

                for (let dy = 0; dy < totalTower; dy++) {

                    const t = dy / Math.max(1, totalTower - 1);

                    const w = Math.round(baseW - (baseW - topW) * t);

                    const x0 = cx - Math.floor(w / 2);

                    const gy = baseY - dy;



                    px(x0 - 1, gy, w + 2, 1, "#3A200E");



                    if (dy < stoneH) {

                        for (let dx = 0; dx < w; dx++) {

                            const isShade = dx > w * 0.64;

                            const mortar = ((dy % 2 === 0) && ((dx + (dy >> 1) * 2) % 4 === 0)) || (dy === stoneH - 1);

                            let col = isShade ? "#7B7163" : "#9E9484";

                            if (!isShade && dx < w * 0.35 && ((dx + dy) & 1) === 0) col = "#B7AD9D";

                            if (mortar) col = "#5E5549";

                            px(x0 + dx, gy, 1, 1, col);

                        }

                    } else {

                        for (let dx = 0; dx < w; dx++) {

                            let col = "#EDE2CA";

                            if (dx < w * 0.32) col = "#F7EEDB";

                            else if (dx > w * 0.72) col = "#B8A280";

                            else if (dx > w * 0.56) col = "#D6C5A5";

                            if (((dx * 11 + dy * 7) % 19) === 0) col = "#C4B190";

                            px(x0 + dx, gy, 1, 1, col);

                        }

                    }

                }

                px(cx - Math.floor(baseW / 2) - 1, baseY + 1, baseW + 2, 1, "#3A200E");



                // Коническая черепичная крыша

                const roofBaseY = baseY - totalTower;

                const roofBaseW = topW + Math.round(4 * sc);

                for (let ry = 0; ry < roofH; ry++) {

                    const rt = ry / Math.max(1, roofH - 1);

                    const rw = Math.max(2, Math.round(roofBaseW * (1 - rt * 0.88)));

                    const rx0 = cx - Math.floor(rw / 2);

                    const gy = roofBaseY - ry;

                    px(rx0 - 1, gy, rw + 2, 1, "#3A200E");

                    for (let dx = 0; dx < rw; dx++) {

                        let col = "#B84E2C";

                        if (dx < rw * 0.35) col = "#D4693E";

                        else if (dx > rw * 0.65) col = "#89341D";

                        if (ry % 2 === 0 && ((dx + ry) & 1) === 0) {

                            col = dx > rw * 0.65 ? "#702815" : "#9E3E22";

                        }

                        px(rx0 + dx, gy, 1, 1, col);

                    }

                }

                px(cx - 1, roofBaseY - roofH, 3, 1, "#3A200E");



                // Жёлтый флажок на центральной мельнице

                if (isHero) {

                    const apexY = roofBaseY - roofH;

                    px(cx,     apexY - 5, 1, 5, "#3A200E");

                    px(cx + 1, apexY - 5, 4, 3, "#3A200E");

                    px(cx + 1, apexY - 4, 3, 1, "#F7C948");

                    px(cx + 1, apexY - 3, 2, 1, "#D89A28");

                }



                // Арочная деревянная дверь

                const dw = Math.max(4, Math.round(5 * sc));

                const dh = Math.max(6, Math.round(8 * sc));

                const dx0 = cx - Math.floor(dw / 2);

                px(dx0 - 1, baseY - dh + 1, dw + 2, dh,     "#3A200E");

                px(dx0,     baseY - dh,     dw,     1,      "#3A200E");

                px(dx0,     baseY - dh + 1, dw,     dh - 1, "#6E4220");

                px(dx0,     baseY - dh + 2, 1,      dh - 2, "#8B582E");

                px(dx0 + dw - 1, baseY - dh + 1, 1, dh - 1, "#4C2B14");

                if (dw >= 4) {

                    px(dx0 + Math.floor(dw / 2), baseY - dh + 1, 1, dh - 1, "#4C2B14");

                }



                // Маленькое арочное окошко

                const ww = Math.max(3, Math.round(3.5 * sc));

                const wh = Math.max(4, Math.round(4.5 * sc));

                const wx0 = cx - Math.floor(ww / 2);

                const wy0 = baseY - stoneH - Math.round(wallH * 0.56);

                px(wx0 - 1, wy0,      ww + 2, wh + 1, "#5C4732");

                px(wx0,     wy0 + 1,  ww,     wh - 1, "#2F1B0D");

                px(wx0 + 1, wy0 + 2,  1,      1,      "#D9B468");

                px(wx0 - 1, wy0 + wh, ww + 2, 1,      "#8F7B5E");

            }



            // =================================================================

            // 1. НЕБО С ПИКСЕЛЬНЫМ ДИЗЕРИНГОМ

            // =================================================================

            px(0, 0, GW, 14, "#EEAF5A");

            ditherBand(12, 6, "#EEAF5A", "#F5C270");

            px(0, 18, GW, 10, "#F5C270");

            ditherBand(26, 6, "#F5C270", "#FAD68B");

            px(0, 32, GW, 10, "#FAD68B");

            ditherBand(40, 6, "#FAD68B", "#FCE5A8");

            px(0, 46, GW, 18, "#FCE5A8");



            // =================================================================

            // 2. ПАНОРАМНЫЕ ПИКСЕЛЬНЫЕ ОБЛАКА (равномерно по всей ширине GW)

            // =================================================================

            const cloudShapes = [

                [[0, 6, 44, 4], [7, 3, 28, 4], [14, 0, 14, 4], [27, 2, 11, 4]],

                [[0, 3, 26, 3], [6, 0, 14, 4]],

                [[0, 5, 42, 4], [8, 2, 26, 4], [16, 0, 13, 3]],

                [[0, 6, 48, 4], [8, 3, 30, 4], [17, 0, 14, 4], [31, 3, 12, 4]]

            ];

            const cloudStep = 105;

            const cloudCount = Math.max(4, Math.floor(GW / cloudStep));

            for (let ci = 0; ci < cloudCount; ci++) {

                const cx = Math.round((ci + 0.22) * (GW / cloudCount)) - 12;

                const cy = (ci % 2 === 0) ? (9 + (ci % 3) * 2) : (21 + (ci % 2) * 5);

                drawCloud(cx, cy, cloudShapes[ci % cloudShapes.length]);

            }

            // Низкая дымка на горизонте слева и справа

            drawCloud(-6, 33, [[0, 3, 38, 6], [6, 0, 22, 4]]);

            drawCloud(GW - 48, 29, [[0, 5, 54, 8], [10, 2, 36, 5], [22, 0, 22, 4]]);



            // =================================================================

            // 3. ДАЛЬНИЕ ГОРЫ (без растяжения — частота по реальным пикселям)

            // =================================================================

            for (let gx = 0; gx < GW; gx++) {

                const t = gx / GW;

                const ridge = 47

                    - Math.sin(gx / 88.0 + 0.6) * 6.0

                    - Math.cos(gx / 45.0 - 0.8) * 2.5

                    - Math.exp(-Math.pow((t - 0.62) * 5.2, 2)) * 7.5;

                const hY = Math.round(Math.max(38, Math.min(58, ridge)));

                px(gx, hY, 1, 2, "#D8C094");

                px(gx, hY + 2, 1, GH - hY, "#C8AE82");

            }



            // =================================================================

            // 4. СРЕДНИЕ ОЛИВКОВЫЕ ХОЛМЫ И ДАЛЬНИЕ ОСЕННИЕ РОЩИЦЫ

            // =================================================================

            const farTreePal = ["#D08042", "#B86634", "#9A4F25", "#7C3C1B"];

            drawShrub(10,       65, 8, farTreePal);

            drawShrub(24,       66, 7, farTreePal);

            drawShrub(38,       67, 5, farTreePal);

            drawShrub(GW - 38,  65, 6, farTreePal);

            drawShrub(GW - 22,  64, 8, farTreePal);

            drawShrub(GW - 8,   65, 7, farTreePal);



            // Если баннер панорамный (fullscreen), добавляем дальние рощицы на холмах

            if (GW > 500) {

                drawShrub(Math.round(GW * 0.08), 64, 6, farTreePal);

                drawShrub(Math.round(GW * 0.66), 63, 6, farTreePal);

                drawShrub(Math.round(GW * 0.68), 64, 5, farTreePal);

                drawShrub(Math.round(GW * 0.91), 64, 7, farTreePal);

            }



            for (let gx = 0; gx < GW; gx++) {

                const yMid = Math.round(

                    60

                    - Math.sin(gx / 76.0 - 0.3) * 4.2

                    - Math.cos(gx / 38.0 + 0.7) * 2.4

                );

                px(gx, yMid, 1, 2, "#B3A75E");

                px(gx, yMid + 2, 1, 5, "#9C944E");

                px(gx, yMid + 7, 1, GH - yMid, "#868142");

            }



            // =================================================================

            // 5. ПЕРЕДНИЙ ЗОЛОТИСТЫЙ ЛУГ С ПИКСЕЛЬНОЙ ТРАВОЙ

            // =================================================================

            for (let gx = 0; gx < GW; gx++) {

                const t = gx / GW;

                const yGrass = Math.round(

                    70

                    - Math.sin(gx / 68.0 - 0.8) * 2.4

                    - (t > 0.82 ? (t - 0.82) * 18 : 0)

                );

                px(gx, yGrass, 1, 2, "#DEC066");

                for (let gy = yGrass + 2; gy < GH; gy++) {

                    const depth = (gy - yGrass) / Math.max(1, GH - yGrass);

                    const b = bayer4[(gy & 3) * 4 + (gx & 3)] / 16.0;

                    let col = "#CFA84E";

                    if (depth + b * 0.22 > 0.82) col = "#9A6F2B";

                    else if (depth + b * 0.22 > 0.52) col = "#B28738";

                    else if (depth + b * 0.22 > 0.24) col = "#C49A44";

                    px(gx, gy, 1, 1, col);

                }

            }



            // Пучки травы и опавшие листики пропорционально ширине GW

            const tuftCount = Math.round(GW * 0.22);

            for (let i = 0; i < tuftCount; i++) {

                const gx = (i * 53 + 17) % (GW - 8) + 4;

                const gy = 71 + ((i * 29 + 7) % 21);

                px(gx, gy, 1, 2, "#876022");

                px(gx + 1, gy + 1, 1, 1, "#E5C56B");

                if (i % 7 === 0) {

                    px(gx + 2, gy + 1, 2, 1, "#C95524");

                }

            }



            // =================================================================

            // 6. ЕДИНЫЕ МОЩЁНЫЕ ДОРОЖКИ ОТ ВСЕХ ТРЁХ МЕЛЬНИЦ

            // =================================================================

            function drawRoadSegment(x0, y0, x1, y1, w0, w1, withStones) {

                const steps = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1);

                for (let s = 0; s <= steps; s++) {

                    const t = s / steps;

                    const rx = Math.round(x0 + (x1 - x0) * t);

                    const ry = Math.round(y0 + (y1 - y0) * t);

                    const rw = Math.round(w0 + (w1 - w0) * t);

                    const half = Math.floor(rw / 2);

                    px(rx - half - 1, ry, rw + 2, 2, "#87714E");

                    px(rx - half, ry, rw, 2, "#C8B898");

                    if (withStones && (s % 2 === 0)) {

                        for (let bx = -half + 1; bx < half - 1; bx += 4) {

                            const shift = ((ry >> 1) & 1) * 2;

                            const sxPos = rx + bx + shift;

                            if (sxPos > rx - half && sxPos + 2 < rx + half) {

                                px(sxPos, ry, 3, 2, "#7C694D");

                                px(sxPos, ry, 2, 1, "#E2D7BE");

                                px(sxPos + 1, ry + 1, 1, 1, "#B5A382");

                            }

                        }

                    }

                }

            }



            const mlX = bannerRoot.millLeftX;

            const mcX = bannerRoot.millCenterX;

            const mrX = bannerRoot.millRightX;



            // Боковая дорожка от левой мельницы

            drawRoadSegment(mlX, 76, mlX + 18, 83, 6, 8, false);

            drawRoadSegment(mlX + 18, 83, mlX + 42, 95, 8, 12, true);



            // Боковая дорожка от правой мельницы к центру

            drawRoadSegment(mrX, 75, mrX - 36, 81, 6, 8, false);

            drawRoadSegment(mrX - 36, 81, Math.min(mrX - 70, mcX + 56), 83, 8, 9, false);



            // Главная извилистая мощёная дорога от центральной мельницы

            drawRoadSegment(mcX, 74, mcX + 26, 78, 9, 13, true);

            drawRoadSegment(mcX + 26, 78, mcX + 52, 82, 13, 17, true);

            drawRoadSegment(mcX + 52, 82, mcX + 30, 88, 17, 23, true);

            drawRoadSegment(mcX + 30, 88, mcX + 6,  95, 23, 30, true);



            // =================================================================

            // 7. ОСЕННИЕ ДЕРЕВЬЯ, СТОГА И ТРИ МЕЛЬНИЦЫ

            // =================================================================

            const mainTreeX = Math.round((mlX + mcX) * 0.5);

            drawAutumnTree(mainTreeX, 73, 1.0);



            // Дополнительные панорамные детали для широкого полноэкранного режима

            if (GW > 500) {

                drawAutumnTree(Math.round(GW * 0.06), 74, 0.85);

                drawAutumnTree(Math.round((mcX + mrX) * 0.52), 72, 0.82);

                drawHaystack(Math.round(GW * 0.27), 75);

                drawHaystack(Math.round(GW * 0.71), 76);

                drawFence(Math.round(GW * 0.86), Math.round(GW * 0.91), 75);

            }



            drawMill(mlX, 75, 0.84, false);

            drawMill(mcX, 73, 1.05, true);

            drawMill(mrX, 74, 0.82, false);



            // Опавшие листья у подножия дерева и вдоль дороги

            px(mainTreeX - 9, 76, 2, 1, "#D66524");

            px(mainTreeX + 7, 77, 2, 1, "#B8471E");

            px(mcX - 30, 82, 3, 1, "#C95524");

            px(mcX - 29, 83, 2, 1, "#9E3B18");



            // =================================================================

            // 8. ПЕРЕДНИЕ КАМНИ И ОСЕННИЙ КУСТ СПРАВА ВНИЗУ

            // =================================================================

            drawRock(mcX - 28, 84, 11, 5);

            if (GW > 500) {

                drawRock(Math.round(GW * 0.62), 86, 9, 4);

            }

            drawRock(GW - 52, 84, 22, 10);



            const fgBushPal = ["#F3A23B", "#D96D26", "#AE421C", "#762512"];

            drawShrub(GW - 24, 95, 11, fgBushPal);

            drawShrub(GW - 9,  93, 13, fgBushPal);

            drawShrub(GW - 15, 96, 9,  fgBushPal);



            // Лёгкая внутренняя тень по верхнему краю под деревянной рамой

            px(0, 0, GW, 1, "rgba(58, 34, 16, 0.28)");

            px(0, 1, GW, 1, "rgba(58, 34, 16, 0.12)");

        }

    }



    // Вращающиеся 128-битные лопасти для 3 мельниц (точные квадратные координаты башен)

    Repeater {

        model: [

            { gx: bannerRoot.millLeftX,   gy: 75 - Math.round(7 * 0.84) - Math.round(18 * 0.84) - 2, sc: 0.84, dur: 15500, initAngle: 22 },

            { gx: bannerRoot.millCenterX, gy: 73 - Math.round(7 * 1.05) - Math.round(18 * 1.05) - 2, sc: 1.05, dur: 12500, initAngle: 12 },

            { gx: bannerRoot.millRightX,  gy: 74 - Math.round(7 * 0.82) - Math.round(18 * 0.82) - 2, sc: 0.82, dur: 14500, initAngle: 45 }

        ]

        delegate: Item {

            id: rotor

            required property var modelData

            readonly property real bladeScale: (bannerRoot.pixelSize / 2.2) * modelData.sc



            x: Math.round(modelData.gx * bannerRoot.pixelSize)

            y: Math.round(modelData.gy * bannerRoot.pixelSize)

            width: 1

            height: 1

            rotation: modelData.initAngle



            RotationAnimation on rotation {

                from: rotor.modelData.initAngle

                to: rotor.modelData.initAngle + 360

                duration: Math.max(4000, Math.round(rotor.modelData.dur / Math.max(0.5, bannerRoot.windSpeedFactor)))

                loops: Animation.Infinite

                running: bannerRoot.visible && bannerRoot.allowAnims

            }



            Repeater {

                model: 4

                delegate: Item {

                    required property int index

                    rotation: index * 90



                    // Основной деревянный брус с подсветкой грани

                    Rectangle {

                        x: Math.round(-2 * rotor.bladeScale)

                        y: Math.round(-50 * rotor.bladeScale)

                        width: Math.max(3, Math.round(4 * rotor.bladeScale))

                        height: Math.round(50 * rotor.bladeScale)

                        color: "#6B3F1E"

                        border.width: 1

                        border.color: "#2E190B"



                        Rectangle {

                            x: 1

                            y: 1

                            width: 1

                            height: Math.max(1, parent.height - 2)

                            color: "#945E32"

                        }

                    }



                    // Решётчатый парус лопасти (строго симметричный)

                    Rectangle {

                        x: Math.round(2 * rotor.bladeScale)

                        y: Math.round(-48 * rotor.bladeScale)

                        width: Math.max(8, Math.round(11 * rotor.bladeScale))

                        height: Math.round(36 * rotor.bladeScale)

                        color: "#F3E4BF"

                        border.width: 1

                        border.color: "#38200E"



                        Rectangle {

                            anchors.right: parent.right

                            anchors.top: parent.top

                            anchors.bottom: parent.bottom

                            anchors.margins: 1

                            width: Math.max(2, Math.round(parent.width * 0.28))

                            color: "#DBC596"

                        }



                        Rectangle {

                            x: Math.round(parent.width * 0.5)

                            y: 1

                            width: 1

                            height: Math.max(1, parent.height - 2)

                            color: "#8B5E34"

                        }



                        Repeater {

                            model: 5

                            delegate: Rectangle {

                                required property int index

                                x: 1

                                y: Math.round((index + 1) * (parent.height / 6))

                                width: Math.max(1, parent.width - 2)

                                height: 1

                                color: "#754A25"

                            }

                        }

                    }

                }

            }



            // Центральная втулка с латунной заклёпкой

            Rectangle {

                anchors.centerIn: parent

                width: Math.max(7, Math.round(9 * rotor.bladeScale))

                height: width

                radius: 0

                color: "#6E4220"

                border.width: 1

                border.color: "#2C180B"



                Rectangle {

                    anchors.centerIn: parent

                    width: 3

                    height: 3

                    color: "#DFB052"

                }

            }

        }

    }



    // Нижняя деревянная разделительная планка под вкладками

    Rectangle {

        anchors.left: parent.left

        anchors.right: parent.right

        anchors.bottom: parent.bottom

        height: 8

        color: "#6B4220"

        border.width: 1

        border.color: "#2E1A0C"



        Rectangle {

            anchors.left: parent.left

            anchors.right: parent.right

            anchors.top: parent.top

            anchors.margins: 1

            height: 2

            color: "#8E5C31"

        }

    }



    // Пиксельные вкладки-папки (NETWORK | BLUETOOTH | VPN HUB)

    Row {

        height: 36

        anchors.left: parent.left

        anchors.leftMargin: 16

        anchors.bottom: parent.bottom

        anchors.bottomMargin: 6

        spacing: 6

        z: 5



        Repeater {

            model: bannerRoot.tabs

            delegate: Rectangle {

                id: tabItem

                required property var modelData

                readonly property bool active: bannerRoot.mainTab === modelData.idx



                width: Math.ceil(tabContent.implicitWidth) + 26

                height: active ? 36 : 31

                anchors.bottom: parent.bottom

                radius: 0

                color: active ? "#F5E9CE" : (tabMa.containsMouse ? "#D8C49C" : "#C7B28A")

                border.width: 2

                border.color: "#3A2210"



                // Маска нижней рамки активной вкладки

                Rectangle {

                    visible: tabItem.active

                    anchors.left: parent.left

                    anchors.right: parent.right

                    anchors.bottom: parent.bottom

                    anchors.leftMargin: 2

                    anchors.rightMargin: 2

                    height: 4

                    color: "#F5E9CE"

                }



                // Светлая верхняя фаска (свет сверху-слева)

                Rectangle {

                    anchors.left: parent.left

                    anchors.right: parent.right

                    anchors.top: parent.top

                    anchors.margins: 2

                    height: 2

                    color: tabItem.active ? "#FFF9EA" : "#E1D2B1"

                }



                // Правая внутренняя тень вкладки

                Rectangle {

                    anchors.right: parent.right

                    anchors.top: parent.top

                    anchors.bottom: parent.bottom

                    anchors.margins: 2

                    width: 2

                    color: tabItem.active ? "#DECAA2" : "#A68F66"

                }



                Row {

                    id: tabContent

                    anchors.centerIn: parent

                    spacing: 7



                    // Встроенная 128-битная пиксельная иконка-щит (без зависимости от шрифта)

                    Canvas {

                        id: tabIcon

                        width: 16

                        height: 16

                        anchors.verticalCenter: parent.verticalCenter

                        antialiasing: false

                        smooth: false

                        Component.onCompleted: requestPaint()

                        onVisibleChanged: if (visible) requestPaint()



                        onPaint: {

                            const ctx = getContext("2d");

                            ctx.clearRect(0, 0, width, height);

                            const kind = tabItem.modelData.kind;



                            function p(x, y, w, h, c) {

                                ctx.fillStyle = c;

                                ctx.fillRect(x * 2, y * 2, w * 2, h * 2);

                            }



                            let cLight = "#78BA54";

                            let cMid   = "#4E8B38";

                            let cDark  = "#2E5820";

                            if (kind === "bt") {

                                cLight = "#6CA6E2";

                                cMid   = "#3E73AE";

                                cDark  = "#224672";

                            } else if (kind === "vpn") {

                                cLight = "#F2B24C";

                                cMid   = "#CC7E28";

                                cDark  = "#7E4812";

                            }



                            // Контур щита/значка 8x8

                            p(1, 0, 6, 1, "#2E1A0C");

                            p(0, 1, 1, 4, "#2E1A0C");

                            p(7, 1, 1, 4, "#2E1A0C");

                            p(1, 5, 1, 2, "#2E1A0C");

                            p(6, 5, 1, 2, "#2E1A0C");

                            p(2, 6, 1, 1, "#2E1A0C");

                            p(5, 6, 1, 1, "#2E1A0C");

                            p(3, 7, 2, 1, "#2E1A0C");



                            // Заливка

                            p(1, 1, 6, 4, cMid);

                            p(2, 5, 4, 1, cMid);

                            p(3, 6, 2, 1, cDark);

                            // Верхний левый блик и правая тень

                            p(1, 1, 3, 2, cLight);

                            p(5, 1, 2, 4, cDark);



                            // Символ внутри значка

                            if (kind === "net") {

                                p(3, 1, 2, 5, "#E8F8D8");

                                p(2, 3, 4, 1, "#E8F8D8");

                                p(3, 2, 2, 1, cMid);

                                p(3, 4, 2, 1, cMid);

                            } else if (kind === "bt") {

                                p(3, 1, 1, 5, "#F2F8FF");

                                p(4, 2, 1, 1, "#F2F8FF");

                                p(4, 4, 1, 1, "#F2F8FF");

                                p(2, 2, 1, 1, "#D2E6FF");

                                p(2, 4, 1, 1, "#D2E6FF");

                            } else {

                                p(3, 2, 2, 3, "#FFF6DF");

                                p(3, 3, 1, 1, cMid);

                            }

                        }

                    }



                    Text {

                        anchors.verticalCenter: parent.verticalCenter

                        text: tabItem.modelData.title

                        textFormat: Text.PlainText

                        renderType: Text.QtRendering

                        font.family: "Inter"

                        font.pixelSize: 12

                        font.bold: true

                        font.letterSpacing: 0.4

                        color: tabItem.active ? "#2C180B" : "#4A311B"

                    }

                }



                MouseArea {

                    id: tabMa

                    anchors.fill: parent

                    hoverEnabled: true

                    cursorShape: Qt.PointingHandCursor

                    onClicked: bannerRoot.tabSelected(tabItem.modelData.idx)

                }

            }

        }

    }

}

