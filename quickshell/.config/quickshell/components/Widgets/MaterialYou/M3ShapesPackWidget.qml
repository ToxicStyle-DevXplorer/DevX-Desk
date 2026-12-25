pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import "../../../theme"

Item {
    id: root
    property string variant: "m3_shape_hexagon"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false
    property string imagePath: ""

    implicitWidth: 180
    implicitHeight: 180

    readonly property bool darkTheme: styleMode === "dark" ? true : (styleMode === "light" ? false : ((Theme.uiBg.r * 0.299 + Theme.uiBg.g * 0.587 + Theme.uiBg.b * 0.114) < 0.5))
    readonly property color _bgBase: darkTheme ? "#1c1c1e" : "#f2f2f5"
    readonly property color bgCard: surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgBase.r, _bgBase.g, _bgBase.b, Math.max(0, Math.min(1, surfaceOpacity)))
    readonly property color haloCol: darkTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color strokeCol: darkTheme ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(0, 0, 0, 0.35)

    function traceShape(ctx, cx: real, cy: real, r: real): void {
        const v = root.variant;
        ctx.beginPath();
        const steps = 140;
        if (v === "m3_shape_circle") {
            ctx.arc(cx, cy, r, 0, 6.2831853);
        } else if (v === "m3_shape_rounded_square" || v === "m3_shape_squircle" || v === "m3_shape_soft_square") {
            const n = (v === "m3_shape_squircle") ? 4.2 : ((v === "m3_shape_soft_square") ? 2.6 : 5.5);
            const exp = 2.0 / n;
            for (let i = 0; i <= steps; i++) {
                const a = (i / steps) * 6.2831853;
                const ca = Math.cos(a), sa = Math.sin(a);
                const px = cx + r * Math.sign(ca) * Math.pow(Math.abs(ca), exp);
                const py = cy + r * Math.sign(sa) * Math.pow(Math.abs(sa), exp);
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
        } else if (v === "m3_shape_hexagon" || v === "m3_shape_pentagon" || v === "m3_shape_polygon" || v === "m3_shape_diamond") {
            const sides = v === "m3_shape_hexagon" ? 6 : (v === "m3_shape_pentagon" ? 5 : (v === "m3_shape_diamond" ? 4 : 8));
            const rot = -1.5707963;
            const pts = [];
            for (let k = 0; k < sides; k++) {
                const ang = rot + (k / sides) * 6.2831853;
                pts.push({ x: cx + r * Math.cos(ang), y: cy + r * Math.sin(ang) });
            }
            const cornerR = r * 0.22;
            for (let k = 0; k < sides; k++) {
                const p0 = pts[(k - 1 + sides) % sides], p1 = pts[k], p2 = pts[(k + 1) % sides];
                const v1x = p0.x - p1.x, v1y = p0.y - p1.y, v2x = p2.x - p1.x, v2y = p2.y - p1.y;
                const l1 = Math.hypot(v1x, v1y), l2 = Math.hypot(v2x, v2y);
                const s1x = p1.x + v1x / l1 * cornerR, s1y = p1.y + v1y / l1 * cornerR;
                const s2x = p1.x + v2x / l2 * cornerR, s2y = p1.y + v2y / l2 * cornerR;
                if (k === 0) ctx.moveTo(s1x, s1y); else ctx.lineTo(s1x, s1y);
                ctx.quadraticCurveTo(p1.x, p1.y, s2x, s2y);
            }
        } else if (v === "m3_shape_heart") {
            for (let i = 0; i <= steps; i++) {
                const t = (i / steps) * 6.2831853;
                const st = Math.sin(t);
                const hx = 16 * st * st * st;
                const hy = -(13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t));
                const px = cx + (hx / 17) * r;
                const py = cy + (hy / 17) * r;
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
        } else if (v === "m3_shape_leaf" || v === "m3_shape_blob") {
            for (let i = 0; i <= steps; i++) {
                const a = (i / steps) * 6.2831853;
                const ca = Math.cos(a), sa = Math.sin(a);
                const rad = r * (0.94 + 0.08 * Math.sin(a * 2 - 0.6));
                const px = cx + rad * Math.sign(ca) * Math.pow(Math.abs(ca), 0.72);
                const py = cy + rad * Math.sign(sa) * Math.pow(Math.abs(sa), 0.72);
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
        } else if (v === "m3_shape_slanted_rect") {
            ctx.save();
            ctx.translate(cx, cy);
            ctx.rotate(-0.7853982);
            const rw = r * 1.65, rh = r * 1.05, rr = rh * 0.48;
            ctx.roundedRect(-rw * 0.5, -rh * 0.5, rw, rh, rr, rr);
            ctx.restore();
            return;
        } else {
            let lobes = 6, amp = 0.12, rotA = 0;
            if (v === "m3_shape_puff") { lobes = 6; amp = 0.10; }
            else if (v === "m3_shape_flower") { lobes = 8; amp = 0.10; }
            else if (v === "m3_shape_wavy_circle") { lobes = 12; amp = 0.05; }
            else if (v === "m3_shape_quatrefoil") { lobes = 4; amp = 0.16; rotA = 0.7853982; }
            else if (v === "m3_shape_hourglass") { lobes = 2; amp = 0.22; rotA = 1.5707963; }
            else if (v === "m3_shape_wave") { lobes = 6; amp = 0.15; }
            else if (v === "m3_shape_daisy") { lobes = 14; amp = 0.09; }
            else if (v === "m3_shape_clover") { lobes = 4; amp = 0.24; rotA = 0.7853982; }
            else if (v === "m3_shape_blossom") { lobes = 6; amp = 0.18; }
            else if (v === "m3_shape_cloud") { lobes = 10; amp = 0.09; }
            else if (v === "m3_shape_four_petal") { lobes = 4; amp = 0.19; rotA = 0.7853982; }
            else if (v === "m3_shape_star") { lobes = 8; amp = 0.17; }
            else if (v === "m3_shape_pinched_square") { lobes = 4; amp = -0.14; rotA = 0.7853982; }
            else if (v === "m3_shape_gear") { lobes = 16; amp = 0.06; }
            else if (v === "m3_shape_four_star") { lobes = 4; amp = 0.26; }
            else if (v === "m3_shape_cushion") { lobes = 4; amp = -0.11; rotA = 0.7853982; }
            for (let i = 0; i <= steps; i++) {
                const a = (i / steps) * 6.2831853;
                const rad = r * (1.0 + amp * Math.cos(lobes * (a + rotA)));
                const px = cx + rad * Math.cos(a), py = cy + rad * Math.sin(a);
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
        }
        ctx.closePath();
    }

    onVariantChanged: {
        shapeCanvas.requestPaint();
        shapeMask.requestPaint();
    }
    onHaloColChanged: shapeCanvas.requestPaint()
    onStrokeColChanged: shapeCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        radius: 28
        color: root.bgCard
    }

    Canvas {
        id: shapeCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        layer.enabled: true
        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            ctx.reset();
            const cx = width * 0.5, cy = height * 0.5;
            const R = Math.min(width, height) * 0.36;
            root.traceShape(ctx, cx, cy, R * 1.12);
            ctx.fillStyle = root.haloCol;
            ctx.fill();
            root.traceShape(ctx, cx, cy, R * 0.96);
            ctx.lineWidth = 2.2;
            ctx.strokeStyle = root.strokeCol;
            ctx.stroke();
        }
    }

    // Фикс ShaderEffect: Texture t2 (layer.enabled на source + sourceSize 256x256)
    Image {
        id: shapeImg
        anchors.fill: parent
        source: root.imagePath !== "" ? ("file://" + root.imagePath) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize: Qt.size(256, 256)
        visible: false
        layer.enabled: root.imagePath !== "" && status === Image.Ready
        layer.smooth: true
    }

    Canvas {
        id: shapeMask
        anchors.fill: parent
        visible: false
        renderStrategy: Canvas.Cooperative
        layer.enabled: root.imagePath !== "" && shapeImg.status === Image.Ready
        layer.smooth: true
        onPaint: {
            if (width <= 0 || height <= 0) return;
            const ctx = getContext("2d");
            ctx.reset();
            const cx = width * 0.5, cy = height * 0.5;
            const R = Math.min(width, height) * 0.36;
            root.traceShape(ctx, cx, cy, R * 0.96);
            ctx.fillStyle = "#ffffff";
            ctx.fill();
        }
    }

    MultiEffect {
        anchors.fill: parent
        visible: shapeImg.layer.enabled && shapeMask.layer.enabled
        source: shapeImg.layer.enabled ? shapeImg : null
        maskEnabled: shapeMask.layer.enabled
        maskSource: shapeMask.layer.enabled ? shapeMask : null
    }

    Text {
        anchors.centerIn: parent
        visible: !root.previewMode && root.imagePath === ""
        text: "󰋩"
        textFormat: Text.PlainText
        color: root.strokeCol
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 22
    }
}
