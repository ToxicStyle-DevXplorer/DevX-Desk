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
    height: 72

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

        // Левый фонарь (центр пламени x=32, y=48)
        Rectangle {
            x: 11; y: 27; width: 42; height: 42; radius: 21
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
            x: 20; y: 36; width: 24; height: 24; radius: 12
            color: centerArch.ui.pxLanternGlow
            opacity: 0.30
            SequentialAnimation on opacity {
                running: centerArch.barWindow.shown && !centerArch.ui.perfMode
                loops: Animation.Infinite
                NumberAnimation { to: 0.19; duration: 1150; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.38; duration: 1150; easing.type: Easing.InOutSine }
            }
        }

        // Правый фонарь (центр пламени x=236, y=48)
        Rectangle {
            x: 215; y: 27; width: 42; height: 42; radius: 21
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
            x: 224; y: 36; width: 24; height: 24; radius: 12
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
                const t = Math.max(0, Math.min(1, (y - 11) / 30.0));
                return Math.round(98 - 22 * Math.pow(t, 0.72));
            }

            // 1. Мягкая пиксельная тень под сводом арки
            ctx.fillStyle = "rgba(18, 8, 4, 0.28)";
            ctx.fillRect(60, 45, 22, 2);
            ctx.fillRect(186, 45, 22, 2);
            ctx.fillRect(78, 44, 112, 2);

            // 2. Утопленное пергаментное окно циферблата (y=12..41)
            for (let y = 12; y <= 41; y++) {
                const ih = innerHalfAt(y);
                if (ih <= 0) continue;
                f(cx - ih, y, ih * 2, 1, u.pxParchment);

                if (y === 39 || y === 40) {
                    f(cx - ih + 3, y, ih * 2 - 6, 1, u.pxParchmentLight);
                }

                if (y <= 18) {
                    f(cx - ih, y, ih * 2, 1, y <= 14 ? u.pxParchmentEdge : u.pxParchmentShade);
                } else {
                    const sh = y <= 24 ? 3 : 2;
                    f(cx - ih, y, sh, 1, u.pxParchmentShade);
                    f(cx + ih - sh, y, sh, 1, u.pxParchmentShade);
                }
            }

            // Bayer-дизеринг тени под сводом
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

            // 3. Каменные щёки моста
            for (let y = 11; y <= 41; y++) {
                const ih = innerHalfAt(y);
                const oh = outerHalfAt(y);
                const lStart = cx - oh;
                const lEnd = cx - ih;
                const rStart = cx + ih;
                const rEnd = cx + oh;

                const rowBand = Math.floor((y - 11) / 6);
                const isMortarH = ((y - 11) % 6) === 0;
                const baseCol = isMortarH ? u.pxStoneMid : ((rowBand % 2 === 0) ? u.pxStone : u.pxStoneMid);

                if (lEnd > lStart) {
                    f(lStart, y, lEnd - lStart, 1, baseCol);
                    const jxL = lStart + 14 + (rowBand % 2) * 9;
                    if (jxL < lEnd - 7) f(jxL, y, 1, 1, u.pxStoneDark);
                    if (y >= 12 && y <= 38) f(lStart + 1, y, 2, 1, u.pxStoneLight);
                    f(lStart, y, 1, 1, u.pxOutline);

                    const vLen = Math.min(6, lEnd - lStart);
                    const angle = Math.atan2(archBaseY - y, Math.max(1, ih));
                    const seg = Math.floor(angle / 0.28);
                    const vCol = (seg % 2 === 0) ? u.pxStoneLight : u.pxStone;
                    if (vLen > 1) {
                        f(lEnd - vLen, y, vLen, 1, vCol);
                        f(lEnd - vLen, y, 1, 1, u.pxStoneDark);
                        f(lEnd - 2, y, 1, 1, u.pxStoneDark);
                        f(lEnd - 1, y, 1, 1, u.pxOutline);
                        if (Math.abs(angle - seg * 0.28) < 0.032) {
                            f(lEnd - vLen, y, vLen - 1, 1, u.pxOutlineSoft);
                        }
                    }
                }

                if (rEnd > rStart) {
                    f(rStart, y, rEnd - rStart, 1, baseCol);
                    const jxR = rEnd - 15 - (rowBand % 2) * 9;
                    if (jxR > rStart + 7) f(jxR, y, 1, 1, u.pxStoneDark);
                    if (y >= 12 && y <= 38) f(rEnd - 3, y, 2, 1, u.pxStoneDark);
                    f(rEnd - 1, y, 1, 1, u.pxOutline);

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

            // 4. Резные спиральные волюты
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

            for (let y = 12; y <= 40; y++) {
                const ih = innerHalfAt(y);
                if (ih <= 0) continue;
                if ((y & 1) === 0 || y >= 34) {
                    f(cx - ih + 1, y, 1, 1, u.pxBorderGold);
                    f(cx + ih - 2, y, 1, 1, u.pxBorderGold);
                }
            }

            // 5. Верхний резной карниз и боковые кронштейны (y=4..11)
            f(24, 4, 220, 6, u.pxStone);
            f(24, 4, 220, 1, u.pxOutline);
            f(25, 5, 218, 2, u.pxStoneLight);
            f(24, 8, 220, 1, u.pxStoneDark);
            f(24, 9, 220, 1, u.pxOutline);
            f(24, 4, 1, 6, u.pxOutline);
            f(243, 4, 1, 6, u.pxOutline);
            f(26, 10, 14, 1, u.pxStoneDark);
            f(228, 10, 14, 1, u.pxStoneDark);
            f(27, 11, 12, 1, u.pxOutline);
            f(229, 11, 12, 1, u.pxOutline);

            f(34, 9, 200, 3, u.pxStoneMid);
            f(35, 10, 198, 1, u.pxStoneLight);
            f(34, 11, 200, 1, u.pxOutline);
            f(34, 9, 1, 3, u.pxOutline);
            f(233, 9, 1, 3, u.pxOutline);

            for (let bx = 46; bx < 222; bx += 18) {
                f(bx, 5, 1, 4, u.pxStoneDark);
                f(bx + 6, 9, 2, 1, u.pxStoneDeep);
            }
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
            f(126, 17, 16, 1, u.pxParchmentEdge);
            f(133, 6, 2, 1, u.pxOutline);
            f(132, 7, 4, 3, u.pxOutline);
            f(133, 10, 2, 1, u.pxOutline);
            f(133, 7, 2, 3, u.pxBorderGold);
            f(132, 8, 4, 1, u.pxGoldRim);
            f(133, 8, 1, 1, "#fffbe0");

            // 7. Компактные ступенчатые каменные колонны-консоли (y=41..64 — на 16px короче)
            function drawPillar(px0, isLeftSide) {
                // Капитель (y=41..45)
                f(px0, 41, 24, 5, u.pxStone);
                f(px0, 41, 24, 1, u.pxOutline);
                f(px0, 45, 24, 1, u.pxOutline);
                f(px0, 41, 1, 5, u.pxOutline);
                f(px0 + 23, 41, 1, 5, u.pxOutline);
                f(px0 + 1, 42, 22, 1, u.pxStoneLight);
                f(px0 + 1, 44, 22, 1, u.pxStoneDark);

                // Компактное тело с заклёпками и золотой полосой (y=46..54)
                f(px0 + 2, 46, 20, 9, u.pxStone);
                f(px0 + 2, 46, 1, 9, u.pxOutline);
                f(px0 + 21, 46, 1, 9, u.pxOutline);
                f(px0 + 3, 46, 2, 8, u.pxStoneLight);
                f(px0 + 19, 46, 2, 8, u.pxStoneDark);
                f(px0 + 2, 54, 20, 1, u.pxOutline);

                // 2 латунные заклёпки
                f(px0 + 6, 48, 3, 3, u.pxGoldShadow);
                f(px0 + 6, 48, 2, 2, u.pxBorderGold);
                f(px0 + 6, 48, 1, 1, u.pxGoldRim);
                f(px0 + 15, 48, 3, 3, u.pxGoldShadow);
                f(px0 + 15, 48, 2, 2, u.pxBorderGold);
                f(px0 + 15, 48, 1, 1, u.pxGoldRim);

                // Нижняя золотая полоска
                f(px0 + 3, 52, 18, 1, u.pxBorderGold);
                f(px0 + 3, 53, 18, 1, u.pxGoldShadow);

                // Ярус 1 (y=55..59)
                f(px0 + 5, 55, 14, 5, u.pxStoneMid);
                f(px0 + 5, 55, 1, 5, u.pxOutline);
                f(px0 + 18, 55, 1, 5, u.pxOutline);
                f(px0 + 6, 55, 2, 4, u.pxStoneLight);
                f(px0 + 16, 55, 2, 4, u.pxStoneDark);
                f(px0 + 5, 59, 14, 1, u.pxOutline);

                // Короткий конический наконечник (y=60..64)
                f(px0 + 8, 60, 8, 2, u.pxStoneDark);
                f(px0 + 7, 60, 1, 2, u.pxOutline);
                f(px0 + 16, 60, 1, 2, u.pxOutline);
                f(px0 + 10, 62, 4, 2, u.pxStoneDeep);
                f(px0 + 9, 62, 1, 2, u.pxOutline);
                f(px0 + 14, 62, 1, 2, u.pxOutline);
                f(px0 + 11, 64, 2, 1, u.pxOutline);

                // Тёплый рефлекс от фонаря
                const rimX = isLeftSide ? (px0 + 3) : (px0 + 20);
                ctx.fillStyle = u.pxLanternGlow;
                ctx.globalAlpha = 0.55;
                ctx.fillRect(rimX, 47, 1, 6);
                ctx.fillRect(isLeftSide ? (px0 + 6) : (px0 + 17), 56, 1, 3);
                ctx.globalAlpha = 1.0;
            }
            drawPillar(58, true);
            drawPillar(186, false);

            // 8. Кованые фонарики на укороченных цепях (слева x=32, справа x=236)
            function drawLanternAssembly(lcx) {
                f(lcx - 1, 11, 3, 2, u.pxIron);
                f(lcx, 11, 1, 1, u.pxIronLight);
                for (let cy = 13; cy <= 37; cy += 4) {
                    f(lcx - 1, cy, 3, 3, u.pxOutline);
                    f(lcx, cy + 1, 1, 1, u.pxIronLight);
                    f(lcx, cy + 3, 1, 1, u.pxIron);
                }
                f(lcx - 1, 39, 3, 2, u.pxIron);
                f(lcx, 39, 1, 1, u.pxIronLight);

                f(lcx - 1, 41, 3, 1, u.pxOutline);
                f(lcx - 3, 42, 7, 1, u.pxOutline);
                f(lcx - 2, 42, 5, 1, u.pxIronLight);
                f(lcx - 5, 43, 11, 2, u.pxOutline);
                f(lcx - 4, 43, 9, 1, u.pxIron);
                f(lcx - 3, 43, 4, 1, u.pxIronLight);

                f(lcx - 4, 45, 9, 8, u.pxOutline);
                f(lcx - 3, 45, 7, 8, u.pxLanternAmber);
                f(lcx - 2, 46, 5, 6, u.pxLanternGlow);
                f(lcx - 1, 47, 3, 4, u.pxLanternCore);
                f(lcx, 48, 1, 2, "#ffffff");
                f(lcx - 4, 45, 1, 8, u.pxIron);
                f(lcx + 4, 45, 1, 8, u.pxIron);

                f(lcx - 5, 53, 11, 2, u.pxOutline);
                f(lcx - 4, 53, 9, 1, u.pxIron);
                f(lcx - 3, 55, 7, 1, u.pxOutline);
                f(lcx - 1, 56, 3, 1, u.pxIron);
                f(lcx, 57, 1, 2, u.pxOutline);
            }
            drawLanternAssembly(32);
            drawLanternAssembly(236);

            // 9. Пышная осенняя листва, мох и ягоды по плечам и карнизу арки
            u.drawMossTuft(ctx, 44, 1, false);
            u.drawMossTuft(ctx, 76, 1, true);
            u.drawMossTuft(ctx, 102, 0, false);
            u.drawMossTuft(ctx, 156, 0, true);
            u.drawMossTuft(ctx, 182, 1, false);
            u.drawMossTuft(ctx, 212, 1, true);

            // Левое плечо и верхний левый гребень
            u.drawAutumnLeaf(ctx, 18, 1, "red", true, false);
            u.drawAutumnLeaf(ctx, 28, 0, "orange", false, false);
            u.drawAutumnLeaf(ctx, 39, 1, "gold", true, false);
            u.drawAutumnLeaf(ctx, 56, 0, "orange", false, false);
            u.drawSmallLeaf(ctx, 68, 0, "red", false, false);
            u.drawSmallLeaf(ctx, 88, 1, "gold", true, false);
            u.drawAutumnLeaf(ctx, 108, 0, "orange", false, false);
            u.drawSmallLeaf(ctx, 14, 5, "gold", true, false);
            u.drawBerryDrop(ctx, 43, 8, false);
            u.drawBerryDrop(ctx, 69, 9, true);

            // Правое плечо и верхний правый гребень
            u.drawAutumnLeaf(ctx, 238, 1, "red", false, false);
            u.drawAutumnLeaf(ctx, 228, 0, "orange", true, false);
            u.drawAutumnLeaf(ctx, 217, 1, "gold", false, false);
            u.drawAutumnLeaf(ctx, 200, 0, "orange", true, false);
            u.drawSmallLeaf(ctx, 190, 0, "red", true, false);
            u.drawSmallLeaf(ctx, 170, 1, "gold", false, false);
            u.drawAutumnLeaf(ctx, 148, 0, "orange", true, false);
            u.drawSmallLeaf(ctx, 244, 5, "gold", false, false);
            u.drawBerryDrop(ctx, 216, 8, true);
            u.drawBerryDrop(ctx, 190, 9, false);

            // 10. Компактные свисающие плети плюща и капли росы
            function drawDew(dx, dy) {
                f(dx, dy, 2, 1, u.pxOutline);
                f(dx - 1, dy + 1, 4, 2, u.pxOutline);
                f(dx, dy + 3, 2, 1, u.pxOutline);
                f(dx, dy + 1, 2, 2, u.pxDew);
                f(dx, dy + 1, 1, 1, u.pxDewLight);
            }

            const leftVine = [
                [95, 4], [94, 6], [93, 9], [92, 12], [90, 15], [89, 18],
                [88, 22], [87, 26], [88, 30], [87, 34], [86, 38], [85, 42]
            ];
            for (let i = 0; i < leftVine.length; i++) {
                f(leftVine[i][0], leftVine[i][1], 2, 3, i % 3 === 0 ? u.pxMossDark : u.pxBranch);
                f(leftVine[i][0], leftVine[i][1], 1, 2, u.pxMossLight);
            }
            u.drawSmallLeaf(ctx, 84, 14, "green", true, false);
            u.drawSmallLeaf(ctx, 90, 23, "green", false, true);
            u.drawSmallLeaf(ctx, 81, 34, "gold", true, true);
            drawDew(85, 45);

            const rightVine = [
                [172, 4], [173, 7], [174, 10], [175, 13], [176, 17], [175, 21],
                [174, 25], [175, 29], [176, 33], [177, 37], [176, 41], [175, 45]
            ];
            for (let i = 0; i < rightVine.length; i++) {
                f(rightVine[i][0], rightVine[i][1], 2, 4, i % 3 === 0 ? u.pxMossDark : u.pxBranch);
                f(rightVine[i][0], rightVine[i][1], 1, 2, u.pxMossLight);
            }
            u.drawSmallLeaf(ctx, 176, 13, "green", false, false);
            u.drawSmallLeaf(ctx, 168, 25, "green", true, true);
            u.drawSmallLeaf(ctx, 177, 34, "green", false, true);
            u.drawSmallLeaf(ctx, 170, 42, "orange", true, true);
            drawDew(175, 49);

            // Короткий побег на левой колонне
            const pVine = [[60, 44], [61, 47], [60, 50], [61, 53]];
            for (let i = 0; i < pVine.length; i++) {
                f(pVine[i][0], pVine[i][1], 1, 3, u.pxMoss);
            }
            u.drawSmallLeaf(ctx, 54, 48, "green", true, true);
            drawDew(60, 55);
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

    MouseArea {
        x: 24
        y: 0
        width: parent.width - 48
        height: 58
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