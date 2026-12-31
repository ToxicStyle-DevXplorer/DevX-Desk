pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root
    required property var biomes
    property int activeWsId: 1
    property int dragSourceWsId: 0
    property int dragTargetWsId: 0

    function biomeById(wsId: int): var {
        if (!biomes) return null;
        for (let i = 0; i < biomes.length; i++) {
            if (biomes[i].id === wsId) return biomes[i];
        }
        return null;
    }

    readonly property var _b1: biomeById(1)
    readonly property var _b3: biomeById(3)
    readonly property var _b4: biomeById(4)
    readonly property var _b5: biomeById(5)
    readonly property var _b6: biomeById(6)

    onBiomesChanged: mapCanvas.requestPaint()
    onDragSourceWsIdChanged: mapCanvas.requestPaint()
    onDragTargetWsIdChanged: mapCanvas.requestPaint()
    onWidthChanged: mapCanvas.requestPaint()
    onHeightChanged: mapCanvas.requestPaint()

    Component.onCompleted: mapCanvas.requestPaint()

    Canvas {
        id: mapCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative

        function drawArrow(ctx: var, tx: real, ty: real, dir: string, color: string, size: real): void {
            ctx.fillStyle = color;
            ctx.beginPath();
            if (dir === "right") {
                ctx.moveTo(tx, ty);
                ctx.lineTo(tx - size, ty - size * 0.65);
                ctx.lineTo(tx - size, ty + size * 0.65);
            } else if (dir === "down") {
                ctx.moveTo(tx, ty);
                ctx.lineTo(tx - size * 0.65, ty - size);
                ctx.lineTo(tx + size * 0.65, ty - size);
            } else if (dir === "left") {
                ctx.moveTo(tx, ty);
                ctx.lineTo(tx + size, ty - size * 0.65);
                ctx.lineTo(tx + size, ty + size * 0.65);
            } else {
                ctx.moveTo(tx, ty);
                ctx.lineTo(tx - size * 0.65, ty + size);
                ctx.lineTo(tx + size * 0.65, ty + size);
            }
            ctx.closePath();
            ctx.fill();
        }

        function drawRoute(ctx: var, pts: var, color: string, lineW: real, arrowDir: string, dashed: bool): void {
            if (!pts || pts.length < 2) return;
            ctx.save();
            ctx.strokeStyle = color;
            ctx.lineWidth = lineW;
            ctx.lineCap = "square";
            ctx.lineJoin = "miter";
            if (dashed) ctx.setLineDash([7, 7]);
            ctx.beginPath();
            ctx.moveTo(pts[0][0], pts[0][1]);
            for (let i = 1; i < pts.length; i++) {
                ctx.lineTo(pts[i][0], pts[i][1]);
            }
            ctx.stroke();
            ctx.setLineDash([]);
            if (arrowDir !== "") {
                const last = pts[pts.length - 1];
                drawArrow(ctx, last[0], last[1], arrowDir, color, 10);
            }
            ctx.restore();
        }

        onPaint: {
            const ctx = getContext("2d");
            if (!ctx || width <= 0 || height <= 0) return;
            ctx.clearRect(0, 0, width, height);

            const b1 = root.biomeById(1);
            const b2 = root.biomeById(2);
            const b3 = root.biomeById(3);
            const b4 = root.biomeById(4);
            const b5 = root.biomeById(5);
            const b6 = root.biomeById(6);
            const b7 = root.biomeById(7);
            if (!b1 || !b2 || !b3 || !b4 || !b5 || !b6 || !b7) return;

            const ivory = "#ede3cf";
            const cyan = "#56e3dc";
            const crimson = "#e04a3f";
            const purple = "#8f72e8";

            // 1. 1 -> 2 (top of WS-01 -> up -> right -> left of WS-02)
            drawRoute(ctx, [
                [b1.x + b1.w * 0.5, b1.y],
                [b1.x + b1.w * 0.5, b2.y + b2.h * 0.5],
                [b2.x - 1, b2.y + b2.h * 0.5]
            ], ivory, 2.6, "right", false);

            // 2. 1 -> 4 (straight connector)
            drawRoute(ctx, [
                [b1.x + b1.w, b1.y + b1.h * 0.5],
                [b4.x, b1.y + b1.h * 0.5]
            ], ivory, 2.6, "", false);

            // 3. 2 -> 3
            const mid23 = (b2.x + b2.w + b3.x) * 0.5;
            drawRoute(ctx, [
                [b2.x + b2.w, b2.y + b2.h * 0.5],
                [mid23, b2.y + b2.h * 0.5],
                [mid23, b3.y + b3.h * 0.34],
                [b3.x - 1, b3.y + b3.h * 0.34]
            ], ivory, 2.6, "right", false);

            // 4. 4 -> 3
            const mid43 = (b4.x + b4.w + b3.x) * 0.5;
            drawRoute(ctx, [
                [b4.x + b4.w, b4.y + b4.h * 0.34],
                [mid43, b4.y + b4.h * 0.34],
                [mid43, b3.y + b3.h * 0.66],
                [b3.x - 1, b3.y + b3.h * 0.66]
            ], ivory, 2.6, "right", false);

            // 5. 5 -> 6
            drawRoute(ctx, [
                [b5.x + b5.w, b5.y + b5.h * 0.5],
                [b6.x - 1, b5.y + b5.h * 0.5]
            ], ivory, 2.6, "right", false);

            // 6. 3 -> 7
            const mid37 = (b3.x + b3.w + b7.x) * 0.5;
            drawRoute(ctx, [
                [b3.x + b3.w, b3.y + b3.h * 0.5],
                [mid37, b3.y + b3.h * 0.5],
                [mid37, b7.y + b7.h * 0.32],
                [b7.x - 1, b7.y + b7.h * 0.32]
            ], ivory, 2.6, "right", false);

            // 7. 6 -> 7
            const mid67 = (b6.x + b6.w + b7.x) * 0.5;
            drawRoute(ctx, [
                [b6.x + b6.w, b6.y + b6.h * 0.5],
                [mid67, b6.y + b6.h * 0.5],
                [mid67, b7.y + b7.h * 0.68],
                [b7.x - 1, b7.y + b7.h * 0.68]
            ], ivory, 2.6, "right", false);

            // 8. 1 -> 5 (Cyan Rune path)
            drawRoute(ctx, [
                [b1.x + b1.w * 0.5, b1.y + b1.h],
                [b1.x + b1.w * 0.5, b5.y + b5.h * 0.5],
                [b5.x - 1, b5.y + b5.h * 0.5]
            ], cyan, 2.6, "right", false);

            // 9. 4 -> 6 (Crimson Hazard path)
            const mid46 = (b4.x + b4.w + b6.x) * 0.5 - 8;
            drawRoute(ctx, [
                [b4.x + b4.w, b4.y + b4.h * 0.74],
                [mid46, b4.y + b4.h * 0.74],
                [mid46, b6.y + b6.h * 0.32],
                [b6.x - 1, b6.y + b6.h * 0.32]
            ], crimson, 2.6, "right", false);

            // 10. 3 -> 6 (Purple Dashed Warp path)
            const warpX = b3.x + b3.w * 0.5;
            drawRoute(ctx, [
                [warpX, b3.y + b3.h],
                [warpX, b6.y - 1]
            ], purple, 2.6, "down", true);

            // Dynamic routes for extra workspaces (id >= 8) and Shadow Vault (id === -1)
            for (let i = 0; i < root.biomes.length; i++) {
                const bx = root.biomes[i];
                if (bx.id >= 8) {
                    const midX = (b7.x + b7.w + bx.x) * 0.5;
                    drawRoute(ctx, [
                        [b7.x + b7.w, b7.y + b7.h * 0.5],
                        [midX, b7.y + b7.h * 0.5],
                        [midX, bx.y + bx.h * 0.5],
                        [bx.x - 1, bx.y + bx.h * 0.5]
                    ], ivory, 2.4, "right", false);
                } else if (bx.id === -1) {
                    const vx = b6.x + b6.w * 0.5;
                    drawRoute(ctx, [
                        [vx, b6.y + b6.h],
                        [vx, bx.y - 1]
                    ], purple, 2.4, "down", true);
                }
            }

            // Golden drag-route highlight when dragging a window across biomes
            if (root.dragSourceWsId !== 0 && root.dragTargetWsId !== 0 && root.dragSourceWsId !== root.dragTargetWsId) {
                const src = root.biomeById(root.dragSourceWsId);
                const dst = root.biomeById(root.dragTargetWsId);
                if (src && dst) {
                    const sx = src.x + src.w * 0.5;
                    const sy = src.y + src.h * 0.5;
                    const dx = dst.x + dst.w * 0.5;
                    const dy = dst.y + dst.h * 0.5;
                    const mx = (sx + dx) * 0.5;
                    ctx.save();
                    ctx.strokeStyle = "#f0b64d";
                    ctx.globalAlpha = 0.28;
                    ctx.lineWidth = 8;
                    ctx.beginPath();
                    ctx.moveTo(sx, sy);
                    ctx.lineTo(mx, sy);
                    ctx.lineTo(mx, dy);
                    ctx.lineTo(dx, dy);
                    ctx.stroke();
                    ctx.restore();
                    drawRoute(ctx, [[sx, sy], [mx, sy], [mx, dy], [dx, dy]], "#f0b64d", 3.2, "", false);
                }
            }
        }
    }

    // Dynamic Badge 1: ◆ RUNE on 1 -> 5
    Rectangle {
        visible: Boolean(root._b1 && root._b5)
        x: (root._b1 ? (root._b1.x + root._b1.w * 0.5) : 0) - Math.round(width / 2)
        y: (root._b1 && root._b5 ? ((root._b1.y + root._b1.h + root._b5.y + root._b5.h * 0.5) * 0.5) : 0) - Math.round(height / 2)
        width: Math.round(runeRow.implicitWidth + 16)
        height: 24
        color: "#0f1419"
        border.width: 1
        border.color: "#56e3dc"

        Row {
            id: runeRow
            anchors.centerIn: parent
            spacing: 5
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "◆"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
                color: "#56e3dc"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "RUNE"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "Silkscreen"
                font.pixelSize: 10
                font.bold: true
                color: "#e6f7f5"
            }
        }
    }

    // Dynamic Badge 2: ◉ x3 on 4 -> 6
    Rectangle {
        visible: Boolean(root._b4 && root._b6)
        x: Math.round(root._b4 && root._b6 ? ((root._b4.x + root._b4.w + root._b6.x) * 0.5 - 8) : 0) - Math.round(width / 2)
        y: Math.round(root._b4 && root._b6 ? ((root._b4.y + root._b4.h * 0.74 + root._b6.y + root._b6.h * 0.32) * 0.5) : 0) - Math.round(height / 2)
        width: Math.round(hazRow.implicitWidth + 14)
        height: 24
        color: "#1c1113"
        border.width: 1
        border.color: "#e04a3f"

        Row {
            id: hazRow
            anchors.centerIn: parent
            spacing: 4
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "◉"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
                color: "#e04a3f"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "x3"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
                font.bold: true
                color: "#f3e8d0"
            }
        }
    }

    // Dynamic Badge 3: ■ WARP on 3 -> 6
    Rectangle {
        visible: Boolean(root._b3 && root._b6)
        x: (root._b3 ? (root._b3.x + root._b3.w * 0.5) : 0) - Math.round(width / 2)
        y: (root._b3 && root._b6 ? ((root._b3.y + root._b3.h + root._b6.y) * 0.5) : 0) - Math.round(height / 2)
        width: Math.round(warpRow.implicitWidth + 16)
        height: 24
        color: "#161224"
        border.width: 1
        border.color: "#8f72e8"

        Row {
            id: warpRow
            anchors.centerIn: parent
            spacing: 5
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "■"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 9
                color: "#8f72e8"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "WARP"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "Silkscreen"
                font.pixelSize: 10
                font.bold: true
                color: "#dfd6ff"
            }
        }
    }
}
