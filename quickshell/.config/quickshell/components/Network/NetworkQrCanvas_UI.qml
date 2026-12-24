import QtQuick

Rectangle {
    id: qrCard
    property var matrix: []
    property int qrSize: matrix ? matrix.length : 0

    radius: 10
    color: "#FFFFFF"
    border.width: 1
    border.color: "#E2E4E9"
    implicitWidth: 220
    implicitHeight: 220

    onMatrixChanged: qrCanvas.requestPaint()
    onWidthChanged: qrCanvas.requestPaint()
    onHeightChanged: qrCanvas.requestPaint()

    Canvas {
        id: qrCanvas
        anchors.fill: parent
        anchors.margins: 10
        antialiasing: false

        onPaint: {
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
            for (let y = 0; y < n; y++) {
                const row = mat[y];
                if (!row) continue;
                for (let x = 0; x < row.length; x++) {
                    if (row[x]) ctx.fillRect(ox + x * cell, oy + y * cell, cell, cell);
                }
            }
        }
    }
}
