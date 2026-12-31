pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    required property var host

    property bool showCrossLinks: true
    property var _cachedGraph: ({ nodes: [], edges: [], crossEdges: [] })
    property string _hoveredId: ""

    color: "#110d17"
    border.width: 2
    border.color: "#0d0805"
    clip: true

    // Inner brass bevel frame
    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        color: "transparent"
        border.width: 1
        border.color: "#6e4f23"
        z: 10
    }

    // Subtle radial-like vignette backdrop (static, 0% CPU)
    Rectangle {
        anchors.centerIn: parent
        width: Math.round(Math.min(parent.width, parent.height) * 0.92)
        height: width
        radius: Math.round(width / 2)
        color: "#1d1728"
        opacity: 0.72
        z: 0
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.round(Math.min(parent.width, parent.height) * 0.56)
        height: width
        radius: Math.round(width / 2)
        color: "#261c36"
        opacity: 0.45
        z: 0
    }

    // Seeded deterministic PRNG (Mulberry32)
    function makeRng(seed: int): var {
        let s = (seed >>> 0) || 1;
        return function() {
            s = (s + 0x6D2B79F5) >>> 0;
            let t = Math.imul(s ^ (s >>> 15), 1 | s);
            t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296.0;
        };
    }

    function branchOf(it: var): string {
        if (!it) return "code";
        if (it.pinned) return "pin";
        if (it.type === "image") return "img";
        if (it.type === "ocr" || it._isUrl) return "url";
        return "code";
    }

    function branchColor(b: string): string {
        if (b === "img") return "#57a0d3";
        if (b === "pin") return "#649c4f";
        if (b === "url") return "#b34532";
        return "#e5a03b";
    }

    function branchLightColor(b: string): string {
        if (b === "img") return "#8cc8f2";
        if (b === "pin") return "#9be084";
        if (b === "url") return "#f3a195";
        return "#f0b64d";
    }

    function shortKind(it: var): string {
        if (!it) return "TXT";
        if (it.type === "image") return (it.subtype || "PNG").toUpperCase();
        if (it.type === "ocr") return "OCR";
        if (it._isUrl) return "URL";
        const c = String(it.content || "").trimStart();
        if (c.startsWith("<!DOCTYPE") || c.startsWith("<html") || c.startsWith("<div") || c.startsWith("<svg")) return "HTML";
        if (it._subUpper && it._subUpper !== "TXT") return it._subUpper.slice(0, 6);
        return "TXT";
    }

    function formatSizeSub(it: var): string {
        if (!it) return "";
        if (it.type === "image") {
            return (it.width > 0 && it.height > 0) ? (it.width + "×" + it.height) : "BITMAP";
        }
        if (it.pinned) return "PINNED";
        if (it._isUrl) return "LINK";
        if (it.type === "ocr") return "EXTRACTED";
        const len = String(it.content || "").length;
        if (len >= 1000) return (len / 1000).toFixed(1) + "K CHARS";
        return len + " CHARS";
    }

    function buildLabel(it: var, idx: int): string {
        const num = idx < 9 ? ("0" + (idx + 1)) : ("" + (idx + 1));
        const kind = shortKind(it);
        if (it.type === "image") return "IMG " + num + " · " + kind;
        if (it.pinned) return "PIN " + num + " · " + kind;
        if (it._isUrl) return "URL " + num + " · LINK";
        if (it.type === "ocr") return "OCR " + num + " · NOTE";
        return "CLIP " + num + " · " + kind;
    }

    function computeGraph(): var {
        const w = Math.max(420, root.width);
        const h = Math.max(320, root.height);
        const cx = w * 0.5;
        const cy = h * 0.51;
        const seed = (root.host ? root.host.webSeed : 1) * 7919 + (root.host ? root.host.activeTab : 0) * 131 + 42;
        const rng = makeRng(seed);

        const items = (root.host && root.host.filteredItems) ? root.host.filteredItems : [];
        const total = (root.host && root.host.allItems) ? root.host.allItems.length : items.length;

        const nodes = [{
            id: "__core__",
            itemId: "",
            index: -1,
            core: true,
            branch: "core",
            x: cx,
            y: cy,
            label: "MAIN POOL",
            sub: total + " CLIPS",
            color: "#f0b64d",
            parentId: "",
            imagePath: ""
        }];

        // Bucket up to 16 filtered items across 4 quadrants so web stays crisp and balanced
        const buckets = { code: [], img: [], pin: [], url: [] };
        const maxPerBranch = 4;
        const maxTotal = 16;
        let picked = 0;

        for (let i = 0; i < items.length && picked < maxTotal; i++) {
            const it = items[i];
            if (!it || !it.id) continue;
            const b = branchOf(it);
            if (buckets[b].length < maxPerBranch) {
                buckets[b].push({ it: it, idx: i });
                picked++;
            }
        }
        // Fill remaining slots if some branch is sparse
        if (picked < Math.min(items.length, maxTotal)) {
            const seen = {};
            const bKeys = ["code", "img", "pin", "url"];
            for (let k = 0; k < bKeys.length; k++) {
                const arr = buckets[bKeys[k]];
                for (let j = 0; j < arr.length; j++) seen[arr[j].it.id] = true;
            }
            for (let i = 0; i < items.length && picked < maxTotal; i++) {
                const it = items[i];
                if (!it || !it.id || seen[it.id]) continue;
                const b = branchOf(it);
                if (buckets[b].length < 6) {
                    buckets[b].push({ it: it, idx: i });
                    seen[it.id] = true;
                    picked++;
                }
            }
        }

        // Base quadrant angles (radians): NW=code, NE=img, SW=pin, SE=url
        const qBase = {
            code: Math.PI * 1.23,
            img:  Math.PI * 1.77,
            pin:  Math.PI * 0.77,
            url:  Math.PI * 0.23
        };

        const rxMax = Math.max(175, Math.min(w * 0.41, 315));
        const ryMax = Math.max(135, Math.min(h * 0.37, 235));
        const padX = 76;
        const padTop = 76;
        const padBot = 46;

        const edges = [];
        const byBranchNodes = { code: [], img: [], pin: [], url: [] };

        const bOrder = ["code", "img", "pin", "url"];
        for (let bi = 0; bi < bOrder.length; bi++) {
            const bKey = bOrder[bi];
            const arr = buckets[bKey];
            const baseA = qBase[bKey];
            let prevId = "__core__";

            for (let j = 0; j < arr.length; j++) {
                const entry = arr[j];
                const it = entry.it;
                const ringFrac = j === 0 ? (0.43 + rng() * 0.08)
                               : j === 1 ? (0.78 + rng() * 0.14)
                               : j === 2 ? (0.80 + rng() * 0.16)
                               : (0.58 + rng() * 0.30);

                // Spread nodes within quadrant + subtle seeded jitter
                const spreadStep = (j === 0) ? (rng() - 0.5) * 0.14
                                 : (j === 1) ? -0.28 + (rng() - 0.5) * 0.14
                                 : (j === 2) ?  0.29 + (rng() - 0.5) * 0.14
                                 : (j - 2.5) * 0.36 + (rng() - 0.5) * 0.18;

                const ang = baseA + spreadStep;
                let nx = cx + Math.cos(ang) * rxMax * ringFrac;
                let ny = cy + Math.sin(ang) * ryMax * ringFrac;
                nx = Math.max(padX, Math.min(w - padX, nx));
                ny = Math.max(padTop, Math.min(h - padBot, ny));

                // Simple repulsion pass to avoid label/node overlaps
                for (let iter = 0; iter < 4; iter++) {
                    for (let m = 0; m < nodes.length; m++) {
                        const o = nodes[m];
                        const dx = nx - o.x;
                        const dy = ny - o.y;
                        const dist = Math.sqrt(dx * dx + dy * dy);
                        const minD = o.core ? 116 : 96;
                        if (dist > 0.01 && dist < minD) {
                            const push = (minD - dist) * 0.58;
                            nx += (dx / dist) * push;
                            ny += (dy / dist) * push;
                        }
                    }
                    nx = Math.max(padX, Math.min(w - padX, nx));
                    ny = Math.max(padTop, Math.min(h - padBot, ny));
                }

                const nodeObj = {
                    id: String(it.id),
                    itemId: String(it.id),
                    index: entry.idx,
                    core: false,
                    branch: bKey,
                    x: Math.round(nx),
                    y: Math.round(ny),
                    label: buildLabel(it, entry.idx),
                    sub: formatSizeSub(it),
                    color: branchColor(bKey),
                    parentId: prevId,
                    imagePath: it.type === "image" ? String(it.imagePath || "") : ""
                };
                nodes.push(nodeObj);
                byBranchNodes[bKey].push(nodeObj);

                // Curved parent -> child edge with randomized perpendicular bend
                const bend = (rng() < 0.5 ? -1 : 1) * (20 + rng() * 44);
                const sShift = (rng() - 0.5) * 0.30;
                edges.push({
                    fromId: prevId,
                    toId: nodeObj.id,
                    bend: bend,
                    sShift: sShift,
                    color: branchColor(bKey)
                });

                // First node is branch hub; subsequent nodes attach to hub or chain organically
                if (j === 0) prevId = nodeObj.id;
                else if (rng() < 0.35) prevId = nodeObj.id;
            }
        }

        // Randomized cross-category Bezier bridges (URL <-> HTML/CODE <-> IMAGES <-> PINNED)
        const crossEdges = [];
        const pairs = [
            ["code", "url"],
            ["code", "img"],
            ["img",  "url"],
            ["pin",  "code"],
            ["pin",  "url"],
            ["pin",  "img"]
        ];
        const usedPairKeys = {};
        for (let pi = 0; pi < pairs.length; pi++) {
            const ba = pairs[pi][0];
            const bb = pairs[pi][1];
            const listA = byBranchNodes[ba];
            const listB = byBranchNodes[bb];
            if (listA.length === 0 || listB.length === 0) continue;

            // Always connect at least 1 bridge for core pairs (code-url, code-img, img-url)
            const mustConnect = pi < 3;
            const bridgeCount = mustConnect ? (rng() < 0.42 ? 2 : 1) : (rng() < 0.72 ? 1 : 0);

            for (let bc = 0; bc < bridgeCount; bc++) {
                const aNode = listA[Math.floor(rng() * listA.length)];
                const bNode = listB[Math.floor(rng() * listB.length)];
                const pk = aNode.id + "::" + bNode.id;
                if (usedPairKeys[pk]) continue;
                usedPairKeys[pk] = true;

                // Two independent control-point offsets for sweeping organic S/C curves
                const curveAmp1 = (rng() < 0.5 ? -1 : 1) * (42 + rng() * 98);
                const curveAmp2 = (rng() < 0.5 ? -1 : 1) * (36 + rng() * 92);
                const t1 = 0.24 + rng() * 0.18;
                const t2 = 0.58 + rng() * 0.18;
                crossEdges.push({
                    fromId: aNode.id,
                    toId: bNode.id,
                    fromColor: aNode.color,
                    toColor: bNode.color,
                    amp1: curveAmp1,
                    amp2: curveAmp2,
                    t1: t1,
                    t2: t2,
                    dashed: rng() < 0.45
                });
            }
        }

        return { nodes: nodes, edges: edges, crossEdges: crossEdges, cx: cx, cy: cy };
    }

    function ancestorSetFor(activeId: string, nodes: var): var {
        const map = {};
        for (let i = 0; i < nodes.length; i++) map[nodes[i].id] = nodes[i];
        const set = {};
        let cur = map[activeId];
        let guard = 0;
        while (cur && guard < 32) {
            set[cur.id] = true;
            cur = cur.parentId ? map[cur.parentId] : null;
            guard++;
        }
        return set;
    }

    function rebuildAndPaint(): void {
        _cachedGraph = computeGraph();
        webCanvas.requestPaint();
    }

    readonly property string activeNodeId: {
        if (!root.host || !root.host.curItem || !root.host.curItem.id) return "__core__";
        return String(root.host.curItem.id);
    }

    onWidthChanged: rebuildTimer.restart()
    onHeightChanged: rebuildTimer.restart()
    onActiveNodeIdChanged: webCanvas.requestPaint()
    onShowCrossLinksChanged: webCanvas.requestPaint()
    on_HoveredIdChanged: webCanvas.requestPaint()

    Connections {
        target: root.host
        function onFilteredItemsChanged(): void { rebuildTimer.restart(); }
        function onAllItemsChanged(): void { rebuildTimer.restart(); }
        function onWebSeedChanged(): void { rebuildTimer.restart(); }
        function onActiveTabChanged(): void { rebuildTimer.restart(); }
    }

    Timer {
        id: rebuildTimer
        interval: 30
        onTriggered: root.rebuildAndPaint()
    }

    Component.onCompleted: rebuildAndPaint()

    // Curves Canvas (Cooperative, 0% idle CPU — only paints on requestPaint)
    Canvas {
        id: webCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        z: 2

        function evalCubic(p0: real, p1: real, p2: real, p3: real, t: real): real {
            const mt = 1.0 - t;
            return mt * mt * mt * p0 + 3 * mt * mt * t * p1 + 3 * mt * t * t * p2 + t * t * t * p3;
        }

        onPaint: {
            const ctx = getContext("2d");
            if (!ctx || width <= 0 || height <= 0) return;
            ctx.clearRect(0, 0, width, height);

            const g = root._cachedGraph;
            if (!g || !g.nodes || g.nodes.length === 0) return;

            const cx = g.cx || (width * 0.5);
            const cy = g.cy || (height * 0.51);
            const maxR = Math.min(width, height) * 0.44;

            // 1. Spider-web concentric dashed rings
            ctx.save();
            ctx.strokeStyle = "#2b233a";
            ctx.lineWidth = 1;
            ctx.setLineDash([4, 5]);
            const ringFracs = [0.34, 0.66, 0.98];
            for (let ri = 0; ri < ringFracs.length; ri++) {
                ctx.beginPath();
                ctx.arc(cx, cy, maxR * ringFracs[ri], 0, Math.PI * 2);
                ctx.stroke();
            }
            ctx.restore();

            // 2. Radial silk threads (8 spokes)
            ctx.save();
            ctx.strokeStyle = "#221c2e";
            ctx.lineWidth = 1;
            for (let a = 0; a < 360; a += 45) {
                const rad = (a * Math.PI) / 180.0;
                ctx.beginPath();
                ctx.moveTo(cx, cy);
                ctx.lineTo(cx + Math.cos(rad) * width * 0.48, cy + Math.sin(rad) * height * 0.48);
                ctx.stroke();
            }
            ctx.restore();

            // Build node lookup
            const map = {};
            for (let i = 0; i < g.nodes.length; i++) map[g.nodes[i].id] = g.nodes[i];
            const focusId = root._hoveredId !== "" ? root._hoveredId : root.activeNodeId;
            const activeSet = root.ancestorSetFor(root.activeNodeId, g.nodes);

            // 3. Randomized cross-category curved Bezier bridges (URL <-> CODE/HTML <-> IMG <-> PIN)
            if (root.showCrossLinks && g.crossEdges) {
                for (let ci = 0; ci < g.crossEdges.length; ci++) {
                    const ce = g.crossEdges[ci];
                    const a = map[ce.fromId];
                    const b = map[ce.toId];
                    if (!a || !b) continue;

                    const dx = b.x - a.x;
                    const dy = b.y - a.y;
                    const dist = Math.max(1, Math.sqrt(dx * dx + dy * dy));
                    const nx = -dy / dist;
                    const ny = dx / dist;

                    const cp1x = a.x + dx * ce.t1 + nx * ce.amp1;
                    const cp1y = a.y + dy * ce.t1 + ny * ce.amp1;
                    const cp2x = a.x + dx * ce.t2 + nx * ce.amp2;
                    const cp2y = a.y + dy * ce.t2 + ny * ce.amp2;

                    const lit = (focusId === a.id || focusId === b.id || root.activeNodeId === a.id || root.activeNodeId === b.id);

                    ctx.save();
                    if (ce.dashed && !lit) ctx.setLineDash([5, 5]);
                    const grad = ctx.createLinearGradient(a.x, a.y, b.x, b.y);
                    grad.addColorStop(0.0, ce.fromColor);
                    grad.addColorStop(0.5, lit ? "#f0b64d" : "#7e6888");
                    grad.addColorStop(1.0, ce.toColor);

                    if (lit) {
                        ctx.globalAlpha = 0.24;
                        ctx.strokeStyle = "#f0b64d";
                        ctx.lineWidth = 5.5;
                        ctx.beginPath();
                        ctx.moveTo(a.x, a.y);
                        ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, b.x, b.y);
                        ctx.stroke();
                    }

                    ctx.globalAlpha = lit ? 0.92 : 0.36;
                    ctx.strokeStyle = grad;
                    ctx.lineWidth = lit ? 2.1 : 1.25;
                    ctx.beginPath();
                    ctx.moveTo(a.x, a.y);
                    ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, b.x, b.y);
                    ctx.stroke();

                    // Pixel diamond spark at curve midpoint (t = 0.5)
                    const mx = evalCubic(a.x, cp1x, cp2x, b.x, 0.5);
                    const my = evalCubic(a.y, cp1y, cp2y, b.y, 0.5);
                    ctx.setLineDash([]);
                    ctx.globalAlpha = lit ? 1.0 : 0.55;
                    ctx.fillStyle = lit ? "#f0b64d" : "#9c82a8";
                    ctx.fillRect(Math.round(mx - 2.5), Math.round(my - 2.5), 5, 5);
                    ctx.fillStyle = lit ? "#f3e8d0" : "#1b1524";
                    ctx.fillRect(Math.round(mx - 1), Math.round(my - 1), 2, 2);
                    ctx.restore();
                }
            }

            // 4. Parent -> Child curved progression edges
            for (let ei = 0; ei < g.edges.length; ei++) {
                const e = g.edges[ei];
                const p = map[e.fromId];
                const c = map[e.toId];
                if (!p || !c) continue;

                const dx = c.x - p.x;
                const dy = c.y - p.y;
                const dist = Math.max(1, Math.sqrt(dx * dx + dy * dy));
                const nx = -dy / dist;
                const ny = dx / dist;

                const cp1x = p.x + dx * (0.33 + e.sShift * 0.25) + nx * e.bend;
                const cp1y = p.y + dy * (0.33 + e.sShift * 0.25) + ny * e.bend;
                const cp2x = p.x + dx * (0.67 - e.sShift * 0.25) - nx * (e.bend * 0.35);
                const cp2y = p.y + dy * (0.67 - e.sShift * 0.25) - ny * (e.bend * 0.35);

                const lit = Boolean(activeSet[p.id] && activeSet[c.id]);

                ctx.save();
                if (lit) {
                    ctx.strokeStyle = "#f0b64d";
                    ctx.globalAlpha = 0.22;
                    ctx.lineWidth = 6.5;
                    ctx.beginPath();
                    ctx.moveTo(p.x, p.y);
                    ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, c.x, c.y);
                    ctx.stroke();

                    ctx.globalAlpha = 0.96;
                    ctx.strokeStyle = "#f0b64d";
                    ctx.lineWidth = 2.6;
                    ctx.beginPath();
                    ctx.moveTo(p.x, p.y);
                    ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, c.x, c.y);
                    ctx.stroke();

                    ctx.globalAlpha = 0.45;
                    ctx.strokeStyle = "#f3e8d0";
                    ctx.lineWidth = 1.0;
                    ctx.beginPath();
                    ctx.moveTo(p.x, p.y);
                    ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, c.x, c.y);
                    ctx.stroke();
                } else {
                    ctx.globalAlpha = 0.56;
                    ctx.strokeStyle = "#5c4532";
                    ctx.lineWidth = 1.5;
                    ctx.beginPath();
                    ctx.moveTo(p.x, p.y);
                    ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, c.x, c.y);
                    ctx.stroke();
                }
                ctx.restore();
            }
        }
    }

    // Top HUD Overlay
    RowLayout {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 10
        spacing: 8
        z: 8

        // RPG Rank / XP card
        Rectangle {
            id: rankCard
            readonly property int totalCount: root.host ? root.host.poolCounts[0] : 0
            readonly property int lvl: Math.max(1, Math.min(99, Math.floor(totalCount / 16)))
            readonly property real xpFrac: Math.min(1.0, totalCount / 256.0)
            Layout.preferredHeight: 28
            Layout.preferredWidth: rankRow.implicitWidth + 18
            color: "#18110c"
            border.width: 2
            border.color: "#c8943e"

            RowLayout {
                id: rankRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: "ARCHIVE WEB · LVL " + rankCard.lvl
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "Silkscreen"
                    font.pixelSize: 10
                    font.bold: true
                    color: "#f0b64d"
                }

                Rectangle {
                    Layout.preferredWidth: 82
                    Layout.preferredHeight: 8
                    color: "#0b090f"
                    border.width: 1
                    border.color: "#6e4f23"
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.margins: 1
                        width: Math.max(0, Math.round((parent.width - 2) * rankCard.xpFrac))
                        color: "#f0b64d"
                    }
                }

                Text {
                    text: rankCard.totalCount + " / 256 SLOTS"
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 9
                    font.bold: true
                    color: "#f3e8d0"
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Branch filter legend buttons
        Row {
            spacing: 5
            Repeater {
                model: [
                    { label: "CODE",    color: "#e5a03b", textCol: "#f0b64d", tab: 2 },
                    { label: "IMAGES",  color: "#57a0d3", textCol: "#8cc8f2", tab: 3 },
                    { label: "PINNED",  color: "#649c4f", textCol: "#9be084", tab: 1 },
                    { label: "OCR/URL", color: "#b34532", textCol: "#f3a195", tab: 5 }
                ]

                Rectangle {
                    id: bTag
                    required property var modelData
                    readonly property bool isActive: root.host && root.host.activeTab === modelData.tab
                    width: Math.round(bTagTxt.implicitWidth + 14)
                    height: 24
                    color: isActive ? modelData.color : "#140f1b"
                    border.width: 1
                    border.color: modelData.color

                    Text {
                        id: bTagTxt
                        anchors.centerIn: parent
                        text: bTag.modelData.label
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 9
                        font.bold: true
                        color: bTag.isActive ? "#120c08" : bTag.modelData.textCol
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!root.host) return;
                            root.host.activeTab = (root.host.activeTab === bTag.modelData.tab) ? 0 : bTag.modelData.tab;
                        }
                    }
                }
            }
        }

        // Toggle cross-links & reweave buttons
        Rectangle {
            Layout.preferredWidth: Math.round(linksTxt.implicitWidth + 12)
            Layout.preferredHeight: 24
            color: root.showCrossLinks ? "#2b2038" : "#140f1b"
            border.width: 1
            border.color: root.showCrossLinks ? "#f0b64d" : "#6e4f23"
            Text {
                id: linksTxt
                anchors.centerIn: parent
                text: "∿ ARC"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 9
                font.bold: true
                color: root.showCrossLinks ? "#f0b64d" : "#9e8fb0"
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.showCrossLinks = !root.showCrossLinks
            }
        }

        Rectangle {
            Layout.preferredWidth: Math.round(reweaveTxt.implicitWidth + 12)
            Layout.preferredHeight: 24
            color: reweaveM.containsMouse ? "#38271b" : "#18110c"
            border.width: 1
            border.color: "#c8943e"
            Text {
                id: reweaveTxt
                anchors.centerIn: parent
                text: "↻ WEB"
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 9
                font.bold: true
                color: "#f0b64d"
            }
            MouseArea {
                id: reweaveM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.host) root.host.reweaveWeb()
            }
        }
    }

    // Interactive Skill-Web Nodes
    Item {
        id: nodesLayer
        anchors.fill: parent
        z: 5

        Repeater {
            model: root._cachedGraph.nodes || []

            Item {
                id: nodeItem
                required property var modelData
                readonly property bool isCore: Boolean(modelData.core)
                readonly property bool isSel: isCore ? (root.activeNodeId === "__core__") : (root.activeNodeId === modelData.id)
                readonly property bool isHov: root._hoveredId === modelData.id
                readonly property int boxSize: isCore ? 72 : 52

                x: Math.round(modelData.x - width / 2)
                y: Math.round(modelData.y - boxSize / 2)
                width: Math.max(boxSize + 24, labelBox.width + 6)
                height: boxSize + 38
                z: isSel ? 9 : (isHov ? 8 : (isCore ? 6 : 4))

                // Subtle gold halo when selected
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -5
                    width: nodeItem.boxSize + 10
                    height: nodeItem.boxSize + 10
                    color: "#f0b64d"
                    opacity: nodeItem.isSel ? 0.22 : (nodeItem.isCore ? 0.12 : 0.0)
                }

                // Node square frame
                Rectangle {
                    id: hexBox
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 0
                    width: nodeItem.boxSize
                    height: nodeItem.boxSize
                    color: nodeItem.isCore ? "#2b1d12" : (nodeItem.isSel ? "#2e2014" : "#1b1524")
                    border.width: nodeItem.isCore ? 3 : (nodeItem.isSel ? 2 : 2)
                    border.color: (nodeItem.isCore || nodeItem.isSel) ? "#f0b64d" : (nodeItem.isHov ? "#f3e8d0" : "#6e4f23")

                    // Inner dark recess border
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        color: "transparent"
                        border.width: 2
                        border.color: nodeItem.isCore ? "#140c07" : "#0d0a12"
                    }

                    // Image thumbnail if clip is an image
                    Loader {
                        anchors.centerIn: parent
                        width: 36
                        height: 36
                        active: nodeItem.modelData.imagePath !== ""
                        sourceComponent: Component {
                            Image {
                                source: "file://" + String(nodeItem.modelData.imagePath).replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F")
                                sourceSize: Qt.size(72, 72)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                mipmap: false
                            }
                        }
                    }

                    // Crisp pixel gem icon (for core and non-image nodes)
                    Item {
                        anchors.centerIn: parent
                        visible: nodeItem.modelData.imagePath === ""
                        width: nodeItem.isCore ? 28 : 20
                        height: width

                        Rectangle {
                            anchors.fill: parent
                            color: nodeItem.modelData.color
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.62)
                            height: width
                            color: "#140c07"
                            opacity: 0.45
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.36)
                            height: width
                            color: "#f3e8d0"
                        }
                    }
                }

                // Label pill
                Rectangle {
                    id: labelBox
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: hexBox.bottom
                    anchors.topMargin: 4
                    width: Math.round(lblTxt.implicitWidth + 12)
                    height: 16
                    color: "#100d15"
                    border.width: 1
                    border.color: nodeItem.isSel ? "#f0b64d" : "#6e4f23"

                    Text {
                        id: lblTxt
                        anchors.centerIn: parent
                        text: nodeItem.modelData.label
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 9
                        font.bold: true
                        color: nodeItem.isSel ? "#f0b64d" : "#f3e8d0"
                    }
                }

                // Sub text
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: labelBox.bottom
                    anchors.topMargin: 2
                    text: nodeItem.modelData.sub
                    textFormat: Text.PlainText
                    renderType: Text.QtRendering
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 8
                    color: "#9e8fb0"
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root._hoveredId = nodeItem.modelData.id
                    onExited: if (root._hoveredId === nodeItem.modelData.id) root._hoveredId = ""
                    onClicked: {
                        if (!root.host) return;
                        if (nodeItem.isCore) {
                            root.host.activeTab = 0;
                            root.host.reweaveWeb();
                        } else {
                            root.host.selectById(nodeItem.modelData.id);
                        }
                    }
                    onDoubleClicked: {
                        if (!root.host || nodeItem.isCore) return;
                        root.host.selectById(nodeItem.modelData.id);
                        root.host.activateCurrentItem(false);
                    }
                }
            }
        }
    }

    // Empty state hint
    Rectangle {
        visible: root.host && root.host.filteredItems.length === 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        width: Math.round(emptyTxt.implicitWidth + 24)
        height: 30
        color: "#18110c"
        border.width: 1
        border.color: "#c8943e"
        z: 9
        Text {
            id: emptyTxt
            anchors.centerIn: parent
            text: "NO CLIPS MATCH FILTER — CLEAR SEARCH OR SWITCH BRANCH"
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 10
            font.bold: true
            color: "#f0b64d"
        }
    }
}
