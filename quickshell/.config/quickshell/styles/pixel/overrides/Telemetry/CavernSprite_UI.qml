pragma ComponentBehavior: Bound
// =========================================================================
// [UI] CAVERN SPRITE — Crisp Pixel-Art Monster & Torch Canvas Renderer
// Renders exact 16x16 dungeon creatures (wyrm, golem, stalker, bat, slime)
// and 12x16 torch icon from Cavern Bestiary. Repaints only on type/size change.
// =========================================================================
import QtQuick

Canvas {
    id: spriteCanvas

    property string spriteType: "slime"
    renderStrategy: Canvas.Cooperative

    Component.onCompleted: requestPaint()
    onSpriteTypeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        if (width <= 0 || height <= 0) return;
        const ctx = getContext("2d");
        if (!ctx) return;
        ctx.imageSmoothingEnabled = false;
        ctx.clearRect(0, 0, width, height);

        const isTorch = spriteType === "torch";
        const cols = isTorch ? 12 : 16;
        const rows = 16;
        const sx = width / cols;
        const sy = height / rows;

        function px(x, y, w, h, c) {
            ctx.fillStyle = c;
            ctx.fillRect(Math.floor(x * sx), Math.floor(y * sy), Math.ceil(w * sx), Math.ceil(h * sy));
        }

        if (spriteType === "torch") {
            px(5, 1, 2, 3, "#ffdf70");
            px(4, 3, 4, 3, "#e86b2c");
            px(5, 6, 2, 8, "#7a5230");
        } else if (spriteType === "wyrm") {
            px(4, 2, 3, 2, "#f0b64d");
            px(9, 2, 3, 2, "#f0b64d");
            px(3, 4, 10, 5, "#b83b32");
            px(5, 5, 2, 2, "#ffdf70");
            px(9, 5, 2, 2, "#ffdf70");
            px(2, 9, 12, 4, "#8f2922");
            px(5, 13, 2, 2, "#f0b64d");
            px(9, 13, 2, 2, "#f0b64d");
        } else if (spriteType === "golem") {
            px(4, 2, 8, 4, "#6b6278");
            px(6, 3, 4, 2, "#f0b64d");
            px(2, 6, 12, 6, "#524a5e");
            px(5, 7, 6, 4, "#e86b2c");
            px(3, 12, 4, 3, "#3c3547");
            px(9, 12, 4, 3, "#3c3547");
        } else if (spriteType === "stalker") {
            px(5, 2, 6, 5, "#2d2638");
            px(6, 4, 1, 2, "#4fa4d8");
            px(9, 4, 1, 2, "#4fa4d8");
            px(4, 7, 8, 6, "#1e1926");
            px(3, 11, 10, 3, "#3f364f");
        } else if (spriteType === "bat") {
            px(1, 5, 4, 4, "#4e4461");
            px(11, 5, 4, 4, "#4e4461");
            px(5, 4, 6, 6, "#383047");
            px(6, 6, 1, 1, "#e86b2c");
            px(9, 6, 1, 1, "#e86b2c");
            px(6, 10, 4, 2, "#25202e");
        } else {
            // slime
            px(5, 5, 6, 2, "#5ca354");
            px(3, 7, 10, 5, "#488742");
            px(5, 8, 2, 2, "#ffdf70");
            px(9, 8, 2, 2, "#ffdf70");
            px(2, 12, 12, 2, "#376b32");
        }
    }
}
