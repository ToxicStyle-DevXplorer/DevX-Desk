pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: qrCard
    property var matrix: []

    radius: 10
    color: "#FFFFFF"
    border.width: 1
    border.color: "#E2E4E9"
    implicitWidth: 220
    implicitHeight: 220
    clip: false

    function repaintSafe(): void {
        if (visible && width > 0 && height > 0) qrCanvas.requestPaint();
    }

    onMatrixChanged: repaintSafe()
    onWidthChanged: repaintSafe()
    onHeightChanged: repaintSafe()
    onVisibleChanged: repaintSafe()

    Canvas {
        id: qrCanvas
        anchors.fill: parent
        anchors.margins: 10
        antialiasing: false
        layer.enabled: qrCard.visible

        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            ctx.fillStyle = "#FFFFFF";
            ctx.fillRect(0, 0, width, height);
            const mat = qrCard.matrix;
            if (!Array.isArray(mat) || mat.length === 0) return;
            const n = mat.length;
            const cell = Math.floor(Math.min(width, height) / n);
            if (cell <= 0) return;
            const ox = Math.floor((width - cell * n) / 2);
            const oy = Math.floor((height - cell * n) / 2);
            ctx.fillStyle = "#111216";

            // Run-length batching по строкам (в 3-4 раза меньше вызовов fillRect)
            for (let y = 0; y < n; y++) {
                const row = mat[y];
                if (!row) continue;
                const py = oy + y * cell;
                const rlen = row.length;
                let x = 0;
                while (x < rlen) {
                    if (row[x]) {
                        const start = x;
                        while (x < rlen && row[x]) x++;
                        ctx.fillRect(ox + start * cell, py, (x - start) * cell, cell);
                    } else {
                        x++;
                    }
                }
            }
        }
    }
}
