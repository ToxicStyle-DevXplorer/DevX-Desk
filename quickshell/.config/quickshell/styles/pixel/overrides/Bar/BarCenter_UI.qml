pragma ComponentBehavior: Bound
import QtQuick
import "../../../../services"

Item {
    id: centerArch
    required property var barWindow
    readonly property var ui: barWindow.ui
    readonly property bool containsPointer: archHover.hovered

    property date nowTime: new Date()
    readonly property int curHour: nowTime.getHours()
    readonly property bool isDaytime: curHour >= 6 && curHour < 20
    readonly property string timeStr: Qt.formatTime(nowTime, "HH:mm")

    // =========================================================================
    // 1px ПИКСЕЛЬ-АРТ СПРАЙТЫ (волюты, полумесяц, солнце)
    // =========================================================================
    // Барельефная спиральная волюта для каменных пазух (16x16, левая)
    readonly property var sprVolute: [
        "...SSSSSSSSSS...",
        "..SLMMMMMMMMMOO.",
        ".SLMDDDDDDMMMLO.",
        ".SMDOOOOOODMLMO.",
        "SLMDLLLLLLOMLMO.",
        "SLMDOOOOOODMLMO.",
        "SLMDODGGLODMLMO.",
        "SLMDODGRDODMLMO.",
        "SLMDOOOOOODMLMO.",
        "SLMDLLLLLLDMLMO.",
        ".SLMMMMMMMMMDO..",
        ".ODDDDDDDDDDO...",
        "..OOMMMMMMDOO...",
        "...OOODDDDOO....",
        ".....OOOOOO.....",
        "................"
    ]

    // Голубой полумесяц со звёздами (14x14)
    readonly property var sprMoon: [
        "......OOO...S.",
        "....OOWLO.....",
        "...OWBBO......",
        "..OWBBO.......",
        "..OWBBO.......",
        ".OWBBO......S.",
        ".OLBBO........",
        ".OLBBO....O...",
        ".OLBMBO..OMO..",
        "..OLBMMOOMBO..",
        "..ODBBMMMMO...",
        "...ODDBBMO....",
        "....OOOOO.....",
        ".............."
    ]

    // Золотое солнце с лучами (15x15)
    readonly property var sprSun: [
        ".......O.......",
        "..O....Y....O..",
        "...Y..OOO..Y...",
        ".....OOOOO.....",
        "....OLRGGMO....",
        "...OLGGGGMDO...",
        "...OLGGGGMDO...",
        "OY.OGGGGGMDO.YO",
        "...OGGGGGMDO...",
        "...OMMMMMDDO...",
        "....ODDDDDO....",
        ".....OOOOO.....",
        "...Y..OOO..Y...",
        "..O....Y....O..",
        ".......O......."
    ]

    function drawTimeEmblem(ctx: var, cw: real, ch: real, daytime: bool): void {
        ctx.reset();
        ctx.imageSmoothingEnabled = false;
        const u = centerArch.ui;
        const spr = daytime ? sprSun : sprMoon;
        const pal = daytime ? {
            "O": u.pxOutline,
            "Y": u.pxGoldRim,
            "L": u.pxGoldLight,
            "R": "#fffbe0",
            "G": u.pxGoldBg,
            "M": u.pxGoldMid,
            "D": u.pxGoldDark
        } : {
            "O": u.pxOutline,
            "W": "#ebf7ff",
            "L": "#b5e0ff",
            "B": u.pxBlueSky,
            "M": u.pxBlueBt,
            "D": "#24496e",
            "S": u.pxLanternCore
        };
        const ox = Math.floor((cw - spr[0].length) / 2);
        const oy = Math.floor((ch - spr.length) / 2);
        u.drawSprite(ctx, spr, ox, oy, pal, false, false, 1);
    }

    anchors.horizontalCenter: parent.horizontalCenter
    y: barWindow.shown ? 0 : barWindow.hiddenY
    width: 268
    height: barWindow.archHeight

    Behavior on y {
        enabled: !centerArch.ui.perfMode
        NumberAnimation { duration: centerArch.ui.uiDur(220); easing.type: centerArch.ui.uiEaseStd }
    }

    Timer {
        interval: 15000
        repeat: true
        triggeredOnStart: true
        running: centerArch.barWindow.shown
        onTriggered: centerArch.nowTime = new Date()
    }

    HoverHandler { id: archHover }

    // =========================================================================
    // ТЁПЛЫЕ ОРЕОЛЫ ФОНАРЕЙ (GPU opacity, 0 Canvas перерисовок в простое)
    // =========================================================================
    Item {
        visible: !centerArch.ui.perfMode && centerArch.barWindow.shown
        anchors.fill: parent

        // Левый фонарь (центр пламени x=32, y=52)
        Rectangle {
            x: 11; y: 31; width: 42; height: 42; radius: 21
            color: centerArch.ui.pxLanternAmber
            opacity: 0.16
            SequentialAnimation on opacity {
                running: centerArch.barWindow.shown && !centerArch.ui.perfMode
                loops: Animation.Infinite
                NumberAnimation { to: 0.10; duration: 1500; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.22; duration: 1500; easing.type: Easing.InOutSine }
            }
        }
        Rectangle {
            x: 20; y: 40; width: 24; height: 24; radius: 12
            color: centerArch.ui.pxLanternGlow
            opacity: 0.30
            SequentialAnimation on opacity {
                running: centerArch.barWindow.shown && !centerArch.ui.perfMode
                loops: Animation.Infinite
                NumberAnimation { to: 0.19; duration: 1150; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.38; duration: 1150; easing.type: Easing.InOutSine }
            }
        }

        // Правый фонарь (центр пламени x=236, y=52)
        Rectangle {
            x: 215; y: 31; width: 42; height: 42; radius: 21
            color: centerArch.ui.pxLanternAmber
            opacity: 0.16
            SequentialAnimation on opacity {
                running: centerArch.barWindow.shown && !centerArch.ui.perfMode
                loops: Animation.Infinite
                NumberAnimation { to: 0.22; duration: 1650; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.10; duration: 1650; easing.type: Easing.InOutSine }
            }
        }
        Rectangle {
            x: 224; y: 40; width: 24; height: 24; radius: 12
            color: centerArch.ui.pxLanternGlow
            opacity: 0.30
            SequentialAnimation on opacity {
                running: centerArch.barWindow.shown && !centerArch.ui.perfMode
                loops: Animation.Infinite
                NumberAnimation { to: 0.38; duration: 1280; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.19; duration: 1280; easing.type: Easing.InOutSine }
            }
        }
    }

    // =========================================================================
    // ОСНОВНОЙ 1px ПИКСЕЛЬ-АРТ КАМЕННОЙ АРКИ, ВОЛЮТ, ПЛЮЩА, ЛИСТЬЕВ И ФОНАРЕЙ
    // =========================================================================
    Canvas {
        id: archCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative

        readonly property bool darkFlag: centerArch.ui.isDark
        onDarkFlagChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.imageSmoothingEnabled = false;
            const u = centerArch.ui;
            const cx = 134;
            const archBaseY = 45;
            const rxIn = 56;
            const ryIn = 34;

            function f(x, y, rw, rh, col) {
                if (rw <= 0 || rh <= 0) return;
                ctx.fillStyle = col;
                ctx.fillRect(x, y, rw, rh);
            }

            function innerHalfAt(y) {
                const dy = archBaseY - y;
                if (dy >= ryIn || dy < 0) return 0;
                return Math.round(rxIn * Math.sqrt(Math.max(0, 1.0 - (dy * dy) / (ryIn * ryIn))));
            }

            function outerHalfAt(y) {
                // Плавный изгиб наружных каменных щек от плеч карниза к колоннам
                const t = Math.max(0, Math.min(1, (y - 11) / 30.0));
                return Math.round(98 - 22 * Math.pow(t, 0.72));
            }

            // 1. Мягкая пиксельная тень под сводом арки
            ctx.fillStyle = "rgba(18, 8, 4, 0.28)";
            ctx.fillRect(60, 46, 22, 2);
            ctx.fillRect(186, 46, 22, 2);
            ctx.fillRect(78, 44, 112, 2);

            // 2. Утопленное пергаментное окно циферблата (y=12..41)
            for (let y = 12; y <= 41; y++) {
                const ih = innerHalfAt(y);
                if (ih <= 0) continue;
                f(cx - ih, y, ih * 2, 1, u.pxParchment);

                // Световой отблеск над нижней полкой
                if (y === 39 || y === 40) {
                    f(cx - ih + 3, y, ih * 2 - 6, 1, u.pxParchmentLight);
                }

                // Мягкая верхняя/боковая тень от толщины каменного свода
                const dy = archBaseY - y;
                const dNorm = (ih > 0) ? 1.0 : 0.0;
                if (dNorm > 0 && y <= 18) {
                    f(cx - ih, y, ih * 2, 1, y <= 14 ? u.pxParchmentEdge : u.pxParchmentShade);
                } else {
                    const sh = y <= 24 ? 3 : 2;
                    f(cx - ih, y, sh, 1, u.pxParchmentShade);
                    f(cx + ih - sh, y, sh, 1, u.pxParchmentShade);
                }
            }

            // Лёгкий Bayer-дизеринг тени под сводом и зерна пергамента
            ctx.fillStyle = u.pxParchmentSpeck;
            ctx.globalAlpha = u.isDark ? 0.20 : 0.24;
            for (let y = 14; y <= 24; y++) {
                const ih = innerHalfAt(y);
                const thresh = 25 - y;
                for (let x = cx - ih + 2; x < cx + ih - 2; x += 2) {
                    const bx = (x + (y & 1)) & 3;
                    const by = y & 3;
                    if (u._bayer4[by * 4 + bx] < thresh) {
                        ctx.fillRect(x, y, 1, 1);
                    }
                }
            }
            ctx.globalAlpha = 1.0;

            // Нижний золотой порожек окна
            f(78, 41, 112, 1, u.pxBorderGold);
            f(84, 41, 100, 1, u.pxGoldRim);
            f(76, 42, 116, 1, u.pxStoneDark);
            f(76, 43, 116, 1, u.pxOutline);

            // 3. Каменные щёки моста (между наружной дугой и вырезом окна)
            for (let y = 11; y <= 41; y++) {
                const ih = innerHalfAt(y);
                const oh = outerHalfAt(y);
                const lStart = cx - oh;
                const lEnd = cx - ih;
                const rStart = cx + ih;
                const rEnd = cx + oh;

                // Заполнение основным камнем + ряды кладки
                const rowBand = Math.floor((y - 11) / 6);
                const isMortarH = ((y - 11) % 6) === 0;
                const baseCol = isMortarH ? u.pxStoneMid : ((rowBand % 2 === 0) ? u.pxStone : u.pxStoneMid);

                if (lEnd > lStart) {
                    f(lStart, y, lEnd - lStart, 1, baseCol);
                    // Вертикальные швы кладки слева
                    const jxL = lStart + 14 + (rowBand % 2) * 9;
                    if (jxL < lEnd - 7) f(jxL, y, 1, 1, u.pxStoneDark);
                    if (y >= 12 && y <= 38) f(lStart + 1, y, 2, 1, u.pxStoneLight);
                    f(lStart, y, 1, 1, u.pxOutline);
                    // Клинчатая дуга (voussoir ring, 6px вокруг выреза)
                    const vLen = Math.min(6, lEnd - lStart);
                    const angle = Math.atan2(archBaseY - y, Math.max(1, ih));
                    const seg = Math.floor(angle / 0.28);
                    const vCol = (seg % 2 === 0) ? u.pxStoneLight : u.pxStone;
                    if (vLen > 1) {
                        f(lEnd - vLen, y, vLen, 1, vCol);
                        f(lEnd - vLen, y, 1, 1, u.pxStoneDark);
                        f(lEnd - 2, y, 1, 1, u.pxStoneDark);
                        f(lEnd - 1, y, 1, 1, u.pxOutline);
                        // Тёмные радиальные швы между клиньями камней
                        if (Math.abs(angle - seg * 0.28) < 0.032) {
                            f(lEnd - vLen, y, vLen - 1, 1, u.pxOutlineSoft);
                        }
                    }
                }

                if (rEnd > rStart) {
                    f(rStart, y, rEnd - rStart, 1, baseCol);
                    // Вертикальные швы кладки справа
                    const jxR = rEnd - 15 - (rowBand % 2) * 9;
                    if (jxR > rStart + 7) f(jxR, y, 1, 1, u.pxStoneDark);
                    if (y >= 12 && y <= 38) f(rEnd - 3, y, 2, 1, u.pxStoneDark);
                    f(rEnd - 1, y, 1, 1, u.pxOutline);
                    // Клинчатая дуга справа
                    const vLen = Math.min(6, rEnd - rStart);
                    const angle = Math.atan2(archBaseY - y, Math.max(1, ih));
                    const seg = Math.floor(angle / 0.28);
                    const vCol = (seg % 2 === 0) ? u.pxStone : u.pxStoneMid;
                    if (vLen > 1) {
                        f(rStart, y, vLen, 1, vCol);
                        f(rStart + vLen - 1, y, 1, 1, u.pxStoneDark);
                        f(rStart + 1, y, 1, 1, u.pxStoneLight);
                        f(rStart, y, 1, 1, u.pxOutline);
                        if (Math.abs(angle - seg * 0.28) < 0.032) {
                            f(rStart + 1, y, vLen - 1, 1, u.pxOutlineSoft);
                        }
                    }
                }
            }

            // 4. Резные спиральные волюты в левой и правой каменных пазухах
            const volPal = {
                "S": u.pxStoneDark,
                "O": u.pxOutlineSoft,
                "L": u.pxStoneLight,
                "M": u.pxStoneMid,
                "D": u.pxStoneDeep,
                "G": u.pxBorderGold,
                "R": u.pxGoldRim
            };
            u.drawSprite(ctx, centerArch.sprVolute, 54, 15, volPal, false, false, 1);
            u.drawSprite(ctx, centerArch.sprVolute, 198, 15, volPal, true, false, 1);

            // Тонкая золотая внутренняя дуга-обводка по самому краю окна
            for (let y = 12; y <= 40; y++) {
                const ih = innerHalfAt(y);
                if (ih <= 0) continue;
                if ((y & 1) === 0 || y >= 34) {
                    f(cx - ih + 1, y, 1, 1, u.pxBorderGold);
                    f(cx + ih - 2, y, 1, 1, u.pxBorderGold);
                }
            }

            // 5. Верхний резной карниз и боковые кронштейны под фонари (y=3..11)
            // Боковые выносы (x=24..40 и x=228..244)
            f(24, 4, 220, 6, u.pxStone);
            f(24, 4, 220, 1, u.pxOutline);
            f(25, 5, 218, 1, u.pxStoneLight);
            f(25, 6, 218, 1, u.pxStoneLight);
            f(24, 8, 220, 1, u.pxStoneDark);
            f(24, 9, 220, 1, u.pxOutline);
            // Торцы выносов
            f(24, 4, 1, 6, u.pxOutline);
            f(243, 4, 1, 6, u.pxOutline);
            f(26, 10, 14, 1, u.pxStoneDark);
            f(228, 10, 14, 1, u.pxStoneDark);
            f(27, 11, 12, 1, u.pxOutline);
            f(229, 11, 12, 1, u.pxOutline);

            // Нижний ярус главного карниза
            f(34, 9, 200, 3, u.pxStoneMid);
            f(35, 10, 198, 1, u.pxStoneLight);
            f(34, 11, 200, 1, u.pxOutline);
            f(34, 9, 1, 3, u.pxOutline);
            f(233, 9, 1, 3, u.pxOutline);

            // Швы кладки вдоль карниза + декоративные зубчики-сухарики
            for (let bx = 46; bx < 222; bx += 18) {
                f(bx, 5, 1, 4, u.pxStoneDark);
                f(bx + 6, 9, 2, 1, u.pxStoneDeep);
            }
            // Маленькие золотые гвоздики-накладки на карнизе
            f(48, 6, 2, 2, u.pxGoldShadow); f(48, 6, 1, 1, u.pxGoldRim);
            f(218, 6, 2, 2, u.pxGoldShadow); f(218, 6, 1, 1, u.pxGoldRim);

            // 6. Центральный замковый камень-гребень (x=122..145, y=2..16)
            for (let y = 2; y <= 16; y++) {
                const inset = Math.floor(Math.max(0, y - 9) * 0.45);
                const kx = 122 + inset;
                const kw = 24 - inset * 2;
                f(kx, y, kw, 1, u.pxStone);
                f(kx, y, 1, 1, u.pxOutline);
                f(kx + kw - 1, y, 1, 1, u.pxOutline);
                if (y === 2 || y === 16) f(kx, y, kw, 1, u.pxOutline);
                else if (y === 3 || y === 4) f(kx + 1, y, kw - 2, 1, u.pxStoneLight);
                else if (y === 14 || y === 15) f(kx + 1, y, kw - 2, 1, u.pxStoneDark);
                else {
                    f(kx + 1, y, 2, 1, u.pxStoneLight);
                    f(kx + kw - 3, y, 2, 1, u.pxStoneDark);
                }
            }
            // Тень замкового камня на пергаменте
            f(126, 17, 16, 1, u.pxParchmentEdge);
            // Рельефная золотая эмблема-ромб на замковом камне
            f(133, 6, 2, 1, u.pxOutline);
            f(132, 7, 4, 3, u.pxOutline);
            f(133, 10, 2, 1, u.pxOutline);
            f(133, 7, 2, 3, u.pxBorderGold);
            f(132, 8, 4, 1, u.pxGoldRim);
            f(133, 8, 1, 1, "#fffbe0");

            // 7. Две ступенчатые каменные колонны-консоли (y=41..80)
            function drawPillar(px0, isLeftSide) {
                // Капитель (24px)
                f(px0, 41, 24, 6, u.pxStone);
                f(px0, 41, 24, 1, u.pxOutline);
                f(px0, 46, 24, 1, u.pxOutline);
                f(px0, 41, 1, 6, u.pxOutline);
                f(px0 + 23, 41, 1, 6, u.pxOutline);
                f(px0 + 1, 42, 22, 1, u.pxStoneLight);
                f(px0 + 1, 45, 22, 1, u.pxStoneDark);
                // Рельефное тело (20px, y=47..59)
                f(px0 + 2, 47, 20, 13, u.pxStone);
                f(px0 + 2, 47, 1, 13, u.pxOutline);
                f(px0 + 21, 47, 1, 13, u.pxOutline);
                f(px0 + 3, 47, 2, 12, u.pxStoneLight);
                f(px0 + 19, 47, 2, 12, u.pxStoneDark);
                f(px0 + 2, 59, 20, 1, u.pxOutline);
                // Горизонтальная трещинка / шов
                f(px0 + 5, 53, 14, 1, u.pxStoneMid);
                // 2 латунные заклёпки
                f(px0 + 6, 49, 3, 3, u.pxGoldShadow);
                f(px0 + 6, 49, 2, 2, u.pxBorderGold);
                f(px0 + 6, 49, 1, 1, u.pxGoldRim);
                f(px0 + 15, 49, 3, 3, u.pxGoldShadow);
                f(px0 + 15, 49, 2, 2, u.pxBorderGold);
                f(px0 + 15, 49, 1, 1, u.pxGoldRim);
                // Нижняя золотая полоска
                f(px0 + 3, 56, 18, 1, u.pxBorderGold);
                f(px0 + 3, 57, 18, 1, u.pxGoldShadow);
                // Ярус 1 (16px, y=60..66)
                f(px0 + 4, 60, 16, 7, u.pxStoneMid);
                f(px0 + 4, 60, 1, 7, u.pxOutline);
                f(px0 + 19, 60, 1, 7, u.pxOutline);
                f(px0 + 5, 60, 2, 6, u.pxStoneLight);
                f(px0 + 17, 60, 2, 6, u.pxStoneDark);
                f(px0 + 4, 66, 16, 1, u.pxOutline);
                // Ярус 2 (12px, y=67..71)
                f(px0 + 6, 67, 12, 5, u.pxStoneDark);
                f(px0 + 6, 67, 1, 5, u.pxOutline);
                f(px0 + 17, 67, 1, 5, u.pxOutline);
                f(px0 + 7, 67, 2, 4, u.pxStone);
                f(px0 + 6, 71, 12, 1, u.pxOutline);
                // Ступенчатый конический наконечник (y=72..80)
                f(px0 + 8, 72, 8, 3, u.pxStoneDark);
                f(px0 + 7, 72, 1, 3, u.pxOutline);
                f(px0 + 16, 72, 1, 3, u.pxOutline);
                f(px0 + 9, 75, 6, 2, u.pxStoneDeep);
                f(px0 + 8, 75, 1, 2, u.pxOutline);
                f(px0 + 15, 75, 1, 2, u.pxOutline);
                f(px0 + 10, 77, 4, 2, u.pxStoneDeep);
                f(px0 + 11, 79, 2, 2, u.pxOutline);
                // Тёплый рефлекс от фонаря на внешней грани колонны
                const rimX = isLeftSide ? (px0 + 3) : (px0 + 20);
                ctx.fillStyle = u.pxLanternGlow;
                ctx.globalAlpha = 0.55;
                ctx.fillRect(rimX, 48, 1, 9);
                ctx.fillRect(isLeftSide ? (px0 + 5) : (px0 + 18), 61, 1, 4);
                ctx.globalAlpha = 1.0;
            }
            drawPillar(58, true);
            drawPillar(186, false);

            // 8. Кованые фонарики на звеньях цепи (слева x=32, справа x=236)
            function drawLanternAssembly(lcx) {
                // Крюк-кольцо под кронштейном карниза
                f(lcx - 1, 11, 3, 2, u.pxIron);
                f(lcx, 11, 1, 1, u.pxIronLight);
                // Звенья железной цепи (y=13..42)
                for (let cy = 13; cy <= 41; cy += 4) {
                    f(lcx - 1, cy, 3, 3, u.pxOutline);
                    f(lcx, cy + 1, 1, 1, u.pxIronLight);
                    f(lcx, cy + 3, 1, 1, u.pxIron);
                }
                // Кольцо подвеса
                f(lcx - 1, 43, 3, 2, u.pxIron);
                f(lcx, 43, 1, 1, u.pxIronLight);
                // Пирамидальная кованая крышка
                f(lcx - 1, 45, 3, 1, u.pxOutline);
                f(lcx - 3, 46, 7, 1, u.pxOutline);
                f(lcx - 2, 46, 5, 1, u.pxIronLight);
                f(lcx - 5, 47, 11, 2, u.pxOutline);
                f(lcx - 4, 47, 9, 1, u.pxIron);
                f(lcx - 3, 47, 4, 1, u.pxIronLight);
                // Стеклянная колба с коваными решётками и пламенем
                f(lcx - 4, 49, 9, 8, u.pxOutline);
                f(lcx - 3, 49, 7, 8, u.pxLanternAmber);
                f(lcx - 2, 50, 5, 6, u.pxLanternGlow);
                f(lcx - 1, 51, 3, 4, u.pxLanternCore);
                f(lcx, 52, 1, 2, "#ffffff");
                // Вертикальная центральная перемычка фонаря
                f(lcx - 4, 49, 1, 8, u.pxIron);
                f(lcx + 4, 49, 1, 8, u.pxIron);
                // Основание и каплевидный наконечник
                f(lcx - 5, 57, 11, 2, u.pxOutline);
                f(lcx - 4, 57, 9, 1, u.pxIron);
                f(lcx - 3, 59, 7, 1, u.pxOutline);
                f(lcx - 1, 60, 3, 1, u.pxIron);
                f(lcx, 61, 1, 2, u.pxOutline);
            }
            drawLanternAssembly(32);
            drawLanternAssembly(236);

            // 9. Осенняя листва, мох и ягоды на плечах арки (y >= 0, ничего не режется)
            u.drawMossTuft(ctx, 46, 1, false);
            u.drawMossTuft(ctx, 90, 0, true);
            u.drawMossTuft(ctx, 166, 0, false);
            u.drawMossTuft(ctx, 206, 1, true);

            u.drawAutumnLeaf(ctx, 24, 0, "orange", false, false);
            u.drawAutumnLeaf(ctx, 35, 1, "red", true, false);
            u.drawSmallLeaf(ctx, 50, 0, "gold", false, false);
            u.drawSmallLeaf(ctx, 16, 4, "orange", true, false);
            u.drawBerryDrop(ctx, 43, 8, false);

            u.drawAutumnLeaf(ctx, 232, 0, "orange", true, false);
            u.drawAutumnLeaf(ctx, 221, 1, "red", false, false);
            u.drawSmallLeaf(ctx, 209, 0, "gold", true, false);
            u.drawSmallLeaf(ctx, 242, 4, "orange", false, false);
            u.drawBerryDrop(ctx, 217, 8, true);

            // 10. Свисающие плети плюща и капли росы (не перекрывают текст времени)
            function drawDew(dx, dy) {
                f(dx, dy, 2, 1, u.pxOutline);
                f(dx - 1, dy + 1, 4, 2, u.pxOutline);
                f(dx, dy + 3, 2, 1, u.pxOutline);
                f(dx, dy + 1, 2, 2, u.pxDew);
                f(dx, dy + 1, 1, 1, u.pxDewLight);
            }

            // Левая плеть вдоль края окна
            const leftVine = [
                [95, 4], [94, 6], [93, 9], [92, 12], [90, 15], [89, 18],
                [88, 22], [87, 26], [88, 30], [87, 34], [86, 38], [85, 42], [84, 46]
            ];
            for (let i = 0; i < leftVine.length; i++) {
                f(leftVine[i][0], leftVine[i][1], 2, 3, i % 3 === 0 ? u.pxMossDark : u.pxBranch);
                f(leftVine[i][0], leftVine[i][1], 1, 2, u.pxMossLight);
            }
            u.drawSmallLeaf(ctx, 84, 14, "green", true, false);
            u.drawSmallLeaf(ctx, 90, 23, "green", false, true);
            u.drawSmallLeaf(ctx, 81, 35, "gold", true, true);
            drawDew(84, 49);

            // Правая плеть, спускающаяся мимо полки к колонне
            const rightVine = [
                [172, 4], [173, 7], [174, 10], [175, 13], [176, 17], [175, 21],
                [174, 25], [175, 29], [176, 33], [177, 37], [176, 41], [175, 45],
                [176, 49], [177, 53]
            ];
            for (let i = 0; i < rightVine.length; i++) {
                f(rightVine[i][0], rightVine[i][1], 2, 4, i % 3 === 0 ? u.pxMossDark : u.pxBranch);
                f(rightVine[i][0], rightVine[i][1], 1, 2, u.pxMossLight);
            }
            u.drawSmallLeaf(ctx, 176, 13, "green", false, false);
            u.drawSmallLeaf(ctx, 168, 25, "green", true, true);
            u.drawSmallLeaf(ctx, 177, 34, "green", false, true);
            u.drawSmallLeaf(ctx, 170, 45, "orange", true, true);
            drawDew(176, 57);

            // Тонкий побег на внешней левой колонне
            const pVine = [[60, 44], [61, 47], [60, 51], [61, 55], [60, 59]];
            for (let i = 0; i < pVine.length; i++) {
                f(pVine[i][0], pVine[i][1], 1, 3, u.pxMoss);
            }
            u.drawSmallLeaf(ctx, 54, 52, "green", true, true);
            drawDew(60, 62);
        }
    }

    // Мягкий золотой блик под часами при наведении
    Rectangle {
        visible: !centerArch.ui.perfMode && centerArch.containsPointer
        anchors.horizontalCenter: parent.horizontalCenter
        y: 19
        width: 82
        height: 20
        radius: 10
        color: Qt.alpha(centerArch.ui.pxLanternGlow, 0.24)
    }

    // Пиксельная луна / солнце + часы в арочном окне
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 21
        spacing: 6

        Canvas {
            id: timeEmblem
            anchors.verticalCenter: parent.verticalCenter
            width: 15
            height: 15
            renderStrategy: Canvas.Cooperative

            readonly property bool dayFlag: centerArch.isDaytime
            readonly property bool darkFlag: centerArch.ui.isDark
            onDayFlagChanged: requestPaint()
            onDarkFlagChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: centerArch.drawTimeEmblem(getContext("2d"), width, height, dayFlag)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: centerArch.timeStr
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: centerArch.ui.uiFontMono
            font.pixelSize: centerArch.ui.fs14
            font.bold: true
            color: centerArch.ui.pxInk
        }
    }

    // Интерактивная зона (верхняя арка и колонны, без воровства кликов у прозрачных полей)
    MouseArea {
        x: 24
        y: 0
        width: parent.width - 48
        height: 62
        hoverEnabled: false
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) SystemState.toggleDashboard();
            else if (mouse.button === Qt.MiddleButton) SystemState.runDevxWall();
            else SystemState.toggleControlCenter();
        }
    }
}