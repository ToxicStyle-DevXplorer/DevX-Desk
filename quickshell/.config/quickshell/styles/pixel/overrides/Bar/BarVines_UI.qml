pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: vinesRoot
    required property var barWindow
    required property Item leftItem
    required property Item centerItem
    required property Item rightItem
    readonly property var ui: barWindow.ui

    readonly property bool showVines: (ui && ui.cfgShowVines !== undefined)
                                      ? Boolean(ui.cfgShowVines)
                                      : ((ui && ui.barSt && ui.barSt.styleProp) ? Boolean(ui.barSt.styleProp("bar.vines", true)) : true)
    readonly property bool breezeEnabled: (ui && ui.cfgVineBreeze !== undefined)
                                          ? Boolean(ui.cfgVineBreeze)
                                          : ((ui && ui.barSt && ui.barSt.styleProp) ? Boolean(ui.barSt.styleProp("bar.vineBreeze", false)) : false)
    readonly property int canvasH: 132
    readonly property int restHitH: 58

    // Стыки с заходом прямо в край табличек и карниза арки
    readonly property int leftSpanStart: Math.round(leftItem.x + leftItem.width - 22)
    readonly property int leftSpanEnd: Math.round(centerItem.x + 34)
    readonly property int rightSpanStart: Math.round(centerItem.x + centerItem.width - 34)
    readonly property int rightSpanEnd: Math.round(rightItem.x + 22)

    property alias leftHitZone: leftHitBox
    property alias rightHitZone: rightHitBox

    anchors.left: parent.left
    anchors.right: parent.right
    y: barWindow.shown ? 0 : -(vinesRoot.canvasH + 8)
    height: canvasH
    visible: ui !== null && showVines && !ui.perfMode

    Behavior on y {
        enabled: vinesRoot.ui !== null && !vinesRoot.ui.perfMode
        NumberAnimation { duration: vinesRoot.ui ? vinesRoot.ui.uiDur(210) : 210; easing.type: vinesRoot.ui ? vinesRoot.ui.uiEaseStd : Easing.OutCubic }
    }

    // Зоны касания строго в промежутках между табличками и аркой
    Item {
        id: leftHitBox
        x: Math.round(vinesRoot.leftItem.x + vinesRoot.leftItem.width - 14)
        y: 0
        width: Math.max(0, Math.round(vinesRoot.centerItem.x + 24 - x))
        height: (vinesRoot.visible && vinesRoot.barWindow.shown) ? (leftSpan.dragging ? vinesRoot.canvasH : vinesRoot.restHitH) : 0
    }

    Item {
        id: rightHitBox
        x: Math.round(vinesRoot.centerItem.x + vinesRoot.centerItem.width - 24)
        y: 0
        width: Math.max(0, Math.round(vinesRoot.rightItem.x + 14 - x))
        height: (vinesRoot.visible && vinesRoot.barWindow.shown) ? (rightSpan.dragging ? vinesRoot.canvasH : vinesRoot.restHitH) : 0
    }

    component VineSpan: Item {
        id: span
        required property var ui
        required property bool barShown
        required property bool isLeftSide
        required property bool breezeEnabled
        required property bool perfMode

        property bool dragging: false
        property bool physicsActive: false
        property bool _built: false
        property int _lastW: -1
        property int _calmFrames: 0
        property int _dragIdx: -1
        property int _hoverIdx: -1
        property real _dragTargetX: 0
        property real _dragTargetY: 0
        property real _lastMx: -1
        property real _lastMy: -1
        property real _timeSec: 0

        readonly property int seed: isLeftSide ? 0x51a7c3 : 0x9b2e71
        readonly property bool darkFlag: ui ? ui.isDark : false

        readonly property var _sim: ({
            nodes: [],
            sticks: [],
            bridgeCount: 0,
            branchEdges: [],
            decor: []
        })

        function hash01(n: int): real {
            let h = Math.imul((n | 0) ^ span.seed, 0x27d4eb2d);
            h = Math.imul(h ^ (h >>> 15), 0x85ebca6b);
            return ((h ^ (h >>> 13)) >>> 0) / 4294967296.0;
        }

        function wakePhysics(): void {
            span._calmFrames = 0;
            if (!span.perfMode && span._built) span.physicsActive = true;
        }

        // Нативная подстройка ширины без сброса и пересоздания лозы
        function adaptWidth(): void {
            const W = Math.floor(span.width);
            if (W < 48) {
                span._built = false;
                span._lastW = W;
                span.physicsActive = false;
                spanCanvas.requestPaint();
                return;
            }
            if (!span._built || span._sim.bridgeCount < 2) {
                buildVine();
                return;
            }
            if (W === span._lastW) return;

            const oldW = Math.max(48, span._lastW);
            const nodes = span._sim.nodes;
            const sticks = span._sim.sticks;
            const bCount = span._sim.bridgeCount;
            const oldSpan = Math.max(1, oldW - 8);
            const newSpan = Math.max(1, W - 8);
            const ratio = newSpan / oldSpan;

            for (let i = 0; i < nodes.length; i++) {
                const n = nodes[i];
                const relX = (n.x - 4) * ratio + 4;
                const relPx = (n.px - 4) * ratio + 4;
                n.x = relX;
                n.px = relPx;
            }
            nodes[0].x = 4;
            nodes[0].px = 4;
            nodes[bCount - 1].x = W - 4;
            nodes[bCount - 1].px = W - 4;

            for (let i = 0; i < bCount - 1; i++) {
                sticks[i].len = Math.max(6, sticks[i].len * ratio);
            }

            span._lastW = W;
            span.wakePhysics();
            spanCanvas.requestPaint();
        }

        function buildVine(): void {
            const W = Math.floor(span.width);
            const H = Math.floor(span.height);
            if (W < 48 || H < 40) {
                span._built = false;
                span._lastW = W;
                span.physicsActive = false;
                span._sim.nodes = [];
                span._sim.sticks = [];
                span._sim.bridgeCount = 0;
                span._sim.branchEdges = [];
                span._sim.decor = [];
                spanCanvas.requestPaint();
                return;
            }
            span._lastW = W;

            const nodes = [];
            const sticks = [];
            const branchEdges = [];
            const decor = [];

            const x0 = 4;
            const x1 = W - 4;
            const y0 = span.isLeftSide ? 18 : 11;
            const y1 = span.isLeftSide ? 11 : 18;
            const spanLen = x1 - x0;
            const M = Math.max(8, Math.min(18, Math.round(spanLen / 30)));
            const sagBase = Math.min(11, Math.max(5, spanLen * 0.018));

            // 1. Основная мостовая лоза (depth = 0) — подтянута выше границы окон
            for (let i = 0; i <= M; i++) {
                const t = i / M;
                const nx = x0 + (x1 - x0) * t;
                const ny = y0 + (y1 - y0) * t
                         + sagBase * Math.sin(Math.PI * t)
                         + Math.sin(t * Math.PI * 2 + (span.isLeftSide ? 0.3 : 1.1)) * 1.4;
                nodes.push({
                    x: nx, y: ny, px: nx, py: ny,
                    restY: ny,
                    pinned: (i === 0 || i === M),
                    depth: 0,
                    mass: 2.8,
                    biasX: 0,
                    phase: span.hash01(i * 13 + 3) * Math.PI * 2
                });
                if (i > 0) {
                    const prevN = nodes[i - 1];
                    const exactLen = Math.hypot(nx - prevN.x, ny - prevN.y);
                    sticks.push({ a: i - 1, b: i, len: exactLen });
                }
            }
            const bridgeCount = M + 1;

            // Густая листва и мох вдоль основной лозы (сверху и снизу)
            for (let i = 1; i < M; i++) {
                const r = span.hash01(i * 43 + 7);
                const r2 = span.hash01(i * 61 + 13);
                const tone1 = r < 0.35 ? "orange" : (r < 0.62 ? "red" : (r < 0.82 ? "gold" : "green"));
                const tone2 = r2 < 0.40 ? "gold" : (r2 < 0.70 ? "orange" : "green");

                // Верхний слой листвы / мха
                if (r < 0.82) {
                    decor.push({
                        node: i,
                        type: r < 0.22 ? "moss" : (r < 0.62 ? "maple" : "small"),
                        tone: tone1,
                        flipX: span.hash01(i * 19 + 5) > 0.5,
                        flipY: false,
                        ox: -5,
                        oy: -8
                    });
                }
                // Нижний слой мелких листьев / ягод
                if (r2 < 0.55) {
                    decor.push({
                        node: i,
                        type: r2 < 0.18 ? "berry" : "small",
                        tone: tone2,
                        flipX: span.hash01(i * 29 + 11) > 0.5,
                        flipY: true,
                        ox: -3,
                        oy: 2
                    });
                }
            }

            // Пышные узлы крепления на концах (визуально связывают лозу с баром и аркой)
            decor.push({ node: 0, type: "maple", tone: "orange", flipX: !span.isLeftSide, flipY: false, ox: -2, oy: -7 });
            decor.push({ node: 1, type: "maple", tone: "red", flipX: span.isLeftSide, flipY: false, ox: -6, oy: -8 });
            decor.push({ node: 1, type: "small", tone: "gold", flipX: !span.isLeftSide, flipY: true, ox: -2, oy: 1 });
            decor.push({ node: M - 1, type: "maple", tone: "orange", flipX: !span.isLeftSide, flipY: false, ox: -5, oy: -8 });
            decor.push({ node: M, type: "maple", tone: "red", flipX: span.isLeftSide, flipY: false, ox: -8, oy: -7 });
            decor.push({ node: M - 1, type: "small", tone: "green", flipX: span.isLeftSide, flipY: true, ox: -4, oy: 1 });

            // 2. Короткие свисающие плети (depth = 1) + компактные боковые развилки (depth = 2)
            for (let i = 2; i <= M - 2; i++) {
                const r = span.hash01(i * 59 + 17);
                if (r > 0.44) continue;

                const anchor = nodes[i];
                const segs = span.hash01(i * 71 + 29) < 0.48 ? 1 : 2; // 1..2 звена
                const bLen = 5;
                let prev = i;

                for (let s = 1; s <= segs; s++) {
                    const bx = anchor.x + (span.hash01(i * 97 + s * 11) - 0.5) * 3;
                    const by = anchor.y + s * bLen;
                    const curIdx = nodes.length;
                    nodes.push({
                        x: bx, y: by, px: bx, py: by,
                        restY: by,
                        pinned: false,
                        depth: 1,
                        mass: 1.0,
                        biasX: 0,
                        phase: span.hash01(curIdx * 23 + 1) * Math.PI * 2
                    });
                    sticks.push({ a: prev, b: curIdx, len: bLen });
                    branchEdges.push({ a: prev, b: curIdx, depth: 1 });

                    // Компактное боковое разветвление на 1-м узле (1 звено)
                    const forkRoll = span.hash01(i * 113 + s * 37);
                    if (s === 1 && forkRoll < 0.70) {
                        const sides = (forkRoll < 0.28) ? [-1, 1] : [forkRoll > 0.48 ? 1 : -1];
                        for (let si = 0; si < sides.length; si++) {
                            const side = sides[si];
                            const cLen = 4.5;
                            const cx = bx + side * 4.2;
                            const cy = by + 4.0;
                            const cIdx = nodes.length;
                            nodes.push({
                                x: cx, y: cy, px: cx, py: cy,
                                restY: cy,
                                pinned: false,
                                depth: 2,
                                mass: 0.55,
                                biasX: side * 0.05,
                                phase: span.hash01(cIdx * 31 + 9) * Math.PI * 2
                            });
                            sticks.push({ a: curIdx, b: cIdx, len: cLen });
                            branchEdges.push({ a: curIdx, b: cIdx, depth: 2 });

                            const tipRoll = span.hash01(i * 149 + s * 23 + si * 41);
                            decor.push({
                                node: cIdx,
                                type: tipRoll < 0.34 ? "berry" : (tipRoll < 0.56 ? "dew" : "small"),
                                tone: tipRoll < 0.76 ? "green" : "gold",
                                flipX: side < 0,
                                flipY: true,
                                ox: side < 0 ? -7 : -1,
                                oy: -1
                            });
                        }
                    }

                    prev = curIdx;
                }

                const endRoll = span.hash01(i * 191 + 53);
                decor.push({
                    node: prev,
                    type: endRoll < 0.42 ? "dew" : (endRoll < 0.72 ? "berry" : "small"),
                    tone: endRoll < 0.86 ? "orange" : "red",
                    flipX: endRoll > 0.5,
                    flipY: true,
                    ox: endRoll < 0.42 ? -1 : -4,
                    oy: endRoll < 0.42 ? 0 : -1
                });
            }

            span._sim.nodes = nodes;
            span._sim.sticks = sticks;
            span._sim.bridgeCount = bridgeCount;
            span._sim.branchEdges = branchEdges;
            span._sim.decor = decor;
            span._dragIdx = -1;
            span._hoverIdx = -1;
            span.dragging = false;
            span._built = true;

            spanCanvas.requestPaint();
        }

        function stepPhysics(dt: real): void {
            const nodes = span._sim.nodes;
            const sticks = span._sim.sticks;
            const nLen = nodes.length;
            if (nLen === 0 || !span._built) { span.physicsActive = false; return; }

            const W = Math.max(48, span.width);
            const H = Math.max(40, span.height);
            const k = Math.max(0.45, Math.min(1.5, dt * 60.0));
            const damp = Math.pow(0.94, k);
            span._timeSec += dt;
            const tNow = span._timeSec;

            for (let i = 0; i < nLen; i++) {
                const n = nodes[i];
                if (n.pinned) continue;
                if (span.dragging && i === span._dragIdx) {
                    n.x = Math.max(6, Math.min(W - 6, span._dragTargetX));
                    n.y = Math.max(4, Math.min(H - 12, span._dragTargetY));
                    n.px = n.x;
                    n.py = n.y;
                    continue;
                }

                let vx = (n.x - n.px) * damp;
                let vy = (n.y - n.py) * damp;
                if (vx > 20) vx = 20; else if (vx < -20) vx = -20;
                if (vy > 20) vy = 20; else if (vy < -20) vy = -20;

                n.px = n.x;
                n.py = n.y;

                const g = (n.depth === 0 ? 0.14 : (n.depth === 1 ? 0.16 : 0.12)) * k * k;
                let ax = n.biasX * k * k;
                let ay = g;
                if (n.depth === 0) {
                    // Мягкая возвратная пружина к базовой дуге (не даёт цепочке проседать в окна)
                    ay += (n.restY - n.y) * 0.016 * k * k;
                }
                if (span.breezeEnabled) {
                    const windMul = n.depth === 0 ? 0.5 : (n.depth === 1 ? 1.0 : 1.35);
                    ax += (Math.sin(tNow * 1.35 + n.phase) * 0.030 + Math.sin(tNow * 2.8 + n.phase * 1.7) * 0.010) * windMul * k * k;
                }

                n.x += vx + ax;
                n.y += vy + ay;
            }

            const sLen = sticks.length;
            for (let iter = 0; iter < 12; iter++) {
                for (let j = 0; j < sLen; j++) {
                    const st = sticks[j];
                    const na = nodes[st.a];
                    const nb = nodes[st.b];
                    const dx = nb.x - na.x;
                    const dy = nb.y - na.y;
                    const dist = Math.hypot(dx, dy);
                    if (dist < 0.0001) continue;

                    const diff = (dist - st.len) / dist;
                    const pinA = na.pinned || (span.dragging && st.a === span._dragIdx);
                    const pinB = nb.pinned || (span.dragging && st.b === span._dragIdx);
                    if (pinA && pinB) continue;

                    if (pinA) {
                        nb.x -= dx * diff;
                        nb.y -= dy * diff;
                    } else if (pinB) {
                        na.x += dx * diff;
                        na.y += dy * diff;
                    } else {
                        const wA = 1.0 / na.mass;
                        const wB = 1.0 / nb.mass;
                        const inv = 1.0 / (wA + wB);
                        na.x += dx * diff * (wA * inv);
                        na.y += dy * diff * (wA * inv);
                        nb.x -= dx * diff * (wB * inv);
                        nb.y -= dy * diff * (wB * inv);
                    }
                }
                for (let i = 0; i < nLen; i++) {
                    const n = nodes[i];
                    if (n.pinned) continue;
                    if (n.x < 6) n.x = 6; else if (n.x > W - 6) n.x = W - 6;
                    if (n.y < 4) n.y = 4; else if (n.y > H - 12) n.y = H - 12;
                }
            }

            let maxSq = 0;
            for (let i = 0; i < nLen; i++) {
                const n = nodes[i];
                if (n.pinned) continue;
                const ddx = n.x - n.px;
                const ddy = n.y - n.py;
                const sq = ddx * ddx + ddy * ddy;
                if (sq > maxSq) maxSq = sq;
            }
            if (!span.dragging && !span.breezeEnabled && maxSq < 0.0008) {
                span._calmFrames++;
                if (span._calmFrames >= 16) span.physicsActive = false;
            } else {
                span._calmFrames = 0;
            }

            spanCanvas.requestPaint();
        }

        function findNearestFreeNode(mx: real, my: real, maxDist: real): int {
            const nodes = span._sim.nodes;
            let bestIdx = -1;
            let bestD2 = maxDist * maxDist;
            for (let i = 0; i < nodes.length; i++) {
                const n = nodes[i];
                if (n.pinned) continue;
                const dx = n.x - mx;
                const dy = n.y - my;
                const d2 = dx * dx + dy * dy;
                const weighted = n.depth > 0 ? d2 * 0.78 : d2;
                if (weighted < bestD2) {
                    bestD2 = weighted;
                    bestIdx = i;
                }
            }
            return bestIdx;
        }

        function applyRadialImpulse(mx: real, my: real, radius: real, ix: real, iy: real): void {
            const nodes = span._sim.nodes;
            const r2 = radius * radius;
            let touched = false;
            for (let i = 0; i < nodes.length; i++) {
                const n = nodes[i];
                if (n.pinned) continue;
                const dx = n.x - mx;
                const dy = n.y - my;
                const d2 = dx * dx + dy * dy;
                if (d2 < r2) {
                    const fall = 1.0 - Math.sqrt(d2) / radius;
                    const invMass = 1.0 / n.mass;
                    n.px -= ix * fall * invMass;
                    n.py -= iy * fall * invMass;
                    touched = true;
                }
            }
            if (touched) span.wakePhysics();
        }

        onWidthChanged: span.adaptWidth()
        onVisibleChanged: if (visible) span.adaptWidth()
        onDarkFlagChanged: spanCanvas.requestPaint()

        Component.onCompleted: span.buildVine()
        Component.onDestruction: {
            span.physicsActive = false;
            span.dragging = false;
        }

        FrameAnimation {
            id: physAnim
            running: span.visible && span.barShown && span._built && !span.perfMode && (span.physicsActive || span.breezeEnabled || span.dragging)
            onTriggered: {
                const dt = Math.min(0.033, Math.max(0.004, physAnim.frameTime));
                span.stepPhysics(dt);
            }
        }

        Canvas {
            id: spanCanvas
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.imageSmoothingEnabled = false;
                const u = span.ui;
                const nodes = span._sim.nodes;
                const bCount = span._sim.bridgeCount;
                const branchEdges = span._sim.branchEdges;
                const decor = span._sim.decor;
                if (!u || bCount < 2 || nodes.length === 0) return;

                function drawSegLine(x0, y0, x1, y1, th, col) {
                    const dx = x1 - x0;
                    const dy = y1 - y0;
                    const steps = Math.max(1, Math.round(Math.hypot(dx, dy)));
                    const half = Math.floor(th / 2);
                    ctx.fillStyle = col;
                    let runX = 0;
                    let runY = 0;
                    let runW = 0;
                    let hasRun = false;
                    for (let i = 0; i <= steps; i++) {
                        const t = i / steps;
                        const px = Math.round(x0 + dx * t) - half;
                        const py = Math.round(y0 + dy * t) - half;
                        if (hasRun && py === runY && px <= runX + runW && px + th >= runX) {
                            const newStart = Math.min(runX, px);
                            const newEnd = Math.max(runX + runW, px + th);
                            runX = newStart;
                            runW = newEnd - newStart;
                        } else {
                            if (hasRun) ctx.fillRect(runX, runY, runW, th);
                            runX = px;
                            runY = py;
                            runW = th;
                            hasRun = true;
                        }
                    }
                    if (hasRun) ctx.fillRect(runX, runY, runW, th);
                }

                function drawDew(dx, dy) {
                    if (dy > span.height - 6) return;
                    ctx.fillStyle = u.pxOutline;
                    ctx.fillRect(dx, dy, 2, 1);
                    ctx.fillRect(dx - 1, dy + 1, 4, 2);
                    ctx.fillRect(dx, dy + 3, 2, 1);
                    ctx.fillStyle = u.pxDew;
                    ctx.fillRect(dx, dy + 1, 2, 2);
                    ctx.fillStyle = u.pxDewLight;
                    ctx.fillRect(dx, dy + 1, 1, 1);
                }

                // Сбор точек оплётки
                const phaseBase = span.isLeftSide ? 0.35 : 1.15;
                const waves = Math.max(1, Math.round(span.width / 210));
                const frontX = [];
                const frontY = [];
                const backX = [];
                const backY = [];
                let prevBx = -9999;
                let prevBy = -9999;
                let prevFront = false;

                for (let i = 0; i < bCount - 1; i++) {
                    const na = nodes[i];
                    const nb = nodes[i + 1];
                    const steps = Math.max(1, Math.round(Math.hypot(nb.x - na.x, nb.y - na.y)));
                    for (let s = 0; s <= steps; s++) {
                        const frac = s / steps;
                        const tGlobal = (i + frac) / (bCount - 1);
                        const ang = tGlobal * Math.PI * 2 * (waves + 0.5) + phaseBase + 0.6;
                        const sVal = Math.sin(ang);
                        const front = sVal >= 0;
                        const bx = Math.round(na.x + (nb.x - na.x) * frac);
                        const by = Math.round(na.y + (nb.y - na.y) * frac - sVal * 4.6);
                        if (bx === prevBx && by === prevBy && front === prevFront) continue;
                        prevBx = bx;
                        prevBy = by;
                        prevFront = front;
                        if (front) { frontX.push(bx); frontY.push(by); }
                        else { backX.push(bx); backY.push(by); }
                    }
                }

                function paintBraidPoints(xs, ys) {
                    const len = xs.length;
                    if (len === 0) return;
                    ctx.fillStyle = u.pxOutline;
                    for (let k = 0; k < len; k++) ctx.fillRect(xs[k], ys[k] - 2, 1, 5);
                    ctx.fillStyle = u.pxBranchLight;
                    for (let k = 0; k < len; k++) ctx.fillRect(xs[k], ys[k] - 1, 1, 1);
                    ctx.fillStyle = u.pxBranch;
                    for (let k = 0; k < len; k++) ctx.fillRect(xs[k], ys[k], 1, 1);
                    ctx.fillStyle = u.pxBranchDark;
                    for (let k = 0; k < len; k++) ctx.fillRect(xs[k], ys[k] + 1, 1, 1);
                }

                // 1. Тень под веткой
                ctx.fillStyle = "rgba(18, 8, 4, 0.20)";
                for (let i = 0; i < bCount - 1; i++) {
                    const na = nodes[i];
                    const nb = nodes[i + 1];
                    const steps = Math.max(1, Math.round(Math.hypot(nb.x - na.x, nb.y - na.y) * 0.5));
                    for (let s = 0; s <= steps; s++) {
                        const t = s / steps;
                        ctx.fillRect(Math.round(na.x + (nb.x - na.x) * t), Math.round(na.y + (nb.y - na.y) * t) + 4, 2, 2);
                    }
                }

                // 2. Задние витки оплётки
                paintBraidPoints(backX, backY);

                // 3. Обводка и сердцевина свисающих плетей
                for (let e = 0; e < branchEdges.length; e++) {
                    const ed = branchEdges[e];
                    drawSegLine(nodes[ed.a].x, nodes[ed.a].y, nodes[ed.b].x, nodes[ed.b].y, ed.depth === 1 ? 4 : 3, u.pxOutline);
                }
                for (let e = 0; e < branchEdges.length; e++) {
                    const ed = branchEdges[e];
                    drawSegLine(nodes[ed.a].x, nodes[ed.a].y, nodes[ed.b].x, nodes[ed.b].y, ed.depth === 1 ? 2 : 1, ed.depth === 1 ? u.pxBranch : u.pxMoss);
                    if (ed.depth === 1) {
                        drawSegLine(nodes[ed.a].x, nodes[ed.a].y - 1, nodes[ed.b].x, nodes[ed.b].y - 1, 1, u.pxMossLight);
                    }
                }

                // 4. Основная мостовая ветка
                for (let i = 0; i < bCount - 1; i++) drawSegLine(nodes[i].x, nodes[i].y, nodes[i + 1].x, nodes[i + 1].y, 7, u.pxOutline);
                for (let i = 0; i < bCount - 1; i++) drawSegLine(nodes[i].x, nodes[i].y, nodes[i + 1].x, nodes[i + 1].y, 5, u.pxBranch);
                for (let i = 0; i < bCount - 1; i++) drawSegLine(nodes[i].x, nodes[i].y - 2, nodes[i + 1].x, nodes[i + 1].y - 2, 1, u.pxBranchLight);
                for (let i = 0; i < bCount - 1; i++) drawSegLine(nodes[i].x, nodes[i].y + 2, nodes[i + 1].x, nodes[i + 1].y + 2, 1, u.pxBranchDark);

                // 5. Передние витки оплётки
                paintBraidPoints(frontX, frontY);

                // 6. Узлы обвязки на обоих концах (визуальное крепление к бару и арке)
                const endNodes = [nodes[0], nodes[bCount - 1]];
                for (let k = 0; k < endNodes.length; k++) {
                    const en = endNodes[k];
                    const kx = Math.round(en.x);
                    const ky = Math.round(en.y);
                    ctx.fillStyle = u.pxOutline;
                    ctx.fillRect(kx - 4, ky - 4, 9, 9);
                    ctx.fillStyle = u.pxBranch;
                    ctx.fillRect(kx - 3, ky - 3, 7, 7);
                    ctx.fillStyle = u.pxBranchLight;
                    ctx.fillRect(kx - 2, ky - 2, 5, 2);
                    ctx.fillStyle = u.pxBorderGold;
                    ctx.fillRect(kx - 1, ky - 1, 3, 3);
                    ctx.fillStyle = u.pxGoldRim;
                    ctx.fillRect(kx - 1, ky - 1, 1, 1);
                }

                // 7. Декор (листья, мох, ягоды, роса)
                for (let d = 0; d < decor.length; d++) {
                    const item = decor[d];
                    const n = nodes[item.node];
                    if (!n) continue;
                    const sway = Math.max(-2, Math.min(2, Math.round((n.x - n.px) * 0.55)));
                    const dx = Math.round(n.x + item.ox + sway);
                    const dy = Math.round(n.y + item.oy);

                    if (item.type === "moss") u.drawMossTuft(ctx, dx, dy + 2, item.flipX);
                    else if (item.type === "maple") u.drawAutumnLeaf(ctx, dx, dy, item.tone, item.flipX, item.flipY);
                    else if (item.type === "small") u.drawSmallLeaf(ctx, dx, dy, item.tone, item.flipX, item.flipY);
                    else if (item.type === "berry") u.drawBerryDrop(ctx, dx, dy, item.flipX);
                    else if (item.type === "dew") drawDew(dx, dy);
                }

                // 8. Золотая точка-индикатор на схваченном / подсвеченном узле
                const hiIdx = span.dragging ? span._dragIdx : span._hoverIdx;
                if (hiIdx >= 0 && hiIdx < nodes.length) {
                    const hn = nodes[hiIdx];
                    ctx.fillStyle = u.pxOutline;
                    ctx.fillRect(Math.round(hn.x) - 2, Math.round(hn.y) - 2, 5, 5);
                    ctx.fillStyle = span.dragging ? u.pxLanternCore : u.pxGoldLight;
                    ctx.fillRect(Math.round(hn.x) - 1, Math.round(hn.y) - 1, 3, 3);
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: span.dragging ? Qt.ClosedHandCursor : (span._hoverIdx >= 0 ? Qt.OpenHandCursor : Qt.ArrowCursor)

            onPositionChanged: function(mouse) {
                const mx = mouse.x;
                const my = mouse.y;
                const mvx = span._lastMx >= 0 ? Math.max(-18, Math.min(18, mx - span._lastMx)) : 0;
                const mvy = span._lastMy >= 0 ? Math.max(-18, Math.min(18, my - span._lastMy)) : 0;
                span._lastMx = mx;
                span._lastMy = my;

                if (span.dragging && span._dragIdx >= 0) {
                    span._dragTargetX = mx;
                    span._dragTargetY = my;
                    span.wakePhysics();
                    return;
                }

                const prevHover = span._hoverIdx;
                span._hoverIdx = span.findNearestFreeNode(mx, my, 26);
                if (span._hoverIdx !== prevHover) spanCanvas.requestPaint();

                if (Math.hypot(mvx, mvy) > 0.7) {
                    span.applyRadialImpulse(mx, my, 30, mvx * 0.45, mvy * 0.45);
                }
            }

            onExited: {
                span._lastMx = -1;
                span._lastMy = -1;
                if (span._hoverIdx !== -1) {
                    span._hoverIdx = -1;
                    spanCanvas.requestPaint();
                }
            }

            onPressed: function(mouse) {
                if (mouse.button === Qt.LeftButton) {
                    const idx = span.findNearestFreeNode(mouse.x, mouse.y, 44);
                    if (idx >= 0) {
                        span._dragIdx = idx;
                        span._dragTargetX = mouse.x;
                        span._dragTargetY = mouse.y;
                        span.dragging = true;
                        span.wakePhysics();
                        spanCanvas.requestPaint();
                    } else {
                        span.applyRadialImpulse(mouse.x, mouse.y, 48, 0, 5.5);
                    }
                } else if (mouse.button === Qt.RightButton) {
                    const dir = (mouse.x < span.width * 0.5) ? 4.5 : -4.5;
                    span.applyRadialImpulse(mouse.x, mouse.y, 46, dir, 8.5);
                }
            }

            onReleased: {
                if (span.dragging) {
                    span.dragging = false;
                    span._dragIdx = -1;
                    span.wakePhysics();
                }
            }

            onCanceled: {
                span.dragging = false;
                span._dragIdx = -1;
                span.wakePhysics();
            }
        }
    }

    VineSpan {
        id: leftSpan
        ui: vinesRoot.ui
        barShown: vinesRoot.barWindow.shown
        isLeftSide: true
        breezeEnabled: vinesRoot.breezeEnabled
        perfMode: vinesRoot.ui !== null && vinesRoot.ui.perfMode
        x: vinesRoot.leftSpanStart
        y: 0
        width: Math.max(0, vinesRoot.leftSpanEnd - vinesRoot.leftSpanStart)
        height: vinesRoot.canvasH
    }

    VineSpan {
        id: rightSpan
        ui: vinesRoot.ui
        barShown: vinesRoot.barWindow.shown
        isLeftSide: false
        breezeEnabled: vinesRoot.breezeEnabled
        perfMode: vinesRoot.ui !== null && vinesRoot.ui.perfMode
        x: vinesRoot.rightSpanStart
        y: 0
        width: Math.max(0, vinesRoot.rightSpanEnd - vinesRoot.rightSpanStart)
        height: vinesRoot.canvasH
    }
}