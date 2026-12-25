// =========================================================================
// [Studio] LOGIC EDITOR — 4-State Digital Circuit Simulator & Schematic Studio
// - Pure JS engine (LogicEngine.js): 0 | 1 | X | ERR, oscillation & conflict guard
// - Pan (Middle-drag / Space+drag) & Zoom (Wheel), dotted grid, Bezier wires
// - Full palette: INPUT/CLOCK/OUTPUT/7-SEG, Gates (2/3/4 in), MUX/DEMUX/HA/FA,
//   rising-edge SR/D/JK/T flip-flops, 3 built-in presets
// - Truth Table (<= 6 inputs / 64 rows), active row highlight, click-to-drive,
//   Markdown/CSV/LaTeX copy, .logic.json save, SVG & PNG (grabToImage -> wl-copy)
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "LogicEngine.js" as LogicEngine

Item {
    id: lgRoot
    anchors.fill: parent

    readonly property string renderHelper: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_render_helper"
    readonly property string activePath: StudioRouter.activePath

    // --- Circuit & Simulation State ---
    property string circuitName: "Half Adder"
    property var nodes: []
    property var wires: []
    property var simResult: ({ nodeOutputs: {}, nodeInputs: {}, wireValues: {}, conflicts: [], oscillating: false, iterations: 0 })
    property string selectedNodeId: ""
    property var selectedNodeIds: []
    property string editingNodeId: ""
    property string hoveredWireId: ""
    property int gateInputCount: 2 // 2 | 3 | 4

    // --- Clock, Timing Diagram & Undo/Redo State ---
    property bool clockPlaying: false
    property real clockFreqHz: 1.0
    property var undoStack: []
    property var redoStack: []
    property bool truthTableOpen: true
    property string rightDrawerTab: "table" // "table" | "timing"
    property var truthTableData: ({ ok: false, rows: [] })
    property var timingHistory: [] // [{ signals: { nodeId: 0|1|'X'|'ERR' } }], max 32 samples
    property int timingVersion: 0

    // --- Box Multi-Select State ---
    property bool boxSelecting: false
    property real boxStartX: 0
    property real boxStartY: 0
    property real boxCurX: 0
    property real boxCurY: 0

    readonly property bool isSequentialCircuit: {
        for (let i = 0; i < nodes.length; i++) {
            const t = nodes[i].type;
            if (t === "CLOCK" || t === "DFF" || t === "SRFF" || t === "JKFF" || t === "TFF") return true;
        }
        return !!(truthTableData && truthTableData.isSequential);
    }

    function isNodeSelected(nid) {
        return selectedNodeIds.indexOf(nid) !== -1;
    }

    function setSingleSelection(nid) {
        selectedNodeId = nid || "";
        selectedNodeIds = nid ? [nid] : [];
    }

    function clearSelection() {
        selectedNodeId = "";
        selectedNodeIds = [];
        editingNodeId = "";
    }

    function getTrackedTimingNodes() {
        const list = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (n.type === "CLOCK" || n.type === "INPUT" || n.type === "OUTPUT" ||
                n.type === "DFF" || n.type === "SRFF" || n.type === "JKFF" || n.type === "TFF") {
                list.push(n);
            }
            if (list.length >= 8) break;
        }
        return list;
    }

    function recordTimingSample() {
        const tracked = getTrackedTimingNodes();
        if (tracked.length === 0) return;
        const sigs = {};
        const insMap = (simResult && simResult.nodeInputs) ? simResult.nodeInputs : {};
        const outsMap = (simResult && simResult.nodeOutputs) ? simResult.nodeOutputs : {};
        for (let i = 0; i < tracked.length; i++) {
            const n = tracked[i];
            if (n.type === "INPUT" || n.type === "CLOCK") {
                sigs[n.id] = n.value ? 1 : 0;
            } else if (n.type === "OUTPUT") {
                const ni = insMap[n.id] || {};
                sigs[n.id] = ni["IN"] !== undefined ? ni["IN"] : "X";
            } else {
                const no = outsMap[n.id] || {};
                sigs[n.id] = no["Q"] !== undefined ? no["Q"] : (no["Y"] !== undefined ? no["Y"] : 0);
            }
        }
        let next = timingHistory.slice();
        next.push({ signals: sigs });
        if (next.length > 32) next.shift();
        timingHistory = next;
        timingVersion++;
    }

    function clearTimingHistory() {
        timingHistory = [];
        timingVersion++;
    }

    function fitViewToNodes() {
        if (!nodes || nodes.length === 0 || canvasViewport.width <= 40 || canvasViewport.height <= 40) {
            panX = 0; panY = 0; zoomLevel = 1.0;
            return;
        }
        let minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            const m = LogicEngine.nodeMeta(n.type, n.inputCount);
            minX = Math.min(minX, n.x);
            minY = Math.min(minY, n.y);
            maxX = Math.max(maxX, n.x + m.w);
            maxY = Math.max(maxY, n.y + m.h);
        }
        const pad = 48;
        const bw = Math.max(80, maxX - minX + pad * 2);
        const bh = Math.max(80, maxY - minY + pad * 2);
        const z = Math.max(0.45, Math.min(1.6, Math.min(canvasViewport.width / bw, canvasViewport.height / bh)));
        zoomLevel = z;
        panX = Math.round((canvasViewport.width - (maxX - minX) * z) * 0.5 - minX * z);
        panY = Math.round((canvasViewport.height - (maxY - minY) * z) * 0.5 - minY * z);
    }

    function renameNode(nid, newLabel) {
        const clean = String(newLabel || "").trim();
        editingNodeId = "";
        if (!nid || !clean) return;
        let changed = false;
        const next = nodes.map(n => {
            if (n.id === nid && n.label !== clean) {
                changed = true;
                return Object.assign({}, n, { label: clean });
            }
            return n;
        });
        if (!changed) return;
        pushUndoSnapshot();
        nodes = next;
        StudioRouter.activeDirty = true;
        refreshTruthTable();
        timingVersion++;
    }

    function deleteSelectedNodes() {
        const ids = selectedNodeIds.length > 0 ? selectedNodeIds.slice() : (selectedNodeId ? [selectedNodeId] : []);
        if (ids.length === 0) return;
        pushUndoSnapshot();
        const set = {};
        for (let i = 0; i < ids.length; i++) set[ids[i]] = true;
        nodes = nodes.filter(n => !set[n.id]);
        wires = wires.filter(w => !set[w.fromNode] && !set[w.toNode]);
        clearSelection();
        StudioRouter.activeDirty = true;
        runSimulation(true);
        refreshTruthTable();
    }

    function duplicateSelectedNodes() {
        const ids = selectedNodeIds.length > 0 ? selectedNodeIds.slice() : (selectedNodeId ? [selectedNodeId] : []);
        if (ids.length === 0) return;
        pushUndoSnapshot();
        const idMap = {};
        const nextNodes = nodes.slice();
        const newIds = [];
        const ts = Date.now() % 100000;
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            if (ids.indexOf(n.id) === -1) continue;
            const nid = n.type.toLowerCase() + "_" + ts + "_" + nextNodes.length;
            idMap[n.id] = nid;
            newIds.push(nid);
            const clone = Object.assign({}, n, {
                id: nid,
                x: Math.max(12, n.x + 24),
                y: Math.max(12, n.y + 24)
            });
            nextNodes.push(clone);
        }
        const nextWires = wires.slice();
        for (let i = 0; i < wires.length; i++) {
            const w = wires[i];
            if (idMap[w.fromNode] && idMap[w.toNode]) {
                nextWires.push({
                    id: "w_" + ts + "_" + nextWires.length,
                    fromNode: idMap[w.fromNode],
                    fromPin: w.fromPin,
                    toNode: idMap[w.toNode],
                    toPin: w.toPin
                });
            }
        }
        nodes = nextNodes;
        wires = nextWires;
        selectedNodeIds = newIds;
        selectedNodeId = newIds.length > 0 ? newIds[0] : "";
        StudioRouter.activeDirty = true;
        runSimulation(true);
        refreshTruthTable();
        showStatus("Дублировано узлов: " + newIds.length, false);
    }

    function deleteWireById(wid) {
        if (!wid) return;
        if (!wires.some(w => w.id === wid)) return;
        pushUndoSnapshot();
        wires = wires.filter(w => w.id !== wid);
        if (hoveredWireId === wid) hoveredWireId = "";
        StudioRouter.activeDirty = true;
        runSimulation(true);
        refreshTruthTable();
        showStatus("Провод удалён", false);
    }

    function _distToSegment(px, py, x1, y1, x2, y2) {
        const dx = x2 - x1, dy = y2 - y1;
        const l2 = dx * dx + dy * dy;
        if (l2 <= 1e-6) return Math.hypot(px - x1, py - y1);
        const t = Math.max(0, Math.min(1, ((px - x1) * dx + (py - y1) * dy) / l2));
        return Math.hypot(px - (x1 + t * dx), py - (y1 + t * dy));
    }

    function findWireAt(worldX, worldY) {
        if (!wires || wires.length === 0) return "";
        const nMap = {};
        for (let i = 0; i < nodes.length; i++) nMap[nodes[i].id] = nodes[i];
        const thresh = Math.max(7, 10 / Math.max(0.45, zoomLevel));
        let bestId = "";
        let bestDist = thresh;
        for (let wi = 0; wi < wires.length; wi++) {
            const w = wires[wi];
            const fn = nMap[w.fromNode], tn = nMap[w.toNode];
            if (!fn || !tn) continue;
            const fm = LogicEngine.nodeMeta(fn.type, fn.inputCount);
            const tm = LogicEngine.nodeMeta(tn.type, tn.inputCount);
            const fi = fm.outputs.indexOf(w.fromPin);
            const ti = tm.inputs.indexOf(w.toPin);
            if (fi < 0 || ti < 0) continue;
            const p1 = LogicEngine.pinPosition(fn, true, fi);
            const p2 = LogicEngine.pinPosition(tn, false, ti);
            const dx = Math.max(36, Math.abs(p2.x - p1.x) * 0.45);
            const c1x = p1.x + dx, c1y = p1.y;
            const c2x = p2.x - dx, c2y = p2.y;
            let prevX = p1.x, prevY = p1.y;
            for (let s = 1; s <= 14; s++) {
                const t = s / 14;
                const mt = 1 - t;
                const bx = mt*mt*mt*p1.x + 3*mt*mt*t*c1x + 3*mt*t*t*c2x + t*t*t*p2.x;
                const by = mt*mt*mt*p1.y + 3*mt*mt*t*c1y + 3*mt*t*t*c2y + t*t*t*p2.y;
                const d = _distToSegment(worldX, worldY, prevX, prevY, bx, by);
                if (d < bestDist) {
                    bestDist = d;
                    bestId = w.id;
                }
                prevX = bx; prevY = by;
            }
        }
        return bestId;
    }

    function updateBoxSelection() {
        const rx1 = Math.min(boxStartX, boxCurX);
        const ry1 = Math.min(boxStartY, boxCurY);
        const rx2 = Math.max(boxStartX, boxCurX);
        const ry2 = Math.max(boxStartY, boxCurY);
        const ids = [];
        for (let i = 0; i < nodes.length; i++) {
            const n = nodes[i];
            const m = LogicEngine.nodeMeta(n.type, n.inputCount);
            if (n.x + m.w >= rx1 && n.x <= rx2 && n.y + m.h >= ry1 && n.y <= ry2) {
                ids.push(n.id);
            }
        }
        selectedNodeIds = ids;
        selectedNodeId = ids.length > 0 ? ids[0] : "";
    }

    // --- Pan / Zoom / Wire Drag State ---
    property real panX: 0
    property real panY: 0
    property real zoomLevel: 1.0
    property bool spaceHeld: false

    property bool draggingWire: false
    property string wireFromNode: ""
    property string wireFromPin: ""
    property real wireStartX: 0
    property real wireStartY: 0
    property real wireCurX: 0
    property real wireCurY: 0

    property string statusMsg: ""
    property bool statusIsErr: false

    readonly property var builtInPresets: LogicEngine.presets()
    readonly property var paletteGroups: [
        { title: "ВХОДЫ / ВЫХОДЫ", items: ["INPUT", "CLOCK", "OUTPUT", "SEG7"] },
        { title: "ВЕНТИЛИ", items: ["BUF", "NOT", "AND", "OR", "NAND", "NOR", "XOR", "XNOR"] },
        { title: "БЛОКИ", items: ["MUX2", "DEMUX2", "HALF_ADDER", "FULL_ADDER"] },
        { title: "ТРИГГЕРЫ (EDGE)", items: ["DFF", "SRFF", "JKFF", "TFF"] }
    ]

    Component.onDestruction: {
        statusTimer.stop();
        clockTimer.stop();
    }

    function showStatus(msg, isErr) {
        statusMsg = msg || "";
        statusIsErr = !!isErr;
        if (msg) statusTimer.restart();
    }

    Timer {
        id: statusTimer
        interval: 3400
        repeat: false
        onTriggered: { lgRoot.statusMsg = ""; lgRoot.statusIsErr = false; }
    }

    Timer {
        id: clockTimer
        running: lgRoot.clockPlaying && StudioRouter.visible && StudioRouter.activeStudioId === "LogicEditor"
        interval: Math.max(80, Math.round(500 / Math.max(0.25, lgRoot.clockFreqHz)))
        repeat: true
        onTriggered: lgRoot.stepClock()
    }

    function snapshotCircuit() {
        return JSON.stringify({ name: circuitName, nodes: nodes, wires: wires });
    }

    function pushUndoSnapshot() {
        let next = undoStack.slice();
        next.push(snapshotCircuit());
        if (next.length > 40) next.shift();
        undoStack = next;
        redoStack = [];
    }

    function applySnapshot(jsonStr) {
        try {
            let d = JSON.parse(jsonStr);
            circuitName = d.name || "Circuit";
            nodes = d.nodes || [];
            wires = d.wires || [];
            selectedNodeId = "";
            runSimulation(true);
            refreshTruthTable();
        } catch (e) {}
    }

    function undoAction() {
        if (undoStack.length === 0) return;
        let u = undoStack.slice();
        let prev = u.pop();
        undoStack = u;
        let r = redoStack.slice();
        r.push(snapshotCircuit());
        redoStack = r;
        applySnapshot(prev);
    }

    function redoAction() {
        if (redoStack.length === 0) return;
        let r = redoStack.slice();
        let next = r.pop();
        redoStack = r;
        let u = undoStack.slice();
        u.push(snapshotCircuit());
        undoStack = u;
        applySnapshot(next);
    }

    function runSimulation(commitFfState) {
        let circ = { name: circuitName, nodes: nodes, wires: wires };
        let res = LogicEngine.simulate(circ, { maxIter: 64, commitState: commitFfState !== false });
        simResult = res;
        wireCanvas.requestPaint();
    }

    function refreshTruthTable() {
        if (!truthTableOpen) return;
        truthTableData = LogicEngine.generateTruthTable({ name: circuitName, nodes: nodes, wires: wires });
    }

    function loadPreset(presetObj) {
        if (!presetObj || !presetObj.circuit) return;
        pushUndoSnapshot();
        let c = JSON.parse(JSON.stringify(presetObj.circuit));
        circuitName = c.name || presetObj.name;
        nodes = c.nodes || [];
        wires = c.wires || [];
        clearSelection();
        clearTimingHistory();
        panX = 0; panY = 0; zoomLevel = 1.0;
        StudioRouter.activeDirty = true;
        runSimulation(true);
        recordTimingSample();
        refreshTruthTable();
        if (isSequentialCircuit) rightDrawerTab = "timing";
        else rightDrawerTab = "table";
        showStatus("Загружен пресет: " + presetObj.name, false);
    }

    function addNode(typeName) {
        pushUndoSnapshot();
        let copy = JSON.parse(JSON.stringify(nodes));
        let meta = LogicEngine.nodeMeta(typeName, gateInputCount);
        let id = typeName.toLowerCase() + "_" + (Date.now() % 100000) + "_" + copy.length;
        let lbl = typeName === "INPUT"
            ? ("IN" + (copy.filter(n => n.type === "INPUT").length + 1))
            : (typeName === "OUTPUT" ? ("OUT" + (copy.filter(n => n.type === "OUTPUT").length + 1)) : meta.title);
        let nx = Math.round((140 + (copy.length % 5) * 90 - panX) / zoomLevel);
        let ny = Math.round((80 + Math.floor(copy.length / 5) * 86 - panY) / zoomLevel);
        copy.push({
            id: id,
            type: typeName,
            label: lbl,
            x: Math.max(24, nx),
            y: Math.max(24, ny),
            inputCount: gateInputCount,
            value: 0,
            state: 0,
            prevClk: 0,
            freqHz: clockFreqHz
        });
        nodes = copy;
        setSingleSelection(id);
        StudioRouter.activeDirty = true;
        runSimulation(true);
        refreshTruthTable();
    }

    function deleteNodeById(nid) {
        if (!nid) return;
        pushUndoSnapshot();
        nodes = nodes.filter(n => n.id !== nid);
        wires = wires.filter(w => w.fromNode !== nid && w.toNode !== nid);
        selectedNodeIds = selectedNodeIds.filter(x => x !== nid);
        if (selectedNodeId === nid) selectedNodeId = selectedNodeIds.length > 0 ? selectedNodeIds[0] : "";
        StudioRouter.activeDirty = true;
        runSimulation(true);
        refreshTruthTable();
    }

    function removeWiresToPin(nodeId, pinName) {
        let had = wires.some(w => w.toNode === nodeId && w.toPin === pinName);
        if (!had) return;
        pushUndoSnapshot();
        wires = wires.filter(w => !(w.toNode === nodeId && w.toPin === pinName));
        StudioRouter.activeDirty = true;
        runSimulation(true);
        refreshTruthTable();
    }

    function toggleInputNode(nid) {
        let changed = false;
        let next = nodes.map(n => {
            if (n.id === nid && (n.type === "INPUT" || n.type === "CLOCK")) {
                changed = true;
                return Object.assign({}, n, { value: n.value ? 0 : 1 });
            }
            return n;
        });
        if (!changed) return;
        nodes = next;
        StudioRouter.activeDirty = true;
        runSimulation(true);
        recordTimingSample();
    }

    function stepClock() {
        let hasClk = nodes.some(n => n.type === "CLOCK");
        if (!hasClk) {
            runSimulation(true);
            recordTimingSample();
            return;
        }
        nodes = nodes.map(n => n.type === "CLOCK" ? Object.assign({}, n, { value: n.value ? 0 : 1 }) : n);
        runSimulation(true);
        recordTimingSample();
    }

    function applyTruthTableRow(rowObj) {
        if (!rowObj || !truthTableData || !truthTableData.ok) return;
        let ids = truthTableData.inputIds || [];
        let valMap = {};
        for (let i = 0; i < ids.length; i++) valMap[ids[i]] = rowObj.inputs[i] ? 1 : 0;
        nodes = nodes.map(n => (valMap[n.id] !== undefined) ? Object.assign({}, n, { value: valMap[n.id] }) : n);
        runSimulation(true);
        recordTimingSample();
    }

    function isTruthRowActive(rowObj) {
        if (!rowObj || !truthTableData || !truthTableData.ok) return false;
        let ids = truthTableData.inputIds || [];
        for (let i = 0; i < ids.length; i++) {
            let found = null;
            for (let j = 0; j < nodes.length; j++) {
                if (nodes[j].id === ids[i]) { found = nodes[j]; break; }
            }
            if (!found || (found.value ? 1 : 0) !== (rowObj.inputs[i] ? 1 : 0)) return false;
        }
        return ids.length > 0;
    }

    function completeWireDrop(worldX, worldY) {
        if (!draggingWire) return;
        let srcN = wireFromNode;
        let srcP = wireFromPin;
        draggingWire = false;
        wireFromNode = "";
        wireFromPin = "";

        // Find nearest input pin within 18px radius
        for (let i = 0; i < nodes.length; i++) {
            let n = nodes[i];
            if (n.id === srcN) continue;
            let meta = LogicEngine.nodeMeta(n.type, n.inputCount);
            for (let pi = 0; pi < meta.inputs.length; pi++) {
                let pos = LogicEngine.pinPosition(n, false, pi);
                let dist = Math.hypot(worldX - pos.x, worldY - pos.y);
                if (dist <= 18) {
                    let pinName = meta.inputs[pi];
                    let exists = wires.some(w => w.fromNode === srcN && w.fromPin === srcP && w.toNode === n.id && w.toPin === pinName);
                    if (!exists) {
                        pushUndoSnapshot();
                        let nextW = wires.slice();
                        nextW.push({
                            id: "w_" + Date.now() + "_" + nextW.length,
                            fromNode: srcN,
                            fromPin: srcP,
                            toNode: n.id,
                            toPin: pinName
                        });
                        wires = nextW;
                        StudioRouter.activeDirty = true;
                        runSimulation(true);
                        refreshTruthTable();
                    }
                    wireCanvas.requestPaint();
                    return;
                }
            }
        }
        wireCanvas.requestPaint();
    }

    function signalColor(v) {
        if (v === 1) return Theme.uiAccent;
        if (v === "ERR") return Theme.uiDanger;
        if (v === "X") return Theme.uiWarning;
        return Theme.uiTextDim;
    }

    function saveCircuitFile() {
        let targetP = activePath;
        if (!targetP) {
            let slug = (circuitName || "circuit").toLowerCase().replace(/[^a-z0-9_-]+/g, "_");
            targetP = Quickshell.env("HOME") + "/Documents/" + slug + ".logic.json";
        }
        let payload = JSON.stringify({
            name: circuitName,
            nodes: nodes,
            wires: wires
        }, null, 2) + "\n";
        saveProc.targetPath = targetP;
        saveProc.pendingContent = payload;
        saveProc.command = [renderHelper, "--write-text-stdin", targetP];
        saveProc.running = false;
        saveProc.stdinEnabled = true;
        saveProc.running = true;
    }

    function exportSvg() {
        let svgText = LogicEngine.exportCircuitSvg(
            { name: circuitName, nodes: nodes, wires: wires },
            simResult,
            {
                bg: String(Theme.uiBg),
                card: String(Theme.uiCard),
                accent: String(Theme.uiAccent),
                text: String(Theme.uiText),
                dim: String(Theme.uiTextDim),
                danger: String(Theme.uiDanger),
                warn: String(Theme.uiWarning)
            }
        );
        let outP = Quickshell.env("HOME") + "/Downloads/" + (circuitName || "circuit").replace(/[^a-zA-Z0-9_-]+/g, "_") + ".svg";
        svgSaveProc.targetPath = outP;
        svgSaveProc.pendingContent = svgText;
        svgSaveProc.command = [renderHelper, "--write-text-stdin", outP];
        svgSaveProc.running = false;
        svgSaveProc.stdinEnabled = true;
        svgSaveProc.running = true;
    }

    function copyCanvasPng() {
        let tmpPng = Quickshell.env("HOME") + "/.cache/devx-studio/render-tmp/logic_" + Date.now() + ".png";
        canvasViewport.grabToImage(function(res) {
            if (res && res.saveToFile(tmpPng)) {
                copyPngProc.command = [lgRoot.renderHelper, "--copy-png", tmpPng];
                copyPngProc.running = false;
                copyPngProc.running = true;
            } else {
                lgRoot.showStatus("Не удалось захватить PNG холста", true);
            }
        });
    }

    function copyTruthTable(fmt) {
        let txt = LogicEngine.formatTruthTable(truthTableData, fmt);
        if (!txt) return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        showStatus("Таблица скопирована (" + fmt.toUpperCase() + ")", false);
    }

    function initFromRouter() {
        undoStack = [];
        redoStack = [];
        if (activePath === "") {
            let p = builtInPresets[0];
            let c = JSON.parse(JSON.stringify(p.circuit));
            circuitName = c.name;
            nodes = c.nodes;
            wires = c.wires;
            StudioRouter.activeDirty = false;
            runSimulation(true);
            refreshTruthTable();
        }
    }

    onActivePathChanged: initFromRouter()
    Component.onCompleted: initFromRouter()

    FileView {
        id: circuitFileView
        path: lgRoot.activePath !== "" ? lgRoot.activePath : ""
        blockLoading: false
        onLoaded: {
            try {
                let d = JSON.parse((text() || "").trim() || "{}");
                lgRoot.circuitName = d.name || StudioRouter.baseName(lgRoot.activePath);
                lgRoot.nodes = Array.isArray(d.nodes) ? d.nodes : [];
                lgRoot.wires = Array.isArray(d.wires) ? d.wires : [];
                StudioRouter.activeDirty = false;
                lgRoot.runSimulation(true);
                lgRoot.refreshTruthTable();
            } catch (e) {
                lgRoot.showStatus("Ошибка разбора .logic.json", true);
            }
        }
    }

    Process {
        id: saveProc
        property string targetPath: ""
        property string pendingContent: ""
        stdinEnabled: true
        onStarted: {
            write(pendingContent);
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) {
                        StudioRouter.activeDirty = false;
                        if (StudioRouter.activePath === "" && res.path) {
                            StudioRouter.activePath = res.path;
                            StudioRouter.recordRecent("LogicEditor", res.path);
                        }
                        lgRoot.showStatus("Сохранено: " + StudioRouter.shortenPath(res.path || saveProc.targetPath), false);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: svgSaveProc
        property string targetPath: ""
        property string pendingContent: ""
        stdinEnabled: true
        onStarted: {
            write(pendingContent);
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) lgRoot.showStatus("Экспорт SVG: " + StudioRouter.shortenPath(res.path || svgSaveProc.targetPath), false);
                } catch (e) {}
            }
        }
    }

    Process {
        id: copyPngProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) lgRoot.showStatus("Схема скопирована как PNG (wl-copy)", false);
                    else lgRoot.showStatus(res.error || "Ошибка wl-copy", true);
                } catch (e) {}
            }
        }
    }

    Connections {
        target: StudioRouter
        function onSaveActiveStudioRequested() { if (StudioRouter.activeStudioId === "LogicEditor") lgRoot.saveCircuitFile(); }
        function onUndoActiveStudioRequested() { if (StudioRouter.activeStudioId === "LogicEditor") lgRoot.undoAction(); }
        function onRedoActiveStudioRequested() { if (StudioRouter.activeStudioId === "LogicEditor") lgRoot.redoAction(); }
        function onDuplicateActiveStudioRequested() { if (StudioRouter.activeStudioId === "LogicEditor") lgRoot.duplicateSelectedNodes(); }
        function onStudioActionRequested(actionId) {
            if (StudioRouter.activeStudioId !== "LogicEditor") return;
            if (actionId === "fit") lgRoot.fitViewToNodes();
        }
    }

    Keys.onPressed: (ev) => {
        if (lgRoot.editingNodeId !== "") return;
        if (ev.key === Qt.Key_Space && !ev.isAutoRepeat) { lgRoot.spaceHeld = true; }
        else if ((ev.key === Qt.Key_Delete || ev.key === Qt.Key_Backspace) && (lgRoot.selectedNodeIds.length > 0 || lgRoot.selectedNodeId !== "")) {
            lgRoot.deleteSelectedNodes();
            ev.accepted = true;
        }
    }
    Keys.onReleased: (ev) => {
        if (ev.key === Qt.Key_Space && !ev.isAutoRepeat) lgRoot.spaceHeld = false;
    }

    // =========================================================================
    // MAIN UI LAYOUT
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // 1. Top Simulation, Presets & Export Toolbar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            color: Qt.alpha(Theme.uiCard, 0.68)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                spacing: 6

                StudioButton_UX {
                    label: lgRoot.clockPlaying ? "⏸ Pause" : "▶ Play"
                    primary: lgRoot.clockPlaying
                    compact: true
                    onTriggered: lgRoot.clockPlaying = !lgRoot.clockPlaying
                }
                StudioButton_UX { label: "⏭ Step"; compact: true; onTriggered: lgRoot.stepClock() }
                StudioButton_UX {
                    label: lgRoot.clockFreqHz + " Hz"
                    mono: true
                    compact: true
                    onTriggered: {
                        const freqs = [0.5, 1.0, 2.0, 4.0];
                        let i = freqs.indexOf(lgRoot.clockFreqHz);
                        lgRoot.clockFreqHz = freqs[(i + 1) % freqs.length];
                    }
                }

                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 20; color: Theme.uiBorder }

                // Built-in presets
                Repeater {
                    model: lgRoot.builtInPresets
                    delegate: StudioButton_UX {
                        required property var modelData
                        compact: true
                        label: modelData.id === "half_adder" ? "Полусумматор" : (modelData.id === "full_adder" ? "Полный сумм." : "D-триггер")
                        onTriggered: lgRoot.loadPreset(modelData)
                    }
                }

                Item { Layout.fillWidth: true }

                StudioButton_UX { label: "Fit"; mono: true; compact: true; onTriggered: lgRoot.fitViewToNodes() }
                StudioButton_UX {
                    visible: lgRoot.selectedNodeIds.length > 0
                    label: "Дубл. (" + lgRoot.selectedNodeIds.length + ")"
                    compact: true
                    onTriggered: lgRoot.duplicateSelectedNodes()
                }
                StudioButton_UX {
                    label: lgRoot.rightDrawerTab === "timing" ? "Осцилл." : "Таблица"
                    primary: lgRoot.truthTableOpen
                    compact: true
                    onTriggered: {
                        lgRoot.truthTableOpen = !lgRoot.truthTableOpen;
                        if (lgRoot.truthTableOpen) lgRoot.refreshTruthTable();
                    }
                }
                StudioButton_UX { label: "SVG"; compact: true; onTriggered: lgRoot.exportSvg() }
                StudioButton_UX { label: "PNG → Буфер"; compact: true; onTriggered: lgRoot.copyCanvasPng() }
                StudioButton_UX { label: "Сохранить"; primary: true; compact: true; onTriggered: lgRoot.saveCircuitFile() }
            }
        }

        // 2. Main Split: Left Component Palette | Center Interactive Canvas | Right Truth Table
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // LEFT COMPONENT PALETTE
            Rectangle {
                Layout.preferredWidth: 186
                Layout.fillHeight: true
                color: Qt.alpha(Theme.uiCard, 0.72)
                Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: Theme.uiBorder }

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 8
                    contentHeight: palCol.implicitHeight + 12
                    clip: true

                    ColumnLayout {
                        id: palCol
                        width: parent.width
                        spacing: 8

                        // Multi-input gate count (2 / 3 / 4)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text { text: "Входы:"; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 9 }
                            StudioSegmentedBar_UX {
                                Layout.fillWidth: true
                                mono: true
                                items: [
                                    { value: "2", label: "2" },
                                    { value: "3", label: "3" },
                                    { value: "4", label: "4" }
                                ]
                                currentValue: String(lgRoot.gateInputCount)
                                onSelected: (v) => { lgRoot.gateInputCount = parseInt(v, 10) || 2; }
                            }
                        }

                        Repeater {
                            model: lgRoot.paletteGroups
                            delegate: ColumnLayout {
                                id: pgCol
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    text: pgCol.modelData.title
                                    color: Theme.uiAccent
                                    font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
                                }
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    columnSpacing: 4; rowSpacing: 4
                                    Repeater {
                                        model: pgCol.modelData.items
                                        delegate: StudioButton_UX {
                                            required property string modelData
                                            Layout.fillWidth: true
                                            compact: true
                                            label: modelData.replace("_", " ")
                                            mono: true
                                            onTriggered: lgRoot.addNode(modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // CENTER SCHEMATIC CANVAS (Pan + Zoom + Wires + Draggable Nodes)
            Rectangle {
                id: canvasViewport
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Theme.uiBg
                clip: true

                // Panning (Middle/Space+drag) + Box Multi-Select (LMB drag) + Click-to-Delete Wire + Wheel Zoom
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.MiddleButton | Qt.LeftButton | Qt.RightButton
                    cursorShape: panning ? Qt.ClosedHandCursor : (lgRoot.hoveredWireId !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor)
                    property real lastX: 0
                    property real lastY: 0
                    property bool panning: false
                    onPressed: (mouse) => {
                        lgRoot.forceActiveFocus();
                        lgRoot.editingNodeId = "";
                        const wx = (mouse.x - lgRoot.panX) / lgRoot.zoomLevel;
                        const wy = (mouse.y - lgRoot.panY) / lgRoot.zoomLevel;
                        if (mouse.button === Qt.MiddleButton || lgRoot.spaceHeld) {
                            panning = true;
                            lastX = mouse.x; lastY = mouse.y;
                            return;
                        }
                        const hitW = lgRoot.findWireAt(wx, wy);
                        if (hitW !== "") {
                            lgRoot.deleteWireById(hitW);
                            return;
                        }
                        if (mouse.button === Qt.LeftButton) {
                            lgRoot.clearSelection();
                            lgRoot.boxSelecting = true;
                            lgRoot.boxStartX = wx;
                            lgRoot.boxStartY = wy;
                            lgRoot.boxCurX = wx;
                            lgRoot.boxCurY = wy;
                        }
                    }
                    onPositionChanged: (mouse) => {
                        if (panning) {
                            lgRoot.panX += (mouse.x - lastX);
                            lgRoot.panY += (mouse.y - lastY);
                            lastX = mouse.x; lastY = mouse.y;
                            return;
                        }
                        const wx = (mouse.x - lgRoot.panX) / lgRoot.zoomLevel;
                        const wy = (mouse.y - lgRoot.panY) / lgRoot.zoomLevel;
                        if (lgRoot.boxSelecting) {
                            lgRoot.boxCurX = wx;
                            lgRoot.boxCurY = wy;
                            lgRoot.updateBoxSelection();
                            return;
                        }
                        const hitW = lgRoot.findWireAt(wx, wy);
                        if (hitW !== lgRoot.hoveredWireId) {
                            lgRoot.hoveredWireId = hitW;
                            wireCanvas.requestPaint();
                        }
                    }
                    onReleased: {
                        panning = false;
                        if (lgRoot.boxSelecting) {
                            lgRoot.boxSelecting = false;
                        }
                    }
                    onExited: {
                        if (lgRoot.hoveredWireId !== "") {
                            lgRoot.hoveredWireId = "";
                            wireCanvas.requestPaint();
                        }
                    }
                    onWheel: (wheel) => {
                        let fac = wheel.angleDelta.y > 0 ? 1.12 : 0.89;
                        lgRoot.zoomLevel = Math.max(0.45, Math.min(2.0, lgRoot.zoomLevel * fac));
                        wheel.accepted = true;
                    }
                }

                Item {
                    id: schematicWorld
                    x: lgRoot.panX
                    y: lgRoot.panY
                    width: 2400
                    height: 1600
                    scale: lgRoot.zoomLevel
                    transformOrigin: Item.TopLeft

                    // Static Dotted Grid Canvas (GPU cached, repainted only on theme change)
                    Canvas {
                        id: gridBgCanvas
                        anchors.fill: parent
                        z: 0
                        renderStrategy: Canvas.Cooperative
                        layer.enabled: true
                        onPaint: {
                            let ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            ctx.fillStyle = Theme.uiIsDark ? "rgba(255,255,255,0.06)" : "rgba(0,0,0,0.08)";
                            for (let gx = 20; gx < width; gx += 24) {
                                for (let gy = 20; gy < height; gy += 24) {
                                    ctx.fillRect(gx, gy, 1.5, 1.5);
                                }
                            }
                        }
                        Connections {
                            target: Theme
                            function onUiIsDarkChanged() { gridBgCanvas.requestPaint(); }
                        }
                    }

                    // Dynamic Bezier Signal Wires Canvas (no grid redraw on tick/drag!)
                    Canvas {
                        id: wireCanvas
                        anchors.fill: parent
                        z: 1
                        renderStrategy: Canvas.Cooperative
                        onPaint: {
                            let ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);

                            let nMap = {};
                            for (let i = 0; i < lgRoot.nodes.length; i++) nMap[lgRoot.nodes[i].id] = lgRoot.nodes[i];
                            let wVals = (lgRoot.simResult && lgRoot.simResult.wireValues) ? lgRoot.simResult.wireValues : {};

                            // Draw signal wires
                            for (let wi = 0; wi < lgRoot.wires.length; wi++) {
                                let w = lgRoot.wires[wi];
                                let fn = nMap[w.fromNode], tn = nMap[w.toNode];
                                if (!fn || !tn) continue;
                                let fm = LogicEngine.nodeMeta(fn.type, fn.inputCount);
                                let tm = LogicEngine.nodeMeta(tn.type, tn.inputCount);
                                let fi = fm.outputs.indexOf(w.fromPin);
                                let ti = tm.inputs.indexOf(w.toPin);
                                if (fi < 0 || ti < 0) continue;
                                let p1 = LogicEngine.pinPosition(fn, true, fi);
                                let p2 = LogicEngine.pinPosition(tn, false, ti);
                                let dx = Math.max(36, Math.abs(p2.x - p1.x) * 0.45);
                                let sig = wVals[w.id];
                                let isHovW = (lgRoot.hoveredWireId === w.id);
                                let col = isHovW ? Theme.uiDanger : lgRoot.signalColor(sig);

                                ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, isHovW ? 1.0 : (sig === 0 ? 0.55 : 0.96)).toString();
                                ctx.lineWidth = isHovW ? 4.2 : ((sig === 1 || sig === "ERR") ? 3 : 2);
                                ctx.beginPath();
                                ctx.moveTo(p1.x, p1.y);
                                ctx.bezierCurveTo(p1.x + dx, p1.y, p2.x - dx, p2.y, p2.x, p2.y);
                                ctx.stroke();
                            }

                            // Active drag wire preview
                            if (lgRoot.draggingWire) {
                                let ac = Theme.uiAccent;
                                let dx2 = Math.max(32, Math.abs(lgRoot.wireCurX - lgRoot.wireStartX) * 0.45);
                                ctx.strokeStyle = Qt.rgba(ac.r, ac.g, ac.b, 0.9).toString();
                                ctx.lineWidth = 2;
                                ctx.setLineDash([5, 4]);
                                ctx.beginPath();
                                ctx.moveTo(lgRoot.wireStartX, lgRoot.wireStartY);
                                ctx.bezierCurveTo(lgRoot.wireStartX + dx2, lgRoot.wireStartY, lgRoot.wireCurX - dx2, lgRoot.wireCurY, lgRoot.wireCurX, lgRoot.wireCurY);
                                ctx.stroke();
                                ctx.setLineDash([]);
                            }
                        }
                        Connections {
                            target: Theme
                            function onUiAccentChanged() { wireCanvas.requestPaint(); }
                            function onUiIsDarkChanged() { wireCanvas.requestPaint(); }
                        }
                    }

                    // Schematic Nodes
                    Repeater {
                        model: lgRoot.nodes
                        delegate: Rectangle {
                            id: ndBox
                            required property var modelData
                            required property int index
                            readonly property var meta: LogicEngine.nodeMeta(modelData.type, modelData.inputCount)
                            readonly property bool isSel: lgRoot.isNodeSelected(modelData.id) || lgRoot.selectedNodeId === modelData.id
                            readonly property bool isEditing: lgRoot.editingNodeId === modelData.id
                            readonly property var ins: (lgRoot.simResult && lgRoot.simResult.nodeInputs) ? (lgRoot.simResult.nodeInputs[modelData.id] || {}) : {}
                            readonly property var outs: (lgRoot.simResult && lgRoot.simResult.nodeOutputs) ? (lgRoot.simResult.nodeOutputs[modelData.id] || {}) : {}
                            readonly property var primarySig: {
                                if (modelData.type === "INPUT" || modelData.type === "CLOCK") return modelData.value ? 1 : 0;
                                if (modelData.type === "OUTPUT") return ins["IN"] !== undefined ? ins["IN"] : "X";
                                return outs["Y"] !== undefined ? outs["Y"] : (outs["Q"] !== undefined ? outs["Q"] : 0);
                            }

                            x: modelData.x
                            y: modelData.y
                            width: meta.w
                            height: meta.h
                            z: isSel ? 20 : 10
                            radius: Theme.uiRad(8)
                            color: (modelData.type === "OUTPUT" && primarySig === 1)
                                   ? Qt.alpha(Theme.uiAccent, 0.25)
                                   : Qt.alpha(Theme.uiCard, 0.96)
                            border.width: isSel ? 2 : 1.5
                            border.color: isSel
                                          ? Theme.uiAccent
                                          : ((primarySig === 1 || primarySig === "ERR") ? lgRoot.signalColor(primarySig) : Theme.uiBorder)

                            // Node Body Display + Inline Rename on Double-Click
                            Column {
                                anchors.centerIn: parent
                                spacing: 2
                                Text {
                                    visible: !ndBox.isEditing
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: ndBox.modelData.label || ndBox.meta.title
                                    textFormat: Text.PlainText
                                    color: Theme.uiText
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                Loader {
                                    active: ndBox.isEditing
                                    visible: active
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.max(48, ndBox.width - 18)
                                    height: 18
                                    z: 40
                                    sourceComponent: Rectangle {
                                        radius: 4
                                        color: Theme.uiBg
                                        border.width: 1
                                        border.color: Theme.uiAccent
                                        TextInput {
                                            anchors.fill: parent
                                            anchors.leftMargin: 4; anchors.rightMargin: 4
                                            verticalAlignment: Text.AlignVCenter
                                            horizontalAlignment: Text.AlignHCenter
                                            text: ndBox.modelData.label || ndBox.meta.title
                                            color: Theme.uiText
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 10
                                            font.bold: true
                                            selectByMouse: true
                                            clip: true
                                            Component.onCompleted: { forceActiveFocus(); selectAll(); }
                                            onAccepted: lgRoot.renameNode(ndBox.modelData.id, text)
                                            onActiveFocusChanged: if (!activeFocus && lgRoot.editingNodeId === ndBox.modelData.id) lgRoot.renameNode(ndBox.modelData.id, text)
                                            Keys.onEscapePressed: { lgRoot.editingNodeId = ""; lgRoot.forceActiveFocus(); }
                                        }
                                    }
                                }
                                Text {
                                    visible: ndBox.modelData.type === "INPUT" || ndBox.modelData.type === "CLOCK" || ndBox.modelData.type === "OUTPUT" || ndBox.modelData.type === "SEG7"
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: ndBox.modelData.type === "SEG7"
                                          ? LogicEngine.seg7DisplayChar(ndBox.ins)
                                          : String(ndBox.primarySig)
                                    textFormat: Text.PlainText
                                    color: lgRoot.signalColor(ndBox.primarySig)
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: ndBox.modelData.type === "SEG7" ? 22 : 14
                                    font.bold: true
                                }
                            }

                            // Drag node (or multi-selected group) + double-click to rename + click INPUT to toggle + right-click to delete
                            MouseArea {
                                visible: !ndBox.isEditing
                                anchors.fill: parent
                                anchors.leftMargin: 10; anchors.rightMargin: 10
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                property real dragStartWorldX: 0
                                property real dragStartWorldY: 0
                                property var groupStartPos: ({})
                                property bool moved: false
                                property bool _dragSnapTaken: false
                                onPressed: (mouse) => {
                                    lgRoot.forceActiveFocus();
                                    lgRoot.editingNodeId = "";
                                    if (mouse.button === Qt.RightButton) {
                                        if (lgRoot.isNodeSelected(ndBox.modelData.id) && lgRoot.selectedNodeIds.length > 1) {
                                            lgRoot.deleteSelectedNodes();
                                        } else {
                                            lgRoot.deleteNodeById(ndBox.modelData.id);
                                        }
                                        return;
                                    }
                                    if (mouse.modifiers & Qt.ShiftModifier) {
                                        let arr = lgRoot.selectedNodeIds.slice();
                                        let idx = arr.indexOf(ndBox.modelData.id);
                                        if (idx === -1) arr.push(ndBox.modelData.id);
                                        else arr.splice(idx, 1);
                                        lgRoot.selectedNodeIds = arr;
                                        lgRoot.selectedNodeId = arr.length > 0 ? arr[0] : "";
                                    } else if (!lgRoot.isNodeSelected(ndBox.modelData.id)) {
                                        lgRoot.setSingleSelection(ndBox.modelData.id);
                                    }
                                    let pt = mapToItem(schematicWorld, mouse.x, mouse.y);
                                    dragStartWorldX = pt.x;
                                    dragStartWorldY = pt.y;
                                    let map = {};
                                    for (let i = 0; i < lgRoot.nodes.length; i++) {
                                        let n = lgRoot.nodes[i];
                                        if (lgRoot.isNodeSelected(n.id)) map[n.id] = { x: n.x, y: n.y, idx: i };
                                    }
                                    groupStartPos = map;
                                    moved = false;
                                    _dragSnapTaken = false;
                                }
                                onPositionChanged: (mouse) => {
                                    if (!pressed || mouse.button === Qt.RightButton) return;
                                    let pt = mapToItem(schematicWorld, mouse.x, mouse.y);
                                    let dx = Math.round((pt.x - dragStartWorldX) / 8) * 8;
                                    let dy = Math.round((pt.y - dragStartWorldY) / 8) * 8;
                                    if (Math.abs(dx) > 2 || Math.abs(dy) > 2) {
                                        if (!_dragSnapTaken) {
                                            _dragSnapTaken = true;
                                            lgRoot.pushUndoSnapshot();
                                            StudioRouter.activeDirty = true;
                                        }
                                        moved = true;
                                    }
                                    if (!moved) return;
                                    const keys = Object.keys(groupStartPos);
                                    if (keys.length <= 1) {
                                        let st = groupStartPos[ndBox.modelData.id];
                                        if (st) {
                                            let nx = Math.max(12, st.x + dx);
                                            let ny = Math.max(12, st.y + dy);
                                            ndBox.x = nx;
                                            ndBox.y = ny;
                                            lgRoot.nodes[ndBox.index].x = nx;
                                            lgRoot.nodes[ndBox.index].y = ny;
                                        }
                                    } else {
                                        let next = lgRoot.nodes.map(n => {
                                            let st = groupStartPos[n.id];
                                            if (!st) return n;
                                            return Object.assign({}, n, { x: Math.max(12, st.x + dx), y: Math.max(12, st.y + dy) });
                                        });
                                        lgRoot.nodes = next;
                                    }
                                    wireCanvas.requestPaint();
                                }
                                onReleased: (mouse) => {
                                    if (mouse.button === Qt.LeftButton && !moved && (ndBox.modelData.type === "INPUT" || ndBox.modelData.type === "CLOCK")) {
                                        lgRoot.toggleInputNode(ndBox.modelData.id);
                                    }
                                }
                                onDoubleClicked: (mouse) => {
                                    if (mouse.button === Qt.LeftButton) {
                                        lgRoot.editingNodeId = ndBox.modelData.id;
                                    }
                                }
                            }

                            // Input Pins (Left Edge — right-click removes incoming wire)
                            Repeater {
                                model: ndBox.meta.inputs
                                delegate: Item {
                                    id: inPinItem
                                    required property string modelData
                                    required property int index
                                    readonly property var sig: ndBox.ins[modelData] !== undefined ? ndBox.ins[modelData] : "X"
                                    readonly property real py: Math.round((ndBox.height / (ndBox.meta.inputs.length + 1)) * (index + 1))
                                    x: -6; y: py - 6; width: 12; height: 12

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 10; height: 10; radius: 5
                                        color: lgRoot.signalColor(inPinItem.sig)
                                        border.width: 1.5; border.color: Theme.uiBg
                                    }
                                    Text {
                                        x: 13; anchors.verticalCenter: parent.verticalCenter
                                        text: inPinItem.modelData
                                        color: Theme.uiTextDim
                                        font.family: Theme.uiFontMono; font.pixelSize: 8
                                    }
                                    MouseArea {
                                        anchors.fill: parent; anchors.margins: -3
                                        acceptedButtons: Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: lgRoot.removeWiresToPin(ndBox.modelData.id, inPinItem.modelData)
                                    }
                                }
                            }

                            // Output Pins (Right Edge — drag to input pin to create wire)
                            Repeater {
                                model: ndBox.meta.outputs
                                delegate: Item {
                                    id: outPinItem
                                    required property string modelData
                                    required property int index
                                    readonly property var sig: ndBox.outs[modelData] !== undefined ? ndBox.outs[modelData] : "X"
                                    readonly property real py: Math.round((ndBox.height / (ndBox.meta.outputs.length + 1)) * (index + 1))
                                    x: ndBox.width - 6; y: py - 6; width: 12; height: 12

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 10; height: 10; radius: 5
                                        color: lgRoot.signalColor(outPinItem.sig)
                                        border.width: 1.5; border.color: Theme.uiBg
                                    }
                                    Text {
                                        anchors.right: parent.left; anchors.rightMargin: 2; anchors.verticalCenter: parent.verticalCenter
                                        text: outPinItem.modelData
                                        color: Theme.uiTextDim
                                        font.family: Theme.uiFontMono; font.pixelSize: 8
                                    }
                                    MouseArea {
                                        anchors.fill: parent; anchors.margins: -4
                                        cursorShape: Qt.CrossCursor
                                        onPressed: (mouse) => {
                                            let p = LogicEngine.pinPosition(ndBox.modelData, true, outPinItem.index);
                                            lgRoot.draggingWire = true;
                                            lgRoot.wireFromNode = ndBox.modelData.id;
                                            lgRoot.wireFromPin = outPinItem.modelData;
                                            lgRoot.wireStartX = p.x;
                                            lgRoot.wireStartY = p.y;
                                            lgRoot.wireCurX = p.x;
                                            lgRoot.wireCurY = p.y;
                                            wireCanvas.requestPaint();
                                        }
                                        onPositionChanged: (mouse) => {
                                            if (!pressed) return;
                                            let pt = mapToItem(schematicWorld, mouse.x, mouse.y);
                                            lgRoot.wireCurX = pt.x;
                                            lgRoot.wireCurY = pt.y;
                                            wireCanvas.requestPaint();
                                        }
                                        onReleased: (mouse) => {
                                            let pt = mapToItem(schematicWorld, mouse.x, mouse.y);
                                            lgRoot.completeWireDrop(pt.x, pt.y);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Box Multi-Select Marquee Rectangle
                    Rectangle {
                        visible: lgRoot.boxSelecting
                        x: Math.min(lgRoot.boxStartX, lgRoot.boxCurX)
                        y: Math.min(lgRoot.boxStartY, lgRoot.boxCurY)
                        width: Math.abs(lgRoot.boxCurX - lgRoot.boxStartX)
                        height: Math.abs(lgRoot.boxCurY - lgRoot.boxStartY)
                        z: 50
                        color: Qt.alpha(Theme.uiAccent, 0.14)
                        border.width: 1.5
                        border.color: Theme.uiAccent
                        radius: 4
                    }
                }
            }

            // RIGHT DRAWER: TRUTH TABLE & TIMING DIAGRAM MINI-OSCILLOSCOPE (Lazy Loader)
            Loader {
                active: lgRoot.truthTableOpen
                visible: active
                Layout.preferredWidth: 284
                Layout.fillHeight: true
                sourceComponent: Rectangle {
                    color: Qt.alpha(Theme.uiCard, 0.85)
                    Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: Theme.uiBorder }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            StudioSegmentedBar_UX {
                                Layout.fillWidth: true
                                trackHeight: 24
                                fontSize: 9
                                items: [
                                    { value: "table",  label: "Таблица" },
                                    { value: "timing", label: "Осцилл. (" + lgRoot.timingHistory.length + ")" }
                                ]
                                currentValue: lgRoot.rightDrawerTab
                                onSelected: (v) => {
                                    lgRoot.rightDrawerTab = v;
                                    if (v === "table") lgRoot.refreshTruthTable();
                                }
                            }
                            StudioButton_UX {
                                label: lgRoot.rightDrawerTab === "timing" ? "×" : "↻"
                                mono: true; compact: true
                                onTriggered: {
                                    if (lgRoot.rightDrawerTab === "timing") lgRoot.clearTimingHistory();
                                    else lgRoot.refreshTruthTable();
                                }
                            }
                        }

                        // MODE 1: TIMING DIAGRAM (Mini-Oscilloscope for Sequential & Clocked Circuits)
                        ColumnLayout {
                            visible: lgRoot.rightDrawerTab === "timing"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: "Последние до 32 тактов (CLK / IN / FF / OUT). Нажмите Step или Play."
                                textFormat: Text.PlainText
                                color: Theme.uiTextDim
                                font.family: Theme.uiFontDisplay; font.pixelSize: 9
                                wrapMode: Text.WordWrap
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: Theme.uiRad(8)
                                color: Qt.alpha(Theme.uiBg, 0.86)
                                border.width: 1; border.color: Theme.uiBorder
                                clip: true

                                Canvas {
                                    id: timingCanvas
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    renderStrategy: Canvas.Cooperative
                                    readonly property int ver: lgRoot.timingVersion
                                    onVerChanged: requestPaint()
                                    Component.onCompleted: requestPaint()
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()

                                    onPaint: {
                                        let ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        const chs = lgRoot.getTrackedTimingNodes();
                                        const hist = lgRoot.timingHistory || [];
                                        if (chs.length === 0) return;

                                        const labelW = 46;
                                        const plotW = Math.max(40, width - labelW - 4);
                                        const rowH = Math.min(42, Math.max(24, Math.floor(height / Math.max(1, chs.length))));
                                        const slots = Math.max(16, Math.min(32, Math.max(hist.length, 24)));
                                        const stepW = plotW / slots;

                                        // Vertical tick grid lines
                                        ctx.strokeStyle = Theme.uiIsDark ? "rgba(255,255,255,0.06)" : "rgba(0,0,0,0.07)";
                                        ctx.lineWidth = 1;
                                        for (let t = 0; t <= slots; t += 4) {
                                            const gx = Math.round(labelW + t * stepW) + 0.5;
                                            ctx.beginPath();
                                            ctx.moveTo(gx, 0);
                                            ctx.lineTo(gx, rowH * chs.length);
                                            ctx.stroke();
                                        }

                                        const ac = Theme.uiAccent;
                                        const hiCol = Qt.rgba(ac.r, ac.g, ac.b, 0.96).toString();
                                        const loCol = Theme.uiIsDark ? "rgba(180,190,210,0.45)" : "rgba(60,70,90,0.50)";
                                        const warnCol = String(Theme.uiWarning);
                                        const errCol = String(Theme.uiDanger);
                                        const lblCol = String(Theme.uiText);

                                        for (let ci = 0; ci < chs.length; ci++) {
                                            const n = chs[ci];
                                            const yTop = ci * rowH + 6;
                                            const yBot = (ci + 1) * rowH - 6;
                                            const yMid = (yTop + yBot) * 0.5;

                                            // Channel separator
                                            ctx.strokeStyle = Theme.uiIsDark ? "rgba(255,255,255,0.07)" : "rgba(0,0,0,0.08)";
                                            ctx.lineWidth = 1;
                                            ctx.beginPath();
                                            ctx.moveTo(0, (ci + 1) * rowH - 0.5);
                                            ctx.lineTo(width, (ci + 1) * rowH - 0.5);
                                            ctx.stroke();

                                            // Channel label
                                            ctx.fillStyle = n.type === "CLOCK" ? hiCol : lblCol;
                                            ctx.font = "bold 9px monospace";
                                            ctx.textAlign = "left";
                                            ctx.fillText(String(n.label || n.type).slice(0, 6), 2, yMid + 3);

                                            if (hist.length === 0) continue;

                                            let prevY = null;
                                            for (let ti = 0; ti < hist.length; ti++) {
                                                const val = hist[ti].signals ? hist[ti].signals[n.id] : "X";
                                                const x0 = labelW + ti * stepW;
                                                const x1 = labelW + (ti + 1) * stepW;
                                                const y = (val === 1) ? yTop : ((val === 0) ? yBot : yMid);

                                                ctx.strokeStyle = (val === 1) ? hiCol : ((val === "ERR") ? errCol : ((val === "X") ? warnCol : loCol));
                                                ctx.lineWidth = (val === 1 || val === "ERR") ? 2 : 1.5;
                                                ctx.beginPath();
                                                if (prevY !== null && prevY !== y) {
                                                    ctx.moveTo(x0, prevY);
                                                    ctx.lineTo(x0, y);
                                                } else {
                                                    ctx.moveTo(x0, y);
                                                }
                                                ctx.lineTo(x1, y);
                                                ctx.stroke();
                                                prevY = y;
                                            }
                                        }
                                    }

                                    Connections {
                                        target: Theme
                                        function onUiAccentChanged() { timingCanvas.requestPaint(); }
                                        function onUiIsDarkChanged() { timingCanvas.requestPaint(); }
                                    }
                                }
                            }
                        }

                        // MODE 2: TRUTH TABLE
                        ColumnLayout {
                            visible: lgRoot.rightDrawerTab === "table"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6

                            // Sequential / Too-Many-Inputs Notice (with 1-click switch to Oscilloscope!)
                            Rectangle {
                                visible: lgRoot.truthTableData.isSequential || !lgRoot.truthTableData.ok
                                Layout.fillWidth: true
                                Layout.preferredHeight: ttNoteCol.implicitHeight + 12
                                radius: Theme.uiRad(7)
                                color: Qt.alpha(Theme.uiWarning, 0.16)
                                border.width: 1; border.color: Qt.alpha(Theme.uiWarning, 0.5)
                                ColumnLayout {
                                    id: ttNoteCol
                                    anchors.fill: parent; anchors.margins: 6
                                    spacing: 4
                                    Text {
                                        Layout.fillWidth: true
                                        text: !lgRoot.truthTableData.ok
                                              ? (lgRoot.truthTableData.error || "Нет данных")
                                              : "Последовательная схема: откройте осциллограф для просмотра тактов."
                                        textFormat: Text.PlainText
                                        color: Theme.uiWarning
                                        font.family: Theme.uiFontDisplay; font.pixelSize: 10; wrapMode: Text.WordWrap
                                    }
                                    StudioButton_UX {
                                        visible: lgRoot.isSequentialCircuit
                                        compact: true; primary: true
                                        label: "Открыть Осциллограф"
                                        onTriggered: lgRoot.rightDrawerTab = "timing"
                                    }
                                }
                            }

                            // Table Header
                            Row {
                                visible: lgRoot.truthTableData.ok
                                Layout.fillWidth: true
                                spacing: 2
                                Repeater {
                                    model: (lgRoot.truthTableData.inputNames || []).concat(lgRoot.truthTableData.outputNames || [])
                                    delegate: Text {
                                        required property string modelData
                                        required property int index
                                        readonly property int totalC: (lgRoot.truthTableData.inputNames || []).length + (lgRoot.truthTableData.outputNames || []).length
                                        readonly property bool isOut: index >= (lgRoot.truthTableData.inputNames || []).length
                                        width: Math.max(24, Math.floor(258 / Math.max(1, totalC)))
                                        horizontalAlignment: Text.AlignHCenter
                                        text: modelData
                                        textFormat: Text.PlainText
                                        color: isOut ? Theme.uiAccent : Theme.uiTextDim
                                        font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            // Table Rows (click row -> drives inputs on canvas!)
                            ListView {
                                visible: lgRoot.truthTableData.ok
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                reuseItems: true
                                pixelAligned: true
                                spacing: 2
                                model: lgRoot.truthTableData.rows || []
                                delegate: Rectangle {
                                    id: ttRow
                                    required property var modelData
                                    readonly property bool isAct: lgRoot.isTruthRowActive(modelData)
                                    width: ListView.view ? ListView.view.width : 258
                                    height: 24
                                    radius: Theme.uiRad(4)
                                    color: isAct ? Qt.alpha(Theme.uiAccent, 0.22) : (ttM.containsMouse ? Qt.alpha(Theme.uiText, 0.06) : "transparent")
                                    border.width: isAct ? 1 : 0; border.color: Theme.uiAccent

                                    Row {
                                        anchors.fill: parent
                                        spacing: 2
                                        Repeater {
                                            model: ttRow.modelData.inputs.concat(ttRow.modelData.outputs)
                                            delegate: Text {
                                                required property var modelData
                                                required property int index
                                                readonly property int totalC: ttRow.modelData.inputs.length + ttRow.modelData.outputs.length
                                                width: Math.max(24, Math.floor(258 / Math.max(1, totalC)))
                                                height: 24
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: String(modelData)
                                                textFormat: Text.PlainText
                                                color: lgRoot.signalColor(modelData)
                                                font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: modelData === 1 || modelData === "ERR"
                                            }
                                        }
                                    }
                                    MouseArea {
                                        id: ttM
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: lgRoot.applyTruthTableRow(ttRow.modelData)
                                    }
                                }
                            }

                            // Copy Table buttons
                            RowLayout {
                                visible: lgRoot.truthTableData.ok
                                Layout.fillWidth: true
                                spacing: 4
                                StudioButton_UX { Layout.fillWidth: true; compact: true; label: "MD"; mono: true; onTriggered: lgRoot.copyTruthTable("markdown") }
                                StudioButton_UX { Layout.fillWidth: true; compact: true; label: "CSV"; mono: true; onTriggered: lgRoot.copyTruthTable("csv") }
                                StudioButton_UX { Layout.fillWidth: true; compact: true; label: "LaTeX"; mono: true; onTriggered: lgRoot.copyTruthTable("latex") }
                            }
                        }
                    }
                }
            }
        }

        // 3. Bottom Telemetry & Conflict/Oscillation Guard Strip
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            color: (lgRoot.simResult.oscillating || (lgRoot.simResult.conflicts && lgRoot.simResult.conflicts.length > 0))
                   ? Qt.alpha(Theme.uiDanger, 0.16)
                   : Qt.alpha(Theme.uiCard, 0.86)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 1; color: Theme.uiBorder }

            Text {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                verticalAlignment: Text.AlignVCenter
                text: {
                    if (lgRoot.simResult.oscillating) return "⚠ Обнаружена осцилляция цепи (лимит 64 итераций за тик)";
                    if (lgRoot.simResult.conflicts && lgRoot.simResult.conflicts.length > 0) return "⚠ Конфликт двойного драйвера на входе (ERR): ПКМ по пину чтобы снять провод";
                    if (lgRoot.statusMsg !== "") return lgRoot.statusMsg;
                    return "Узлов: " + lgRoot.nodes.length + " · Проводов: " + lgRoot.wires.length + " · Зум: " + Math.round(lgRoot.zoomLevel * 100) + "% · ПКМ по узлу/пину — удалить";
                }
                color: (lgRoot.simResult.oscillating || (lgRoot.simResult.conflicts && lgRoot.simResult.conflicts.length > 0) || lgRoot.statusIsErr)
                       ? Theme.uiDanger
                       : (lgRoot.statusMsg !== "" ? Theme.uiSuccess : Theme.uiTextDim)
                font.family: Theme.uiFontMono; font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
    }

}
