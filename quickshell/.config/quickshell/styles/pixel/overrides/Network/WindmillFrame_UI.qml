pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: frameRoot

    property int frameThickness: 12
    property int headerSplitY: 222
    property int leftPanelWidth: 268
    property int outerRadius: 0
    property bool showPixelLeaves: true

    // Основная деревянная рама в пиксельном стиле
    Rectangle {
        anchors.fill: parent
        radius: frameRoot.outerRadius
        color: "#8B5A2B"
        border.width: 2
        border.color: "#2C180B"

        // Верхняя и левая светлая фаска дерева
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: Math.max(0, frameRoot.outerRadius - 2)
            color: "transparent"
            border.width: 2
            border.color: "#B47B42"
        }

        // Нижняя и правая тень дерева
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 2
            height: 4
            color: "#5C3717"
        }
        Rectangle {
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 2
            width: 4
            color: "#5C3717"
        }

        // Внутренняя тёмная канавка под контент
        Rectangle {
            anchors.fill: parent
            anchors.margins: frameRoot.frameThickness - 2
            color: "#4A2C14"
            border.width: 2
            border.color: "#2E1A0C"
        }
    }

    // Квадратные пиксельные латунные заклёпки
    Repeater {
        model: [
            { rx: 0, ry: 0, ox: 4, oy: 4 },
            { rx: 1, ry: 0, ox: -12, oy: 4 },
            { rx: 0, ry: 1, ox: 4, oy: -12 },
            { rx: 1, ry: 1, ox: -12, oy: -12 },
            { rx: 0, ry: -1, ox: 4, oy: frameRoot.headerSplitY },
            { rx: 1, ry: -1, ox: -12, oy: frameRoot.headerSplitY }
        ]
        delegate: Rectangle {
            id: rivet
            required property var modelData
            x: rivet.modelData.rx === 0 ? rivet.modelData.ox : (frameRoot.width + rivet.modelData.ox)
            y: rivet.modelData.ry === -1
               ? rivet.modelData.oy
               : (rivet.modelData.ry === 0 ? rivet.modelData.oy : (frameRoot.height + rivet.modelData.oy))
            width: 8
            height: 8
            radius: 0
            color: "#D9A441"
            border.width: 2
            border.color: "#3A210E"
            z: 6

            Rectangle {
                x: 2; y: 2; width: 2; height: 2
                color: "#FDEAA8"
            }
        }
    }

    // Пиксельные осенние листья, ветки и жёлуди по углам
    Canvas {
        id: foliageCanvas
        visible: frameRoot.showPixelLeaves
        anchors.fill: parent
        z: 7
        antialiasing: false
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        function drawSprite(ctx: var, grid: var, pal: var, ox: int, oy: int, px: int, flipX: bool, flipY: bool): void {
            const rows = grid.length;
            const cols = rows > 0 ? grid[0].length : 0;
            for (let r = 0; r < rows; r++) {
                const rowStr = grid[r];
                for (let c = 0; c < cols; c++) {
                    const ch = rowStr[c];
                    const col = pal[ch];
                    if (!col) continue;
                    const dx = flipX ? (cols - 1 - c) : c;
                    const dy = flipY ? (rows - 1 - r) : r;
                    ctx.fillStyle = col;
                    ctx.fillRect(ox + dx * px, oy + dy * px, px, px);
                }
            }
        }

        function drawBranchPx(ctx: var, x0: int, y0: int, x1: int, y1: int, px: int, col: string): void {
            const dx = Math.abs(x1 - x0);
            const dy = Math.abs(y1 - y0);
            const sx = x0 < x1 ? 1 : -1;
            const sy = y0 < y1 ? 1 : -1;
            let err = dx - dy;
            let cx = x0;
            let cy = y0;
            ctx.fillStyle = col;
            for (let guard = 0; guard < 200; guard++) {
                ctx.fillRect(cx * px, cy * px, px, px);
                if (cx === x1 && cy === y1) break;
                const e2 = 2 * err;
                if (e2 > -dy) { err -= dy; cx += sx; }
                if (e2 < dx) { err += dx; cy += sy; }
            }
        }

        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const px = 2;
            const w = Math.floor(width);
            const h = Math.floor(height);

            // Кленовый лист (11x12)
            const mapleGrid = [
                ".....o.....",
                "....oho....",
                "....olo....",
                ".o.omlmo.o.",
                "omoomlmoomo",
                "omlmmlmmlmo",
                ".omlmdmlmo.",
                ".odmmdmmdo.",
                "..odmdmdo..",
                "...oosoo...",
                ".....s.....",
                "....ss....."
            ];

            // Диагональный лист (9x9)
            const diagGrid = [
                ".....oooo",
                "...oohllo",
                "..ohlmlmo",
                ".olmlmmmo",
                ".omlmdmdo",
                ".ommdmdo.",
                "..odddo..",
                ".osooo...",
                "oo......."
            ];

            // Жёлудь (7x9)
            const acornGrid = [
                "...o...",
                ".ooooo.",
                "ockckco",
                "okckcko",
                ".ohado.",
                ".ohado.",
                ".oaado.",
                "..odo..",
                "...o..."
            ];

            const palRed = {
                o: "#2E190B",
                h: "#F09B3B",
                l: "#DC672A",
                m: "#C84B28",
                d: "#8F2F18",
                s: "#5A3214"
            };
            const palAmber = {
                o: "#2E190B",
                h: "#FAD06A",
                l: "#E89135",
                m: "#CF6826",
                d: "#94421A",
                s: "#5A3214"
            };
            const palAcorn = {
                o: "#2E190B",
                c: "#7A4720",
                k: "#4A2B13",
                a: "#B67A40",
                h: "#E0AE68",
                d: "#855226"
            };

            const gxW = Math.floor(w / px);

            // Ступенчатые пиксельные веточки в верхних углах
            drawBranchPx(ctx, 4, 24, 4, 10, px, "#4A2E14");
            drawBranchPx(ctx, 4, 10, 10, 4, px, "#4A2E14");
            drawBranchPx(ctx, 10, 4, 28, 4, px, "#4A2E14");

            drawBranchPx(ctx, gxW - 5, 24, gxW - 5, 10, px, "#4A2E14");
            drawBranchPx(ctx, gxW - 5, 10, gxW - 11, 4, px, "#4A2E14");
            drawBranchPx(ctx, gxW - 11, 4, gxW - 29, 4, px, "#4A2E14");

            // Верхний левый угол
            drawSprite(ctx, diagGrid, palAmber, 30, 2, px, false, false);
            drawSprite(ctx, diagGrid, palRed, 4, 28, px, false, true);
            drawSprite(ctx, mapleGrid, palRed, 4, 4, px, false, false);
            drawSprite(ctx, acornGrid, palAcorn, 52, 4, px, false, false);

            // Верхний правый угол
            drawSprite(ctx, diagGrid, palAmber, w - 48, 2, px, true, false);
            drawSprite(ctx, diagGrid, palRed, w - 22, 28, px, true, true);
            drawSprite(ctx, mapleGrid, palRed, w - 26, 4, px, true, false);
            drawSprite(ctx, acornGrid, palAcorn, w - 66, 4, px, true, false);

            // Нижний правый угол
            drawSprite(ctx, diagGrid, palAmber, w - 44, h - 22, px, true, true);
            drawSprite(ctx, mapleGrid, palRed, w - 26, h - 28, px, true, true);
        }
    }
}