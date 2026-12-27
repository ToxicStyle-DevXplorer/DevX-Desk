pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: vinesRoot
    required property var barWindow
    required property Item leftItem
    required property Item centerItem
    required property Item rightItem
    readonly property var ui: barWindow.ui

    // Управляемый флаг из style.json ("layout.bar.vines": true/false)
    readonly property bool showVines: Boolean(ui.cfgShowVines)
    readonly property bool darkFlag: ui.isDark

    // Концы веток прячутся на 12px глубже краёв рамок и карниза (0 зазоров)
    readonly property int leftEdgeX: Math.round(leftItem.x + leftItem.width - 26)
    readonly property int centerLeftX: Math.round(centerItem.x + 36)
    readonly property int centerRightX: Math.round(centerItem.x + centerItem.width - 36)
    readonly property int rightEdgeX: Math.round(rightItem.x + 26)

    anchors.left: parent.left
    anchors.right: parent.right
    y: barWindow.shown ? 0 : barWindow.hiddenY
    height: 76
    visible: showVines && !ui.perfMode

    Behavior on y {
        enabled: !vinesRoot.ui.perfMode
        NumberAnimation { duration: vinesRoot.ui.uiDur(210); easing.type: vinesRoot.ui.uiEaseStd }
    }

    onLeftEdgeXChanged: repaintDebounce.restart()
    onCenterLeftXChanged: repaintDebounce.restart()
    onCenterRightXChanged: repaintDebounce.restart()
    onRightEdgeXChanged: repaintDebounce.restart()
    onWidthChanged: repaintDebounce.restart()
    onDarkFlagChanged: repaintDebounce.restart()
    onVisibleChanged: if (visible) repaintDebounce.restart()

    Component.onCompleted: {
        if (visible) repaintDebounce.restart();
    }

    Component.onDestruction: {
        repaintDebounce.stop();
    }

    Timer {
        id: repaintDebounce
        interval: 32
        repeat: false
        onTriggered: if (vinesRoot.visible) vinesCanvas.requestPaint()
    }

    Canvas {
        id: vinesCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.imageSmoothingEnabled = false;
            if (!vinesRoot.visible || width <= 0 || height <= 0) return;

            const u = vinesRoot.ui;

            function f(x, y, rw, rh, col) {
                if (rw <= 0 || rh <= 0) return;
                ctx.fillStyle = col;
                ctx.fillRect(x, y, rw, rh);
            }

            function drawDew(dx, dy) {
                if (dy > 69) return;
                f(dx, dy, 2, 1, u.pxOutline);
                f(dx - 1, dy + 1, 4, 2, u.pxOutline);
                f(dx, dy + 3, 2, 1, u.pxOutline);
                f(dx, dy + 1, 2, 2, u.pxDew);
                f(dx, dy + 1, 1, 1, u.pxDewLight);
            }

            function paintSpan(xStart, xEnd, isLeftSide) {
                const spanW = Math.floor(xEnd - xStart);
                if (spanW < 48) return;

                const seed = isLeftSide ? 0x51a7c3 : 0x9b2e71;
                const waves = Math.max(1, Math.round(spanW / 245));
                const ampMain = Math.min(11, Math.max(5, Math.round(spanW * 0.022)));
                const phase = isLeftSide ? 0.35 : 1.15;

                function hash01(n) {
                    let h = Math.imul((n | 0) ^ seed, 0x27d4eb2d);
                    h = Math.imul(h ^ (h >>> 15), 0x85ebca6b);
                    return ((h ^ (h >>> 13)) >>> 0) / 4294967296.0;
                }

                // Высота основной толстой ветки и второй переплетённой лозы
                function mainY(dx) {
                    const t = dx / spanW;
                    const base = isLeftSide ? (14 * (1 - t) + 9 * t) : (9 * (1 - t) + 14 * t);
                    const sag = ampMain * Math.sin(Math.PI * t);
                    const wave = 4.2 * Math.sin(t * Math.PI * 2 * waves + phase);
                    const gnarl = 1.2 * Math.sin(dx * 0.11 + (isLeftSide ? 0.0 : 2.1));
                    return Math.max(6, Math.min(31, Math.round(base + sag + wave + gnarl)));
                }

                function secArg(dx) {
                    const t = dx / spanW;
                    return t * Math.PI * 2 * (waves + 0.5) + phase + 0.7;
                }

                function secY(dx) {
                    const t = dx / spanW;
                    const base = isLeftSide ? (11 * (1 - t) + 13 * t) : (13 * (1 - t) + 11 * t);
                    const sag = ampMain * 0.88 * Math.sin(Math.PI * t);
                    const braid = 6.2 * Math.sin(secArg(dx));
                    return Math.max(5, Math.min(35, Math.round(base + sag - braid)));
                }

                function drawSecSlice(dx, onlyFront) {
                    const front = Math.sin(secArg(dx)) >= 0;
                    if (front !== onlyFront) return;
                    const x = xStart + dx;
                    const y = secY(dx);
                    f(x, y - 2, 1, 1, u.pxOutline);
                    f(x, y - 1, 1, 1, u.pxBranchLight);
                    f(x, y,     1, 1, u.pxBranch);
                    f(x, y + 1, 1, 1, u.pxBranchDark);
                    f(x, y + 2, 1, 1, u.pxOutline);
                }

                // 1. Мягкая пиксельная тень под основной веткой
                ctx.fillStyle = "rgba(18, 8, 4, 0.22)";
                for (let dx = 0; dx <= spanW; dx += 2) {
                    ctx.fillRect(xStart + dx, mainY(dx) + 5, 2, 2);
                }

                // 2. Дальние листья за ветками
                for (let dx = 22; dx < spanW - 22; dx += 48) {
                    const r = hash01(dx + 7);
                    const my = mainY(dx);
                    if (r < 0.48) {
                        u.drawSmallLeaf(ctx, xStart + dx, my - 5, r < 0.22 ? "red" : "green", r > 0.25, false);
                    }
                }

                // 3. Задние сегменты переплетённой лозы
                for (let dx = 0; dx <= spanW; dx++) {
                    drawSecSlice(dx, false);
                }

                // 4. Основная толстая ветка (5-6px, кора, блик, тень, сучки)
                for (let dx = 0; dx <= spanW; dx++) {
                    const x = xStart + dx;
                    const y = mainY(dx);
                    const swell = Math.abs(Math.sin(dx * 0.045 + phase)) > 0.82 ? 1 : 0;
                    const top = y - 3;
                    const bot = y + 3 + swell;

                    f(x, top, 1, 1, u.pxOutline);
                    f(x, top + 1, 1, 1, ((dx + Math.round(hash01(dx) * 3)) % 5 === 0) ? u.pxBranch : u.pxBranchLight);
                    f(x, top + 2, 1, bot - top - 3, u.pxBranch);
                    f(x, bot - 1, 1, 1, u.pxBranchDark);
                    f(x, bot, 1, 1, u.pxOutline);

                    // Тёмные штрихи текстуры коры
                    if ((dx % 9 === 0) && hash01(dx + 19) > 0.42) {
                        f(x, top + 2, 1, 1, u.pxBranchDark);
                        if (dx + 1 <= spanW) f(x + 1, top + 2, 1, 1, u.pxBranchDark);
                    }
                }

                // 5. Передние сегменты переплетённой лозы (честный перехлёст)
                for (let dx = 0; dx <= spanW; dx++) {
                    drawSecSlice(dx, true);
                }

                // 6. Ковры и свисающие «бороды» мха
                for (let dx = 18; dx < spanW - 18; dx += 42) {
                    const r = hash01(dx + 101);
                    if (r < 0.58) {
                        const my = mainY(dx);
                        u.drawMossTuft(ctx, xStart + dx - 4, my - 5, r < 0.28);
                        if (r < 0.34) {
                            const strands = 3 + Math.floor(hash01(dx + 131) * 3);
                            for (let s = 0; s < strands; s++) {
                                const sx = xStart + dx + s * 3 - 3;
                                const len = 4 + Math.floor(hash01(dx + s * 17 + 5) * 10);
                                const sy0 = mainY(Math.max(0, Math.min(spanW, sx - xStart))) + 3;
                                for (let k = 0; k < len; k++) {
                                    const col = k === 0 ? u.pxMossLight : (k < len - 2 ? u.pxMoss : u.pxMossDark);
                                    f(sx, sy0 + k, 1, 1, col);
                                    if (k === len - 1) f(sx, sy0 + k + 1, 1, 1, u.pxOutline);
                                }
                            }
                        }
                    }
                }

                // 7. Провисающие тонкие плети с каплями росы и мелкими листиками
                for (let dx = 36; dx < spanW - 36; dx += 78) {
                    const r = hash01(dx + 211);
                    if (r < 0.62) {
                        const vx = xStart + dx + Math.round((r - 0.3) * 14);
                        const sy = mainY(Math.max(0, Math.min(spanW, vx - xStart))) + 3;
                        const dropLen = 12 + Math.floor(hash01(dx + 241) * 16);
                        let cxv = vx;
                        for (let k = 0; k < dropLen; k++) {
                            if (k > 0 && k % 5 === 0) cxv += (hash01(dx + k * 7) > 0.5 ? 1 : -1);
                            f(cxv, sy + k, 1, 1, k % 3 === 0 ? u.pxMoss : u.pxBranch);
                            if (k === 6 && r < 0.35) {
                                u.drawSmallLeaf(ctx, cxv - 3, sy + k - 1, "green", r < 0.17, true);
                            }
                        }
                        if (r < 0.42) drawDew(cxv, sy + dropLen);
                        else u.drawBerryDrop(ctx, cxv - 3, sy + dropLen - 2, r > 0.50);
                    }
                }

                // 8. Осенние листья и ягоды по длине ветки (гуще у краёв табличек и арки)
                for (let dx = 8; dx < spanW - 10; dx += 32) {
                    const t = dx / spanW;
                    const edgeWeight = (t < 0.24 || t > 0.76) ? 0.90 : 0.46;
                    const r = hash01(dx + 307);
                    if (r > edgeWeight) continue;

                    const my = mainY(dx);
                    const toneRoll = hash01(dx + 331);
                    const tone = toneRoll < 0.42 ? "orange" : (toneRoll < 0.72 ? "red" : (toneRoll < 0.90 ? "gold" : "green"));
                    const flipX = hash01(dx + 353) > 0.5;
                    const above = hash01(dx + 379) > 0.38;

                    if (toneRoll < 0.78) {
                        const ly = above ? Math.max(0, my - 9) : Math.min(48, my + 1);
                        u.drawAutumnLeaf(ctx, xStart + dx - 4, ly, tone, flipX, !above);
                    } else {
                        const ly = above ? Math.max(0, my - 6) : Math.min(50, my + 2);
                        u.drawSmallLeaf(ctx, xStart + dx - 3, ly, tone, flipX, !above);
                    }
                }

                // Плотные финальные акценты у стыка с табличкой и каменным плечом арки
                const nearPlaqueX = isLeftSide ? (xStart + 10) : (xEnd - 22);
                const nearPlaqueY = isLeftSide ? mainY(10) : mainY(spanW - 10);
                u.drawAutumnLeaf(ctx, nearPlaqueX, Math.max(0, nearPlaqueY - 8), "orange", !isLeftSide, false);
                u.drawSmallLeaf(ctx, nearPlaqueX + (isLeftSide ? 11 : -8), Math.max(0, nearPlaqueY - 5), "gold", isLeftSide, false);
                u.drawBerryDrop(ctx, nearPlaqueX + (isLeftSide ? 6 : -2), Math.min(46, nearPlaqueY + 2), !isLeftSide);

                const nearArchX = isLeftSide ? (xEnd - 24) : (xStart + 12);
                const nearArchY = isLeftSide ? mainY(spanW - 12) : mainY(12);
                u.drawAutumnLeaf(ctx, nearArchX, Math.max(0, nearArchY - 8), "red", isLeftSide, false);
                u.drawAutumnLeaf(ctx, nearArchX + (isLeftSide ? -10 : 9), Math.max(0, nearArchY - 5), "orange", !isLeftSide, false);
                u.drawMossTuft(ctx, nearArchX + (isLeftSide ? -18 : 12), Math.max(0, nearArchY - 4), isLeftSide);
            }

            paintSpan(vinesRoot.leftEdgeX, vinesRoot.centerLeftX, true);
            paintSpan(vinesRoot.centerRightX, vinesRoot.rightEdgeX, false);
        }
    }
}