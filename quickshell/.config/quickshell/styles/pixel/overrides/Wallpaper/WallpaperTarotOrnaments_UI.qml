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



    Behavior on astrolabeAngle {

        enabled: ornaments.animateWheel && !ornaments.perfMode

        NumberAnimation {

            id: astrolabeSpinAnim

            duration: 460

            easing.type: Easing.OutCubic

        }

    }



    // =========================================================================

    // 1. ДВУХЗОННАЯ АТМОСФЕРНАЯ ВИНЬЕТКА (ОБСИДИАН + ВИННЫЙ БАРХАТ ПО КРАЯМ)

    // =========================================================================

    Canvas {

        id: vignetteCanvas

        anchors.fill: parent

        renderStrategy: Canvas.Cooperative

        opacity: ornaments.vignetteStrength

        Component.onCompleted: requestPaint()

        onWidthChanged: requestPaint()

        onHeightChanged: requestPaint()



        onPaint: {

            if (width <= 0 || height <= 0) return;

            const ctx = getContext("2d");

            ctx.clearRect(0, 0, width, height);



            const cx = width * 0.5;

            const cy = height * 0.37;

            const minDim = Math.min(width, height);

            const maxR = Math.sqrt(cx * cx + height * height) * 1.04;



            // Основная радиальная виньетка: оставляет центральную живопись чистой,

            // уводя углы в глубокий винно-бордовый (#5c1a28) и обсидиан (#0d0c12)

            const rad = ctx.createRadialGradient(cx, cy, minDim * 0.22, cx, cy, maxR);

            rad.addColorStop(0.00, "rgba(13, 12, 18, 0.00)");

            rad.addColorStop(0.46, "rgba(13, 12, 18, 0.14)");

            rad.addColorStop(0.72, "rgba(59, 15, 24, 0.52)");

            rad.addColorStop(0.88, "rgba(38, 11, 18, 0.78)");

            rad.addColorStop(1.00, "rgba(13, 12, 18, 0.94)");

            ctx.fillStyle = rad;

            ctx.fillRect(0, 0, width, height);



            // Мягкая верхняя тень под парящей лентой заголовка

            const topGrad = ctx.createLinearGradient(0, 0, 0, height * 0.28);

            topGrad.addColorStop(0.00, "rgba(13, 12, 18, 0.84)");

            topGrad.addColorStop(0.42, "rgba(59, 15, 24, 0.42)");

            topGrad.addColorStop(1.00, "rgba(13, 12, 18, 0.00)");

            ctx.fillStyle = topGrad;

            ctx.fillRect(0, 0, width, height * 0.28);



            // Глубокий нижний горизонт под веером Таро и астролябией

            const botGrad = ctx.createLinearGradient(0, height * 0.46, 0, height);

            botGrad.addColorStop(0.00, "rgba(13, 12, 18, 0.00)");

            botGrad.addColorStop(0.48, "rgba(59, 15, 24, 0.46)");

            botGrad.addColorStop(0.82, "rgba(32, 10, 17, 0.82)");

            botGrad.addColorStop(1.00, "rgba(13, 12, 18, 0.96)");

            ctx.fillStyle = botGrad;

            ctx.fillRect(0, height * 0.46, width, height * 0.54);



            // Тёплое музейное свечение в нижней центральной оси за активной картой (0°)

            const heroGlow = ctx.createRadialGradient(cx, height * 0.66, 8, cx, height * 0.66, minDim * 0.34);

            heroGlow.addColorStop(0.00, "rgba(212, 175, 55, 0.14)");

            heroGlow.addColorStop(0.55, "rgba(183, 143, 44, 0.05)");

            heroGlow.addColorStop(1.00, "rgba(212, 175, 55, 0.00)");

            ctx.fillStyle = heroGlow;

            ctx.fillRect(cx - minDim * 0.36, height * 0.30, minDim * 0.72, minDim * 0.72);

        }

    }



    // =========================================================================

    // 2. ГРАВИРОВАННАЯ ЛАТУННАЯ АСТРОЛЯБИЯ, ПОЯС ЗОДИАКА И РОЗА ВЕТРОВ

    // =========================================================================

    Item {

        id: wheelHolder

        readonly property real wheelDiam: Math.round(Math.min(ornaments.width * 0.36, ornaments.height * 0.64))

        width: wheelDiam

        height: wheelDiam

        anchors.horizontalCenter: parent.horizontalCenter

        anchors.verticalCenter: parent.bottom

        anchors.verticalCenterOffset: wheelDiam * 0.18

        opacity: 0.90

        visible: !ornaments.perfMode



        Canvas {

            id: astrolabeCanvas

            anchors.fill: parent

            rotation: ornaments.astrolabeAngle

            transformOrigin: Item.Center

            renderStrategy: Canvas.Cooperative

            layer.enabled: astrolabeSpinAnim.running

            layer.smooth: true

            Component.onCompleted: requestPaint()

            onWidthChanged: requestPaint()

            onHeightChanged: requestPaint()



            onPaint: {

                if (width <= 0 || height <= 0) return;

                const ctx = getContext("2d");

                ctx.clearRect(0, 0, width, height);



                const s = ornaments.s;

                const cx = width * 0.5;

                const cy = height * 0.5;

                const rOuter = width * 0.485;

                const rBevel = rOuter * 0.955;

                const rZodOuter = rOuter * 0.905;

                const rZodInner = rOuter * 0.775;

                const rSkyRing = rOuter * 0.735;

                const rInnerRing = rOuter * 0.30;



                // Металлический градиент античной латуни (без плоского жёлтого)

                const brassGrad = ctx.createLinearGradient(cx - rOuter, cy - rOuter, cx + rOuter, cy + rOuter);

                brassGrad.addColorStop(0.00, "#8f7222");

                brassGrad.addColorStop(0.24, "#f4dc86");

                brassGrad.addColorStop(0.50, "#d4af37");

                brassGrad.addColorStop(0.76, "#b78f2c");

                brassGrad.addColorStop(1.00, "#6e5418");



                // 2.1. Внешний латунный корпус

                const rimFill = ctx.createRadialGradient(cx, cy, rZodOuter * 0.92, cx, cy, rOuter);

                rimFill.addColorStop(0.0, "#4c3910");

                rimFill.addColorStop(0.45, "#9c7a26");

                rimFill.addColorStop(0.78, "#d4af37");

                rimFill.addColorStop(0.92, "#f4dc86");

                rimFill.addColorStop(1.0, "#4c3910");

                ctx.fillStyle = rimFill;

                ctx.beginPath();

                ctx.arc(cx, cy, rOuter, 0, Math.PI * 2);

                ctx.fill();



                // 2.2. Углублённый винно-бронзовый пояс зодиака

                const zodBg = ctx.createRadialGradient(cx, cy, rZodInner, cx, cy, rZodOuter);

                zodBg.addColorStop(0.0, "#240a11");

                zodBg.addColorStop(0.5, "#3b0f18");

                zodBg.addColorStop(1.0, "#21090f");

                ctx.fillStyle = zodBg;

                ctx.beginPath();

                ctx.arc(cx, cy, rZodOuter, 0, Math.PI * 2);

                ctx.fill();



                // 2.3. Внутренняя звёздная обсидиановая полусфера

                const skyBg = ctx.createRadialGradient(cx, cy, rInnerRing * 0.15, cx, cy, rZodInner);

                skyBg.addColorStop(0.00, "#3b0f18");

                skyBg.addColorStop(0.42, "#190c14");

                skyBg.addColorStop(1.00, "#0d0c12");

                ctx.fillStyle = skyBg;

                ctx.beginPath();

                ctx.arc(cx, cy, rZodInner, 0, Math.PI * 2);

                ctx.fill();



                // 2.4. Концентрические гравированные кольца

                const ringDefs = [

                    [rOuter,    1.7 * s, 0.92],

                    [rBevel,    0.8 * s, 0.55],

                    [rZodOuter, 1.4 * s, 0.85],

                    [rZodInner, 1.4 * s, 0.85],

                    [rSkyRing,  0.8 * s, 0.42],

                    [rOuter * 0.54, 0.7 * s, 0.28],

                    [rInnerRing, 1.1 * s, 0.62]

                ];

                for (let i = 0; i < ringDefs.length; i++) {

                    ctx.beginPath();

                    ctx.arc(cx, cy, ringDefs[i][0], 0, Math.PI * 2);

                    ctx.lineWidth = Math.max(0.7, ringDefs[i][1]);

                    ctx.strokeStyle = brassGrad;

                    ctx.globalAlpha = ringDefs[i][2];

                    ctx.stroke();

                }

                ctx.globalAlpha = 1.0;



                // 2.5. Градуировка шкалы (144 деления по внешнему ободу)

                for (let a = 0; a < 144; a++) {

                    const ang = (a * 2.5) * Math.PI / 180;

                    const isSector = (a % 12 === 0);

                    const isMid = (a % 6 === 0);

                    const rA = rBevel;

                    const rB = isSector ? rZodInner : (isMid ? rZodOuter : rOuter * 0.922);

                    ctx.beginPath();

                    ctx.moveTo(cx + Math.cos(ang) * rA, cy + Math.sin(ang) * rA);

                    ctx.lineTo(cx + Math.cos(ang) * rB, cy + Math.sin(ang) * rB);

                    ctx.lineWidth = isSector ? Math.max(1.0, 1.25 * s) : (isMid ? 0.85 * s : 0.6 * s);

                    ctx.strokeStyle = isSector ? "rgba(244, 220, 134, 0.72)" : "rgba(212, 175, 55, 0.36)";

                    ctx.stroke();

                }



                // 2.6. 12 гравированных символов зодиака в поясе

                const glyphs = ["\u2648", "\u2649", "\u264A", "\u264B", "\u264C", "\u264D", "\u264E", "\u264F", "\u2650", "\u2651", "\u2652", "\u2653"];

                const rGlyph = (rZodOuter + rZodInner) * 0.5;

                ctx.fillStyle = "#f4dc86";

                ctx.font = Math.max(10, Math.round(14 * s)) + "px serif";

                ctx.textAlign = "center";

                ctx.textBaseline = "middle";

                for (let g = 0; g < 12; g++) {

                    const ang = ((g * 30) + 15) * Math.PI / 180;

                    ctx.save();

                    ctx.translate(cx + Math.cos(ang) * rGlyph, cy + Math.sin(ang) * rGlyph);

                    ctx.rotate(ang + Math.PI * 0.5);

                    ctx.globalAlpha = 0.84;

                    ctx.fillText(glyphs[g], 0, 0);

                    ctx.restore();

                }

                ctx.globalAlpha = 1.0;



                // 2.7. Тонкие небесные меридианы и созвездия внутри диска

                ctx.strokeStyle = "rgba(212, 175, 55, 0.24)";

                ctx.lineWidth = Math.max(0.65, 0.75 * s);

                for (let m = 0; m < 12; m++) {

                    const ang = (m * 30) * Math.PI / 180;

                    ctx.beginPath();

                    ctx.moveTo(cx + Math.cos(ang) * rInnerRing, cy + Math.sin(ang) * rInnerRing);

                    ctx.lineTo(cx + Math.cos(ang) * rSkyRing, cy + Math.sin(ang) * rSkyRing);

                    ctx.stroke();

                }



                const stars = [];

                for (let k = 0; k < 24; k++) {

                    const ang = (k * 15 + ((k * 7) % 11) - 5) * Math.PI / 180;

                    const rr = rInnerRing + (rSkyRing - rInnerRing) * (0.18 + ((k * 17) % 10) * 0.078);

                    stars.push([cx + Math.cos(ang) * rr, cy + Math.sin(ang) * rr, (k % 4 === 0) ? 2.1 : ((k % 2 === 0) ? 1.4 : 0.9)]);

                }

                ctx.beginPath();

                ctx.strokeStyle = "rgba(244, 220, 134, 0.28)";

                ctx.lineWidth = Math.max(0.6, 0.7 * s);

                for (let k = 0; k < stars.length; k++) {

                    if (k % 3 !== 2) {

                        const a = stars[k];

                        const b = stars[(k + 1) % stars.length];

                        ctx.moveTo(a[0], a[1]);

                        ctx.lineTo(b[0], b[1]);

                    }

                }

                ctx.stroke();



                for (let k = 0; k < stars.length; k++) {

                    const st = stars[k];

                    ctx.fillStyle = "rgba(212, 175, 55, 0.22)";

                    ctx.beginPath();

                    ctx.arc(st[0], st[1], st[2] * 2.2 * s, 0, Math.PI * 2);

                    ctx.fill();

                    ctx.fillStyle = "#f5ebd6";

                    ctx.beginPath();

                    ctx.arc(st[0], st[1], st[2] * s, 0, Math.PI * 2);

                    ctx.fill();

                }



                // 2.8. Объёмная 8-лучевая гравированная роза ветров (светлая и теневая грани)

                function drawStarRay(ang, len, halfBase) {

                    const tipX = cx + Math.cos(ang) * len;

                    const tipY = cy + Math.sin(ang) * len;

                    const leftX = cx + Math.cos(ang - Math.PI * 0.5) * halfBase;

                    const leftY = cy + Math.sin(ang - Math.PI * 0.5) * halfBase;

                    const rightX = cx + Math.cos(ang + Math.PI * 0.5) * halfBase;

                    const rightY = cy + Math.sin(ang + Math.PI * 0.5) * halfBase;



                    // Светлая грань (шампанское золото)

                    const litG = ctx.createLinearGradient(cx, cy, tipX, tipY);

                    litG.addColorStop(0.0, "#d4af37");

                    litG.addColorStop(0.55, "#f6df8f");

                    litG.addColorStop(1.0, "#f5ebd6");

                    ctx.fillStyle = litG;

                    ctx.beginPath();

                    ctx.moveTo(cx, cy);

                    ctx.lineTo(leftX, leftY);

                    ctx.lineTo(tipX, tipY);

                    ctx.closePath();

                    ctx.fill();



                    // Теневая грань (оксидированная бронза)

                    const darkG = ctx.createLinearGradient(cx, cy, tipX, tipY);

                    darkG.addColorStop(0.0, "#4c3910");

                    darkG.addColorStop(0.6, "#8f7222");

                    darkG.addColorStop(1.0, "#b78f2c");

                    ctx.fillStyle = darkG;

                    ctx.beginPath();

                    ctx.moveTo(cx, cy);

                    ctx.lineTo(rightX, rightY);

                    ctx.lineTo(tipX, tipY);

                    ctx.closePath();

                    ctx.fill();



                    // Тонкий контур луча

                    ctx.strokeStyle = "rgba(76, 57, 16, 0.85)";

                    ctx.lineWidth = Math.max(0.7, 0.85 * s);

                    ctx.beginPath();

                    ctx.moveTo(leftX, leftY);

                    ctx.lineTo(tipX, tipY);

                    ctx.lineTo(rightX, rightY);

                    ctx.stroke();

                }



                // Сначала малые диагональные лучи, затем главные кардинальные

                for (let d = 0; d < 4; d++) {

                    drawStarRay((d * 90 + 45) * Math.PI / 180, rSkyRing * 0.62, rInnerRing * 0.24);

                }

                for (let c = 0; c < 4; c++) {

                    drawStarRay((c * 90) * Math.PI / 180, rSkyRing * 0.94, rInnerRing * 0.34);

                }



                // Центральный латунный медальон оси с рубиновой точкой

                ctx.fillStyle = brassGrad;

                ctx.beginPath();

                ctx.arc(cx, cy, rInnerRing * 0.26, 0, Math.PI * 2);

                ctx.fill();

                ctx.strokeStyle = "#3b0f18";

                ctx.lineWidth = Math.max(1.0, 1.2 * s);

                ctx.stroke();



                ctx.fillStyle = "#7d1c2e";

                ctx.beginPath();

                ctx.arc(cx, cy, rInnerRing * 0.12, 0, Math.PI * 2);

                ctx.fill();

            }

        }

    }



    // =========================================================================

    // 3. ДВОЙНАЯ РАМКА, ART NOUVEAU УГЛЫ, СОЗВЕЗДИЯ И НИЖНИЕ ЗАВИТКИ АСТРОЛЯБИИ

    // =========================================================================

    Canvas {

        id: frameCanvas

        anchors.fill: parent

        renderStrategy: Canvas.Cooperative

        Component.onCompleted: requestPaint()

        onWidthChanged: requestPaint()

        onHeightChanged: requestPaint()



        onPaint: {

            if (width <= 0 || height <= 0) return;

            const ctx = getContext("2d");

            ctx.clearRect(0, 0, width, height);



            const s = ornaments.s;

            const m1 = Math.round(13 * s);

            const m2 = Math.round(19 * s);



            // Металлический градиент для всей периметровой графики

            const goldLine = ctx.createLinearGradient(0, 0, width, height);

            goldLine.addColorStop(0.00, "#b78f2c");

            goldLine.addColorStop(0.22, "#f4dc86");

            goldLine.addColorStop(0.50, "#d4af37");

            goldLine.addColorStop(0.78, "#f4dc86");

            goldLine.addColorStop(1.00, "#8f7222");



            function drawDiamondGem(gx, gy, size, withHighlight) {

                ctx.save();

                ctx.translate(gx, gy);

                ctx.rotate(Math.PI / 4);

                ctx.fillStyle = "#5c1a28";

                ctx.fillRect(-size, -size, size * 2, size * 2);

                if (withHighlight) {

                    ctx.fillStyle = "#8e263a";

                    ctx.fillRect(-size * 0.65, -size * 0.65, size * 0.75, size * 0.75);

                }

                ctx.strokeStyle = "#f4dc86";

                ctx.lineWidth = Math.max(1.0, 1.25 * s);

                ctx.strokeRect(-size, -size, size * 2, size * 2);

                ctx.restore();

            }



            function drawCornerFlourish(sx, sy, px, py) {

                ctx.save();

                ctx.translate(px, py);

                ctx.scale(sx, sy);

                ctx.lineCap = "round";

                ctx.lineJoin = "round";



                // Основная плавная S-кривая Art Nouveau (вертикальная ветвь)

                ctx.strokeStyle = goldLine;

                ctx.lineWidth = Math.max(1.2, 1.65 * s);

                ctx.beginPath();

                ctx.moveTo(4 * s, 118 * s);

                ctx.bezierCurveTo(18 * s, 96 * s, 6 * s, 62 * s, 26 * s, 44 * s);

                ctx.bezierCurveTo(42 * s, 30 * s, 32 * s, 14 * s, 18 * s, 18 * s);

                ctx.bezierCurveTo(10 * s, 20 * s, 14 * s, 32 * s, 24 * s, 28 * s);

                ctx.stroke();



                // Основная горизонтальная ветвь

                ctx.beginPath();

                ctx.moveTo(118 * s, 4 * s);

                ctx.bezierCurveTo(96 * s, 18 * s, 62 * s, 6 * s, 44 * s, 26 * s);

                ctx.bezierCurveTo(30 * s, 42 * s, 14 * s, 32 * s, 18 * s, 18 * s);

                ctx.stroke();



                // Вторичные тонкие филигранные усики и бутоны

                ctx.lineWidth = Math.max(0.85, 1.05 * s);

                ctx.strokeStyle = "rgba(244, 220, 134, 0.72)";

                ctx.beginPath();

                ctx.moveTo(26 * s, 44 * s);

                ctx.bezierCurveTo(38 * s, 52 * s, 48 * s, 46 * s, 44 * s, 36 * s);

                ctx.moveTo(44 * s, 26 * s);

                ctx.bezierCurveTo(52 * s, 38 * s, 46 * s, 48 * s, 36 * s, 44 * s);

                ctx.moveTo(64 * s, 12 * s);

                ctx.bezierCurveTo(72 * s, 20 * s, 84 * s, 20 * s, 90 * s, 12 * s);

                ctx.moveTo(12 * s, 64 * s);

                ctx.bezierCurveTo(20 * s, 72 * s, 20 * s, 84 * s, 12 * s, 90 * s);

                ctx.stroke();



                // Маленькие золотые бутоны на концах завитков

                ctx.fillStyle = "#f4dc86";

                const buds = [[24, 28, 2.0], [44, 36, 1.6], [36, 44, 1.6], [90, 12, 1.5], [12, 90, 1.5]];

                for (let b = 0; b < buds.length; b++) {

                    ctx.beginPath();

                    ctx.arc(buds[b][0] * s, buds[b][1] * s, buds[b][2] * s, 0, Math.PI * 2);

                    ctx.fill();

                }



                // Бордовый ромб-самоцвет в золотой оправе в самом углу

                drawDiamondGem(9 * s, 9 * s, 5.2 * s, true);

                ctx.restore();

            }



            function drawSideClasp(edgeX, midY, dir) {

                ctx.save();

                ctx.translate(edgeX, midY);

                ctx.scale(dir, 1);

                ctx.strokeStyle = goldLine;

                ctx.lineWidth = Math.max(1.0, 1.3 * s);

                ctx.lineCap = "round";



                // Симметричные верхний и нижний завитки вдоль вертикальной рамки

                for (let sign = -1; sign <= 1; sign += 2) {

                    ctx.beginPath();

                    ctx.moveTo(0, sign * 10 * s);

                    ctx.bezierCurveTo(10 * s, sign * 16 * s, 14 * s, sign * 28 * s, 4 * s, sign * 36 * s);

                    ctx.bezierCurveTo(-2 * s, sign * 40 * s, 2 * s, sign * 46 * s, 6 * s, sign * 42 * s);

                    ctx.stroke();

                }



                // Заострённый центральный ромб-застёжка

                ctx.fillStyle = "#0d0c12";

                ctx.beginPath();

                ctx.moveTo(0, -10 * s);

                ctx.lineTo(7 * s, 0);

                ctx.lineTo(0, 10 * s);

                ctx.lineTo(-7 * s, 0);

                ctx.closePath();

                ctx.fill();

                ctx.stroke();



                drawDiamondGem(0, 0, 3.2 * s, false);

                ctx.restore();

            }



            function drawAstrolabeCradle(dir) {

                const wheelR = Math.min(width * 0.36, height * 0.64) * 0.49;

                const startX = width * 0.5 + dir * (wheelR * 0.94);

                const baseY = height - m1;



                ctx.save();

                ctx.translate(startX, baseY);

                ctx.scale(dir, 1);

                ctx.strokeStyle = goldLine;

                ctx.lineWidth = Math.max(1.2, 1.55 * s);

                ctx.lineCap = "round";



                // Филигранные завитки, обрамляющие основание астролябии слева и справа

                ctx.beginPath();

                ctx.moveTo(0, -16 * s);

                ctx.bezierCurveTo(18 * s, -34 * s, 44 * s, -32 * s, 54 * s, -14 * s);

                ctx.bezierCurveTo(60 * s, -2 * s, 42 * s, 6 * s, 34 * s, -6 * s);

                ctx.bezierCurveTo(28 * s, -14 * s, 40 * s, -22 * s, 46 * s, -14 * s);

                ctx.stroke();



                ctx.lineWidth = Math.max(0.9, 1.05 * s);

                ctx.beginPath();

                ctx.moveTo(46 * s, -10 * s);

                ctx.bezierCurveTo(68 * s, -20 * s, 88 * s, -16 * s, 102 * s, -4 * s);

                ctx.stroke();



                ctx.fillStyle = "#f4dc86";

                ctx.beginPath();

                ctx.arc(46 * s, -14 * s, 2.2 * s, 0, Math.PI * 2);

                ctx.arc(102 * s, -4 * s, 1.6 * s, 0, Math.PI * 2);

                ctx.fill();

                ctx.restore();

            }



            function drawStarPoint(x, y, r, withCross) {

                // Мягкий золотой ореол

                const halo = ctx.createRadialGradient(x, y, 0, x, y, r * 3.6);

                halo.addColorStop(0.0, "rgba(246, 223, 143, 0.52)");

                halo.addColorStop(0.45, "rgba(212, 175, 55, 0.16)");

                halo.addColorStop(1.0, "rgba(212, 175, 55, 0.0)");

                ctx.fillStyle = halo;

                ctx.beginPath();

                ctx.arc(x, y, r * 3.6, 0, Math.PI * 2);

                ctx.fill();



                // 4-лучевой блеск для ярких звёзд

                if (withCross) {

                    const arm = r * 3.4;

                    ctx.strokeStyle = "rgba(245, 235, 214, 0.72)";

                    ctx.lineWidth = Math.max(0.7, 0.8 * s);

                    ctx.beginPath();

                    ctx.moveTo(x - arm, y);

                    ctx.lineTo(x + arm, y);

                    ctx.moveTo(x, y - arm);

                    ctx.lineTo(x, y + arm);

                    ctx.stroke();

                }



                // Ядро звезды цвета слоновой кости

                ctx.fillStyle = "#f5ebd6";

                ctx.beginPath();

                ctx.arc(x, y, r, 0, Math.PI * 2);

                ctx.fill();

            }



            function drawConstellation(pts, edges, baseX, baseY) {

                ctx.save();

                ctx.strokeStyle = "rgba(212, 175, 55, 0.30)";

                ctx.lineWidth = Math.max(0.75, 0.85 * s);

                ctx.beginPath();

                for (let i = 0; i < edges.length; i++) {

                    const a = pts[edges[i][0]];

                    const b = pts[edges[i][1]];

                    ctx.moveTo(baseX + a[0] * s, baseY + a[1] * s);

                    ctx.lineTo(baseX + b[0] * s, baseY + b[1] * s);

                }

                ctx.stroke();



                for (let i = 0; i < pts.length; i++) {

                    drawStarPoint(baseX + pts[i][0] * s, baseY + pts[i][1] * s, pts[i][2] * s, pts[i][2] >= 1.9);

                }

                ctx.restore();

            }



            // 3.1. Двойная геометрическая рамка по периметру (внешняя + тонкая внутренняя)

            ctx.strokeStyle = goldLine;

            ctx.lineWidth = Math.max(1.2, 1.5 * s);

            ctx.strokeRect(m1, m1, width - m1 * 2, height - m1 * 2);



            ctx.strokeStyle = "rgba(183, 143, 44, 0.56)";

            ctx.lineWidth = Math.max(0.8, 0.95 * s);

            ctx.strokeRect(m2, m2, width - m2 * 2, height - m2 * 2);



            // 3.2. Четыре симметричных угла Art Nouveau

            drawCornerFlourish(1, 1, m1, m1);

            drawCornerFlourish(-1, 1, width - m1, m1);

            drawCornerFlourish(1, -1, m1, height - m1);

            drawCornerFlourish(-1, -1, width - m1, height - m1);



            // 3.3. Боковые орнаментальные застёжки по вертикальному центру

            drawSideClasp(m1, height * 0.5, 1);

            drawSideClasp(width - m1, height * 0.5, -1);



            // 3.4. Нижние филигранные крылья вокруг астролябии

            if (!ornaments.perfMode) {

                drawAstrolabeCradle(-1);

                drawAstrolabeCradle(1);

            }



            // 3.5. Астрономические карты созвездий и золотая пыль в верхних углах

            if (!ornaments.perfMode) {

                const leftPts = [

                    [22, 46, 2.0], [74, 24, 1.5], [122, 58, 2.2],

                    [66, 108, 1.4], [158, 92, 1.8], [196, 38, 1.3], [40, 152, 1.6]

                ];

                const leftEdges = [[0, 1], [1, 2], [2, 3], [3, 0], [2, 4], [2, 5], [3, 6]];

                drawConstellation(leftPts, leftEdges, m2 + 26 * s, m2 + 24 * s);



                const rightPts = [

                    [172, 32, 2.1], [122, 64, 1.6], [76, 36, 1.4],

                    [146, 118, 2.2], [96, 136, 1.5], [44, 90, 1.8], [190, 154, 1.3]

                ];

                const rightEdges = [[0, 1], [1, 2], [1, 3], [3, 4], [1, 5], [3, 6], [4, 5]];

                drawConstellation(rightPts, rightEdges, width - m2 - 224 * s, m2 + 22 * s);



                // Деликатные искры-пылинки в тёмных углах

                const dust = [

                    [0.06, 0.14, 1.0], [0.11, 0.21, 0.8], [0.04, 0.27, 0.9],

                    [0.94, 0.13, 1.0], [0.89, 0.20, 0.8], [0.95, 0.28, 0.9],

                    [0.08, 0.83, 1.1], [0.13, 0.88, 0.8], [0.06, 0.78, 0.9]

                ];

                for (let i = 0; i < dust.length; i++) {

                    drawStarPoint(width * dust[i][0], height * dust[i][1], dust[i][2] * s, false);

                }

            }

        }

    }

}

