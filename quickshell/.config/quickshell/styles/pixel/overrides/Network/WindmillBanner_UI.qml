pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: bannerRoot

    required property int mainTab
    required property bool allowAnims
    property real windSpeedFactor: 1.0
    signal tabSelected(int idx)

    readonly property var tabs: [
        { idx: 0, title: "NETWORK",   kind: "net" },
        { idx: 1, title: "BLUETOOTH", kind: "bt"  },
        { idx: 2, title: "VPN HUB",   kind: "vpn" }
    ]

    clip: true

    // 128-битный пиксельный осенний пейзаж (логическая сетка 360x96)
    Canvas {
        id: sceneCanvas
        anchors.fill: parent
        antialiasing: false
        smooth: false
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            const GW = 360;
            const GH = 96;
            const sx = width / GW;
            const sy = height / GH;

            ctx.clearRect(0, 0, width, height);

            // Точный пиксель без субпиксельных щелей на любом HiDPI
            function px(gx, gy, gw, gh, col) {
                const x0 = Math.floor(gx * sx);
                const y0 = Math.floor(gy * sy);
                const x1 = Math.ceil((gx + gw) * sx);
                const y1 = Math.ceil((gy + gh) * sy);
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
                // Тень от камня вправо-вниз
                px(x + 2, y + rh + 1, rw + 1, 1, "rgba(58, 34, 16, 0.35)");
            }

            function drawAutumnTree(cx, baseY) {
                // Тень на траве (вниз-вправо)
                px(cx - 5, baseY + 1, 19, 2, "rgba(58, 34, 16, 0.28)");
                px(cx - 2, baseY + 3, 15, 1, "rgba(58, 34, 16, 0.20)");

                // Ствол и корни
                px(cx - 4, baseY - 1, 8, 2, "#351D0E");
                px(cx - 3, baseY - 13, 6, 13, "#351D0E");
                px(cx - 2, baseY - 12, 2, 12, "#875730"); // освещённый левый край
                px(cx,     baseY - 12, 1, 12, "#6B4020");
                px(cx + 1, baseY - 12, 1, 12, "#4F2D15"); // теневой правый край
                px(cx - 3, baseY - 1,  2, 1,  "#7D4F29");
                px(cx + 2, baseY - 1,  1, 1,  "#4F2D15");
                // Ветви
                px(cx - 5, baseY - 13, 3, 2, "#4F2D15");
                px(cx + 2, baseY - 14, 3, 2, "#4F2D15");

                // Многослойная осенняя крона (кластеры листьев)
                const clusters = [
                    [-7, -18, 6], [ 7, -17, 6],
                    [-5, -24, 6], [ 5, -23, 6],
                    [ 0, -27, 7], [ 0, -19, 7]
                ];
                const leafPal = ["#F7BD50", "#EC8F31", "#D15E22", "#A43A1B", "#732413"];

                // Внешний тёмный пиксельный контур кроны
                for (let i = 0; i < clusters.length; i++) {
                    const c = clusters[i];
                    const rr = c[2] + 1;
                    for (let dy = -rr; dy <= rr; dy++) {
                        const span = Math.floor(Math.sqrt(Math.max(0, rr * rr - dy * dy)));
                        px(cx + c[0] - span, baseY + c[1] + dy, span * 2 + 1, 1, "#3A1E0E");
                    }
                }
                // Листва с объёмным светом сверху-слева и пиксельной текстурой
                for (let i = 0; i < clusters.length; i++) {
                    const c = clusters[i];
                    const rr = c[2];
                    for (let dy = -rr; dy <= rr; dy++) {
                        const span = Math.floor(Math.sqrt(Math.max(0, rr * rr - dy * dy)));
                        for (let dx = -span; dx <= span; dx++) {
                            const gx = cx + c[0] + dx;
                            const gy = baseY + c[1] + dy;
                            const globalLit = (-(c[0] + dx) * 0.55 - (c[1] + 21 + dy) * 0.95) / 13.0;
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
                // Тень забора
                px(x0 + 1, baseY + 1, x1 - x0 + 1, 1, "rgba(58, 34, 16, 0.25)");
                // Горизонтальные перекладины
                px(x0, baseY - 5, x1 - x0 + 2, 1, "#3A200E");
                px(x0, baseY - 4, x1 - x0 + 2, 1, "#8A592E");
                px(x0, baseY - 2, x1 - x0 + 2, 1, "#3A200E");
                px(x0, baseY - 1, x1 - x0 + 2, 1, "#784A24");
                // Столбики
                for (let fx = x0; fx <= x1; fx += step) {
                    px(fx - 1, baseY - 7, 3, 8, "#3A200E");
                    px(fx,     baseY - 6, 1, 6, "#966335");
                }
            }

            function drawMill(cx, baseY, sc, isHero) {
                const baseW = Math.round(20 * sc);
                const topW  = Math.round(13 * sc);
                const stoneH = Math.round(7 * sc);
                const wallH  = Math.round(17 * sc);
                const roofH  = Math.round(11 * sc);
                const totalTower = stoneH + wallH;

                // Тень от мельницы вниз-вправо
                px(cx - Math.round(baseW * 0.45), baseY + 1, Math.round(baseW * 1.25), 2, "rgba(58, 34, 16, 0.28)");
                px(cx + 2, baseY + 3, Math.round(baseW * 0.85), 1, "rgba(58, 34, 16, 0.18)");

                // Геройские пристройки и заборы у центральной мельницы
                if (isHero) {
                    // Левый сарайчик
                    const sx0 = cx - 19;
                    px(sx0 - 1, baseY - 10, 12, 11, "#3A200E");
                    px(sx0,     baseY - 9,  10, 9,  "#E3D4B5");
                    px(sx0 + 7, baseY - 9,  3,  9,  "#C5B18C");
                    // Покатая крыша левого сарайчика
                    for (let ry = 0; ry < 4; ry++) {
                        px(sx0 - 2 + ry, baseY - 10 - ry, 13 - ry, 1, "#3A200E");
                        px(sx0 - 1 + ry, baseY - 9 - ry,  11 - ry, 1, ry < 2 ? "#B54B2B" : "#96391F");
                    }
                    // Дверца сарайчика
                    px(sx0 + 3, baseY - 5, 3, 5, "#5A3418");
                    px(sx0 + 4, baseY - 4, 1, 4, "#7B4A24");

                    // Правая пристройка-домик
                    const rx0 = cx + 8;
                    px(rx0,     baseY - 10, 11, 11, "#3A200E");
                    px(rx0 + 1, baseY - 9,  9,  9,  "#EFE3C8");
                    px(rx0 + 7, baseY - 9,  3,  9,  "#CBB794");
                    // Крыша правой пристройки
                    for (let ry = 0; ry < 4; ry++) {
                        px(rx0 - 1, baseY - 10 - ry, 12 - ry, 1, "#3A200E");
                        px(rx0,     baseY - 9 - ry,  10 - ry, 1, ry % 2 === 0 ? "#BD5230" : "#993B20");
                    }
                    // Маленькое окошко
                    px(rx0 + 4, baseY - 6, 3, 3, "#3A200E");
                    px(rx0 + 5, baseY - 5, 1, 1, "#D8B36A");

                    // Заборы по бокам
                    drawFence(cx - 29, cx - 20, baseY);
                    drawFence(cx + 19, cx + 31, baseY);
                } else {
                    // Осенние кусты по бокам левой и правой мельниц
                    const bPal = ["#E38530", "#C45B24", "#9E3E1B", "#732712"];
                    drawShrub(cx - Math.round(baseW * 0.56), baseY, Math.round(5 * sc), bPal);
                    drawShrub(cx + Math.round(baseW * 0.56), baseY, Math.round(4.5 * sc), bPal);
                }

                // Башня (каменный фундамент + белёные стены) построчно
                for (let dy = 0; dy < totalTower; dy++) {
                    const t = dy / Math.max(1, totalTower - 1);
                    const w = Math.round(baseW - (baseW - topW) * t);
                    const x0 = cx - Math.floor(w / 2);
                    const gy = baseY - dy;

                    // Контур
                    px(x0 - 1, gy, w + 2, 1, "#3A200E");

                    if (dy < stoneH) {
                        // Каменная кладка с чередующимися швами
                        for (let dx = 0; dx < w; dx++) {
                            const isShade = dx > w * 0.64;
                            const mortar = ((dy % 2 === 0) && ((dx + (dy >> 1) * 2) % 4 === 0)) || (dy === stoneH - 1);
                            let col = isShade ? "#7B7163" : "#9E9484";
                            if (!isShade && dx < w * 0.35 && ((dx + dy) & 1) === 0) col = "#B7AD9D";
                            if (mortar) col = "#5E5549";
                            px(x0 + dx, gy, 1, 1, col);
                        }
                    } else {
                        // Белёная штукатурка с верхне-левым светом и правой тенью
                        for (let dx = 0; dx < w; dx++) {
                            let col = "#EDE2CA";
                            if (dx < w * 0.32) col = "#F7EEDB";
                            else if (dx > w * 0.72) col = "#B8A280";
                            else if (dx > w * 0.56) col = "#D6C5A5";
                            // Лёгкие крапинки фактуры камня под штукатуркой
                            if (((dx * 11 + dy * 7) % 19) === 0) col = "#C4B190";
                            px(x0 + dx, gy, 1, 1, col);
                        }
                    }
                }
                // Нижняя линия фундамента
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
                        // Горизонтальные ряды черепицы
                        if (ry % 2 === 0 && ((dx + ry) & 1) === 0) {
                            col = dx > rw * 0.65 ? "#702815" : "#9E3E22";
                        }
                        px(rx0 + dx, gy, 1, 1, col);
                    }
                }
                // Конёк крыши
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
                px(dx0 - 1, baseY - dh + 1, dw + 2, dh, "#3A200E");
                px(dx0,     baseY - dh,     dw,     1,  "#3A200E");
                px(dx0,     baseY - dh + 1, dw,     dh - 1, "#6E4220");
                px(dx0,     baseY - dh + 2, 1,      dh - 2, "#8B582E");
                px(dx0 + dw - 1, baseY - dh + 1, 1, dh - 1, "#4C2B14");
                // Вертикальные доски двери
                if (dw >= 4) px(dx0 + Math.floor(dw / 2), baseY - dh + 1, 1, dh - 1, "#4C2B14");

                // Маленькое арочное окошко
                const ww = Math.max(3, Math.round(3.5 * sc));
                const wh = Math.max(4, Math.round(4.5 * sc));
                const wx0 = cx - Math.floor(ww / 2);
                const wy0 = baseY - stoneH - Math.round(wallH * 0.56);
                px(wx0 - 1, wy0,     ww + 2, wh + 1, "#5C4732");
                px(wx0,     wy0 + 1, ww,     wh - 1, "#2F1B0D");
                px(wx0 + 1, wy0 + 2, 1,      1,      "#D9B468"); // тёплый блик
                px(wx0 - 1, wy0 + wh, ww + 2, 1,     "#8F7B5E"); // подоконник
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
            // 2. ПИКСЕЛЬНЫЕ ОБЛАКА (по композиции фото)
            // =================================================================
            // Левое верхнее облако
            drawCloud(24, 10, [
                [0, 6, 44, 4], [7, 3, 28, 4], [14, 0, 14, 4], [27, 2, 11, 4]
            ]);
            // Маленькое левое нижнее облако
            drawCloud(82, 26, [
                [0, 3, 24, 3], [6, 0, 12, 4]
            ]);
            // Центральное облако
            drawCloud(144, 15, [
                [0, 5, 42, 4], [8, 2, 26, 4], [16, 0, 13, 3]
            ]);
            // Правое верхнее облако
            drawCloud(266, 9, [
                [0, 6, 46, 4], [8, 3, 28, 4], [16, 0, 14, 4], [29, 3, 12, 4]
            ]);
            // Низкая дымка на горизонте слева и справа
            drawCloud(-6, 33, [[0, 3, 34, 6], [6, 0, 20, 4]]);
            drawCloud(314, 29, [[0, 5, 50, 8], [10, 2, 34, 5], [22, 0, 22, 4]]);

            // =================================================================
            // 3. ДАЛЬНИЕ ГОРЫ (мягкий серо-бежевый силуэт)
            // =================================================================
            for (let gx = 0; gx < GW; gx++) {
                const t = gx / GW;
                const peakR = 42 + Math.pow((t - 0.65) * 4.2, 2) * 18;
                const peakL = 54 + Math.sin(t * 9.0) * 3.5;
                const hY = Math.round(Math.min(peakR, peakL, 58));
                px(gx, hY, 1, 2, "#D8C094"); // верхний солнечный край
                px(gx, hY + 2, 1, GH - hY, "#C8AE82");
            }

            // =================================================================
            // 4. СРЕДНИЕ ОЛИВКОВЫЕ ХОЛМЫ И ДАЛЬНИЙ ЛЕС ПО КРАЯМ
            // =================================================================
            // Дальние осенние рощицы по краям (баланс левой и правой сторон)
            const farTreePal = ["#D08042", "#B86634", "#9A4F25", "#7C3C1B"];
            drawShrub(8,   65, 8, farTreePal);
            drawShrub(20,  66, 7, farTreePal);
            drawShrub(32,  67, 5, farTreePal);
            drawShrub(334, 65, 6, farTreePal);
            drawShrub(346, 64, 8, farTreePal);
            drawShrub(357, 65, 7, farTreePal);

            // Волнистые оливковые холмы
            for (let gx = 0; gx < GW; gx++) {
                const t = gx / GW;
                const yMid = Math.round(
                    60
                    - Math.sin(t * Math.PI * 1.15 - 0.4) * 5
                    - Math.cos(t * Math.PI * 2.6 + 0.5) * 3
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
                    - Math.sin(t * Math.PI * 2.1 - 0.8) * 2.8
                    - (t > 0.72 ? (t - 0.72) * 14 : 0)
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

            // Детерминированные пучки травы и опавшие листики
            for (let i = 0; i < 65; i++) {
                const gx = (i * 53 + 17) % (GW - 8) + 4;
                const gy = 71 + ((i * 29 + 7) % 21);
                px(gx, gy, 1, 2, "#876022");
                px(gx + 1, gy + 1, 1, 1, "#E5C56B");
                if (i % 7 === 0) {
                    px(gx + 2, gy + 1, 2, 1, "#C95524"); // опавший осенний лист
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
                    // Кромка дороги
                    px(rx - half - 1, ry, rw + 2, 2, "#87714E");
                    // Основа дороги
                    px(rx - half, ry, rw, 2, "#C8B898");
                    if (withStones && (s % 2 === 0)) {
                        for (let bx = -half + 1; bx < half - 1; bx += 4) {
                            const shift = ((ry >> 1) & 1) * 2;
                            const sxPos = rx + bx + shift;
                            if (sxPos > rx - half && sxPos + 2 < rx + half) {
                                px(sxPos, ry, 3, 2, "#7C694D");
                                px(sxPos, ry, 2, 1, "#E2D7BE"); // освещённый камень
                                px(sxPos + 1, ry + 1, 1, 1, "#B5A382");
                            }
                        }
                    }
                }
            }

            // Боковая дорожка от левой мельницы
            drawRoadSegment(66, 75, 78, 82, 5, 7, false);
            drawRoadSegment(78, 82, 96, 94, 7, 10, true);

            // Боковая дорожка от правой мельницы к главной дороге
            drawRoadSegment(282, 74, 256, 79, 5, 6, false);
            drawRoadSegment(256, 79, 224, 82, 6, 7, false);

            // Главная извилистая мощёная дорога от центральной мельницы
            drawRoadSegment(178, 73, 200, 77, 8, 12, true);
            drawRoadSegment(200, 77, 222, 81, 12, 16, true);
            drawRoadSegment(222, 81, 206, 87, 16, 22, true);
            drawRoadSegment(206, 87, 184, 95, 22, 28, true);

            // =================================================================
            // 7. ОСЕННЕЕ ДЕРЕВО И ТРИ МЕЛЬНИЦЫ
            // =================================================================
            drawAutumnTree(117, 72);
            drawMill(66,  74, 0.80, false);
            drawMill(178, 72, 1.00, true);
            drawMill(282, 73, 0.78, false);

            // Опавшие листья у подножия дерева и вдоль дороги
            px(108, 75, 2, 1, "#D66524");
            px(124, 76, 2, 1, "#B8471E");
            px(143, 81, 3, 1, "#C95524");
            px(144, 82, 2, 1, "#9E3B18");

            // =================================================================
            // 8. ПЕРЕДНИЕ КАМНИ И ОСЕННИЙ КУСТ СПРАВА ВНИЗУ
            // =================================================================
            drawRock(152, 83, 10, 5);
            drawRock(311, 84, 22, 10);

            const fgBushPal = ["#F3A23B", "#D96D26", "#AE421C", "#762512"];
            drawShrub(338, 95, 11, fgBushPal);
            drawShrub(352, 93, 13, fgBushPal);
            drawShrub(347, 96, 9,  fgBushPal);

            // Лёгкая внутренняя тень по верхнему краю под деревянной рамой
            px(0, 0, GW, 1, "rgba(58, 34, 16, 0.28)");
            px(0, 1, GW, 1, "rgba(58, 34, 16, 0.12)");
        }
    }

    // Вращающиеся 128-битные лопасти для 3 мельниц (4 равных перпендикулярных крыла под 90°)
    Repeater {
        model: [
            { fx: 66.0  / 360.0, fy: 51.0 / 96.0, sc: 0.78, dur: 15500, initAngle: 22 },
            { fx: 178.0 / 360.0, fy: 44.0 / 96.0, sc: 1.00, dur: 12500, initAngle: 12 },
            { fx: 282.0 / 360.0, fy: 51.0 / 96.0, sc: 0.76, dur: 14500, initAngle: 45 }
        ]
        delegate: Item {
            id: rotor
            required property var modelData
            x: Math.round(bannerRoot.width * modelData.fx)
            y: Math.round(bannerRoot.height * modelData.fy)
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
                        x: Math.round(-2 * rotor.modelData.sc)
                        y: Math.round(-50 * rotor.modelData.sc)
                        width: Math.max(3, Math.round(4 * rotor.modelData.sc))
                        height: Math.round(50 * rotor.modelData.sc)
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
                        x: Math.round(2 * rotor.modelData.sc)
                        y: Math.round(-48 * rotor.modelData.sc)
                        width: Math.max(8, Math.round(11 * rotor.modelData.sc))
                        height: Math.round(36 * rotor.modelData.sc)
                        color: "#F3E4BF"
                        border.width: 1
                        border.color: "#38200E"

                        // Правая теневая полоса паруса
                        Rectangle {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 1
                            width: Math.max(2, Math.round(parent.width * 0.28))
                            color: "#DBC596"
                        }

                        // Вертикальная рейка каркаса
                        Rectangle {
                            x: Math.round(parent.width * 0.5)
                            y: 1
                            width: 1
                            height: Math.max(1, parent.height - 2)
                            color: "#8B5E34"
                        }

                        // 5 горизонтальных деревянных реек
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
                width: Math.max(7, Math.round(9 * rotor.modelData.sc))
                height: width
                radius: 2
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
                radius: 4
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
                                // Глобус / меридианы
                                p(3, 1, 2, 5, "#E8F8D8");
                                p(2, 3, 4, 1, "#E8F8D8");
                                p(3, 2, 2, 1, cMid);
                                p(3, 4, 2, 1, cMid);
                            } else if (kind === "bt") {
                                // Руна Bluetooth
                                p(3, 1, 1, 5, "#F2F8FF");
                                p(4, 2, 1, 1, "#F2F8FF");
                                p(4, 4, 1, 1, "#F2F8FF");
                                p(2, 2, 1, 1, "#D2E6FF");
                                p(2, 4, 1, 1, "#D2E6FF");
                            } else {
                                // Центральный блик щита VPN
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
