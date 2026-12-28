pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: frameRoot

    property int frameThickness: 12
    property int headerSplitY: 222
    property int leftPanelWidth: 268

    // Основная деревянная рама
    Rectangle {
        anchors.fill: parent
        radius: 10
        color: "#8B5A2B"
        border.width: 2
        border.color: "#2C180B"

        // Верхняя и левая светлая фаска дерева
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: 8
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
            radius: 2
            color: "#5C3717"
        }
        Rectangle {
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 2
            width: 4
            radius: 2
            color: "#5C3717"
        }

        // Внутренняя тёмная канавка под контент
        Rectangle {
            anchors.fill: parent
            anchors.margins: frameRoot.frameThickness - 2
            radius: 4
            color: "#4A2C14"
            border.width: 2
            border.color: "#2E1A0C"
        }
    }

    // Латунные заклёпки по углам и на стыке баннера
    Repeater {
        model: [
            { rx: 0, ry: 0, ox: 6, oy: 6 },
            { rx: 1, ry: 0, ox: -14, oy: 6 },
            { rx: 0, ry: 1, ox: 6, oy: -14 },
            { rx: 1, ry: 1, ox: -14, oy: -14 },
            { rx: 0, ry: -1, ox: 6, oy: frameRoot.headerSplitY },
            { rx: 1, ry: -1, ox: -14, oy: frameRoot.headerSplitY }
        ]
        delegate: Rectangle {
            required property var modelData
            x: modelData.rx === 0 ? modelData.ox : (frameRoot.width + modelData.ox)
            y: modelData.ry === -1 ? modelData.oy : (modelData.ry === 0 ? modelData.oy : (frameRoot.height + modelData.oy))
            width: 8
            height: 8
            radius: 4
            color: "#D9A441"
            border.width: 1
            border.color: "#3A210E"
            z: 6

            Rectangle {
                x: 2; y: 2; width: 2; height: 2; radius: 1
                color: "#FDEAA8"
            }
        }
    }

    // Осенние листья и жёлуди по углам рамки (статический Canvas)
    Canvas {
        id: foliageCanvas
        anchors.fill: parent
        z: 7
        antialiasing: true
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function drawLeaf(ctx: var, cx: real, cy: real, rot: real, scale: real, fillCol: string): void {
            ctx.save();
            ctx.translate(cx, cy);
            ctx.rotate(rot);
            ctx.scale(scale, scale);
            ctx.beginPath();
            ctx.moveTo(0, -14);
            ctx.lineTo(4, -7);
            ctx.lineTo(11, -9);
            ctx.lineTo(7, -2);
            ctx.lineTo(13, 3);
            ctx.lineTo(5, 5);
            ctx.lineTo(2, 12);
            ctx.lineTo(0, 7);
            ctx.lineTo(-2, 12);
            ctx.lineTo(-5, 5);
            ctx.lineTo(-13, 3);
            ctx.lineTo(-7, -2);
            ctx.lineTo(-11, -9);
            ctx.lineTo(-4, -7);
            ctx.closePath();
            ctx.fillStyle = fillCol;
            ctx.fill();
            ctx.lineWidth = 1.6;
            ctx.strokeStyle = "#2E190B";
            ctx.stroke();
            ctx.restore();
        }

        function drawAcorn(ctx: var, cx: real, cy: real, rot: real): void {
            ctx.save();
            ctx.translate(cx, cy);
            ctx.rotate(rot);
            // Тело жёлудя
            ctx.beginPath();
            ctx.ellipse(0, 4, 6, 8, 0, 0, Math.PI * 2);
            ctx.fillStyle = "#B67A40";
            ctx.fill();
            ctx.lineWidth = 1.5;
            ctx.strokeStyle = "#2E190B";
            ctx.stroke();
            // Шляпка
            ctx.beginPath();
            ctx.ellipse(0, -2, 7.5, 4.5, 0, Math.PI, Math.PI * 2);
            ctx.closePath();
            ctx.fillStyle = "#6B3F1D";
            ctx.fill();
            ctx.stroke();
            ctx.restore();
        }

        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            // Ветви по верхним углам
            ctx.strokeStyle = "#4A2E14";
            ctx.lineWidth = 2.4;
            ctx.beginPath();
            ctx.moveTo(10, 68);
            ctx.quadraticCurveTo(14, 18, 72, 12);
            ctx.stroke();

            ctx.beginPath();
            ctx.moveTo(width - 10, 74);
            ctx.quadraticCurveTo(width - 14, 18, width - 76, 12);
            ctx.stroke();

            // Верхний левый угол
            drawLeaf(ctx, 22, 16, -0.5, 0.95, "#C84B28");
            drawLeaf(ctx, 42, 12, 0.4, 0.78, "#DE7D2C");
            drawLeaf(ctx, 14, 42, -1.2, 0.82, "#B84222");
            drawAcorn(ctx, 56, 22, -0.45);

            // Верхний правый угол
            drawLeaf(ctx, width - 26, 16, 0.55, 0.95, "#C84B28");
            drawLeaf(ctx, width - 48, 12, -0.35, 0.80, "#E08432");
            drawLeaf(ctx, width - 14, 46, 1.1, 0.82, "#B84222");
            drawAcorn(ctx, width - 58, 22, 0.45);

            // Нижний правый угол
            drawLeaf(ctx, width - 38, height - 10, 0.25, 0.78, "#C84B28");
            drawLeaf(ctx, width - 18, height - 16, -0.6, 0.70, "#DE7D2C");
        }
    }
}