.pragma library

// =========================================================================
// [Engine] DEVX LOGIC ENGINE — Pure 4-State Digital Circuit Simulator
// Values: 0 | 1 | "X" | "ERR"
// - Double-driver conflict detection on input pins
// - Oscillation limit per tick (maxIter = 64)
// - Rising-edge flip-flops (SR, D, JK, T), multi-input gates (2/3/4),
//   MUX2, DEMUX2, HALF_ADDER, FULL_ADDER, INPUT, CLOCK, OUTPUT, SEG7
// - Truth table generator (<= 6 inputs / 64 rows) + Markdown/CSV/LaTeX
// - Standalone SVG circuit exporter & built-in presets
// =========================================================================

var V0 = 0;
var V1 = 1;
var VX = "X";
var VERR = "ERR";

var MULTI_INPUT_GATES = { AND: 1, OR: 1, NAND: 1, NOR: 1, XOR: 1, XNOR: 1 };
var SEQUENTIAL_TYPES = { DFF: 1, SRFF: 1, JKFF: 1, TFF: 1, CLOCK: 1 };
var _PIN_LETTERS = ["A", "B", "C", "D"];
var _META_CACHE = {};

function clampInputCount(type, n) {
    if (!MULTI_INPUT_GATES[type]) return 0;
    var k = parseInt(n, 10);
    if (isNaN(k)) return 2;
    return Math.max(2, Math.min(4, k));
}

function nodeMeta(type, inputCount) {
    var t = String(type || "").toUpperCase();
    var cnt = MULTI_INPUT_GATES[t] ? clampInputCount(t, inputCount) : 0;
    var ckey = t + ":" + cnt;
    if (_META_CACHE[ckey]) return _META_CACHE[ckey];
    var res;
    if (MULTI_INPUT_GATES[t]) {
        res = { type: t, category: "gate", title: t, inputs: _PIN_LETTERS.slice(0, cnt), outputs: ["Y"], w: 96, h: Math.max(54, 24 + cnt * 16) };
    } else {
        switch (t) {
            case "INPUT":      res = { type: t, category: "io",    title: "IN",      inputs: [],                  outputs: ["OUT"],         w: 84,  h: 48 }; break;
            case "CLOCK":      res = { type: t, category: "io",    title: "CLK",     inputs: [],                  outputs: ["CLK"],         w: 92,  h: 52 }; break;
            case "OUTPUT":     res = { type: t, category: "io",    title: "LED",     inputs: ["IN"],              outputs: [],              w: 84,  h: 48 }; break;
            case "SEG7":       res = { type: t, category: "io",    title: "7-SEG",   inputs: ["B3","B2","B1","B0"], outputs: [],            w: 102, h: 92 }; break;
            case "BUF":        res = { type: t, category: "gate",  title: "BUF",     inputs: ["A"],               outputs: ["Y"],           w: 86,  h: 48 }; break;
            case "NOT":        res = { type: t, category: "gate",  title: "NOT",     inputs: ["A"],               outputs: ["Y"],           w: 86,  h: 48 }; break;
            case "MUX2":       res = { type: t, category: "block", title: "MUX 2:1", inputs: ["D0", "D1", "S"],   outputs: ["Y"],           w: 112, h: 74 }; break;
            case "DEMUX2":     res = { type: t, category: "block", title: "DEMUX",   inputs: ["IN", "S"],         outputs: ["Y0", "Y1"],    w: 112, h: 66 }; break;
            case "HALF_ADDER": res = { type: t, category: "block", title: "HALF ADD",inputs: ["A", "B"],          outputs: ["SUM", "COUT"], w: 120, h: 66 }; break;
            case "FULL_ADDER": res = { type: t, category: "block", title: "FULL ADD",inputs: ["A", "B", "CIN"],   outputs: ["SUM", "COUT"], w: 122, h: 78 }; break;
            case "DFF":        res = { type: t, category: "ff",    title: "D-FF",    inputs: ["D", "CLK"],        outputs: ["Q", "QN"],     w: 106, h: 66 }; break;
            case "SRFF":       res = { type: t, category: "ff",    title: "SR-FF",   inputs: ["S", "R", "CLK"],   outputs: ["Q", "QN"],     w: 108, h: 76 }; break;
            case "JKFF":       res = { type: t, category: "ff",    title: "JK-FF",   inputs: ["J", "K", "CLK"],   outputs: ["Q", "QN"],     w: 108, h: 76 }; break;
            case "TFF":        res = { type: t, category: "ff",    title: "T-FF",    inputs: ["T", "CLK"],        outputs: ["Q", "QN"],     w: 106, h: 66 }; break;
            default:           res = { type: t, category: "gate",  title: t || "?",  inputs: ["A", "B"],          outputs: ["Y"],           w: 96,  h: 56 }; break;
        }
    }
    _META_CACHE[ckey] = res;
    return res;
}

function invertVal(v) {
    if (v === V0) return V1;
    if (v === V1) return V0;
    if (v === VERR) return VERR;
    return VX;
}

function evalAnd(vals) {
    var hasX = false;
    for (var i = 0; i < vals.length; i++) {
        if (vals[i] === VERR) return VERR;
        if (vals[i] === V0) return V0;
        if (vals[i] !== V1) hasX = true;
    }
    return hasX ? VX : V1;
}

function evalOr(vals) {
    var hasX = false;
    for (var i = 0; i < vals.length; i++) {
        if (vals[i] === VERR) return VERR;
        if (vals[i] === V1) return V1;
        if (vals[i] !== V0) hasX = true;
    }
    return hasX ? VX : V0;
}

function evalXor(vals) {
    var parity = 0;
    for (var i = 0; i < vals.length; i++) {
        if (vals[i] === VERR) return VERR;
        if (vals[i] !== V0 && vals[i] !== V1) return VX;
        parity ^= vals[i];
    }
    return parity ? V1 : V0;
}

function evalCombinationalNode(node, ins, cachedMeta) {
    var meta = cachedMeta || nodeMeta(node.type, node.inputCount);
    var t = meta.type;
    var arr = new Array(meta.inputs.length);
    for (var i = 0; i < meta.inputs.length; i++) {
        var pv = ins[meta.inputs[i]];
        arr[i] = (pv === undefined ? VX : pv);
    }

    switch (t) {
        case "INPUT":
            return { OUT: (node.value === 1 || node.value === true) ? V1 : V0 };
        case "CLOCK":
            return { CLK: (node.value === 1 || node.value === true) ? V1 : V0 };
        case "OUTPUT":
        case "SEG7":
            return {};
        case "BUF":
            return { Y: arr[0] };
        case "NOT":
            return { Y: invertVal(arr[0]) };
        case "AND":
            return { Y: evalAnd(arr) };
        case "NAND":
            return { Y: invertVal(evalAnd(arr)) };
        case "OR":
            return { Y: evalOr(arr) };
        case "NOR":
            return { Y: invertVal(evalOr(arr)) };
        case "XOR":
            return { Y: evalXor(arr) };
        case "XNOR":
            return { Y: invertVal(evalXor(arr)) };
        case "MUX2": {
            var d0 = arr[0], d1 = arr[1], s = arr[2];
            if (s === VERR || d0 === VERR || d1 === VERR) return { Y: VERR };
            if (s === V0) return { Y: d0 };
            if (s === V1) return { Y: d1 };
            return { Y: (d0 === d1) ? d0 : VX };
        }
        case "DEMUX2": {
            var din = arr[0], sel = arr[1];
            if (din === VERR || sel === VERR) return { Y0: VERR, Y1: VERR };
            if (sel === V0) return { Y0: din, Y1: V0 };
            if (sel === V1) return { Y0: V0, Y1: din };
            return { Y0: VX, Y1: VX };
        }
        case "HALF_ADDER": {
            var ha = arr[0], hb = arr[1];
            return { SUM: evalXor([ha, hb]), COUT: evalAnd([ha, hb]) };
        }
        case "FULL_ADDER": {
            var fa = arr[0], fb = arr[1], fc = arr[2];
            var abXor = evalXor([fa, fb]);
            var sum = evalXor([abXor, fc]);
            var cout = evalOr([evalAnd([fa, fb]), evalAnd([fc, abXor])]);
            return { SUM: sum, COUT: cout };
        }
        default:
            return {};
    }
}

function evalFlipFlop(node, ins, prevClkVal) {
    var t = String(node.type || "").toUpperCase();
    var curQ = (node.state === V1 || node.state === V0 || node.state === VERR) ? node.state : V0;
    var clk = ins["CLK"];
    if (clk === undefined) clk = VX;
    var rising = (prevClkVal === V0 && clk === V1);
    var nextQ = curQ;

    if (clk === VERR) {
        nextQ = VERR;
    } else if (rising) {
        if (t === "DFF") {
            var d = ins["D"];
            nextQ = (d === V0 || d === V1 || d === VERR) ? d : VX;
        } else if (t === "TFF") {
            var tv = ins["T"];
            if (tv === VERR) nextQ = VERR;
            else if (tv === V1) nextQ = invertVal(curQ);
            else if (tv === V0) nextQ = curQ;
            else nextQ = VX;
        } else if (t === "SRFF") {
            var sv = ins["S"], rv = ins["R"];
            if (sv === VERR || rv === VERR) nextQ = VERR;
            else if (sv === V1 && rv === V1) nextQ = VERR;
            else if (sv === V1 && rv === V0) nextQ = V1;
            else if (sv === V0 && rv === V1) nextQ = V0;
            else if (sv === V0 && rv === V0) nextQ = curQ;
            else nextQ = VX;
        } else if (t === "JKFF") {
            var jv = ins["J"], kv = ins["K"];
            if (jv === VERR || kv === VERR) nextQ = VERR;
            else if (jv === V1 && kv === V1) nextQ = invertVal(curQ);
            else if (jv === V1 && kv === V0) nextQ = V1;
            else if (jv === V0 && kv === V1) nextQ = V0;
            else if (jv === V0 && kv === V0) nextQ = curQ;
            else nextQ = VX;
        }
    }

    return { nextQ: nextQ, nextClk: clk, outputs: { Q: nextQ, QN: invertVal(nextQ) } };
}

function simulate(circuit, opts) {
    var options = opts || {};
    var maxIter = options.maxIter || 64;
    var nodes = (circuit && Array.isArray(circuit.nodes)) ? circuit.nodes : [];
    var wires = (circuit && Array.isArray(circuit.wires)) ? circuit.wires : [];

    var nodeById = {};
    var nodeMetas = new Array(nodes.length);
    var nodeOutputs = {};
    var nodeInputs = {};
    var prevClkMap = {};
    var ffTypes = { DFF: 1, SRFF: 1, JKFF: 1, TFF: 1 };

    for (var i = 0; i < nodes.length; i++) {
        var n = nodes[i];
        nodeById[n.id] = n;
        var meta = nodeMeta(n.type, n.inputCount);
        nodeMetas[i] = meta;
        nodeOutputs[n.id] = {};
        nodeInputs[n.id] = {};
        for (var oi = 0; oi < meta.outputs.length; oi++) {
            if (ffTypes[n.type]) {
                var qInit = (n.state === V1 || n.state === V0 || n.state === VERR) ? n.state : V0;
                nodeOutputs[n.id][meta.outputs[oi]] = (meta.outputs[oi] === "Q") ? qInit : invertVal(qInit);
            } else if (n._lastOut && n._lastOut[meta.outputs[oi]] !== undefined) {
                nodeOutputs[n.id][meta.outputs[oi]] = n._lastOut[meta.outputs[oi]];
            } else {
                nodeOutputs[n.id][meta.outputs[oi]] = VX;
            }
        }
        if (ffTypes[n.type]) {
            prevClkMap[n.id] = (n.prevClk === V0 || n.prevClk === V1) ? n.prevClk : V0;
        }
    }

    // Detect double-driver conflicts statically per input pin
    var driversByTarget = {};
    var conflicts = [];
    for (var wi = 0; wi < wires.length; wi++) {
        var w = wires[wi];
        var tkey = w.toNode + "::" + w.toPin;
        if (!driversByTarget[tkey]) driversByTarget[tkey] = [];
        driversByTarget[tkey].push(w);
    }
    var conflictTargets = {};
    for (var tk in driversByTarget) {
        if (driversByTarget[tk].length > 1) {
            conflictTargets[tk] = true;
            conflicts.push({ target: tk, count: driversByTarget[tk].length });
        }
    }

    // Seed INPUT and CLOCK outputs immediately
    for (var s = 0; s < nodes.length; s++) {
        var sn = nodes[s];
        if (sn.type === "INPUT" || sn.type === "CLOCK") {
            nodeOutputs[sn.id] = evalCombinationalNode(sn, {});
        }
    }

    var wireValues = {};
    var iterations = 0;
    var converged = false;
    var updatedStates = {};
    var updatedClks = {};

    for (var iter = 0; iter < maxIter; iter++) {
        iterations = iter + 1;
        var changed = false;

        // 1. Gather input pin values from wires
        for (var ni = 0; ni < nodes.length; ni++) {
            var nd = nodes[ni];
            var nMeta = nodeMetas[ni];
            var ins = {};
            for (var pi = 0; pi < nMeta.inputs.length; pi++) {
                var pinName = nMeta.inputs[pi];
                var key = nd.id + "::" + pinName;
                var drvs = driversByTarget[key];
                if (!drvs || drvs.length === 0) {
                    ins[pinName] = VX;
                } else if (drvs.length > 1) {
                    // Double-driver protection: flag ERR on pin and driving wires
                    ins[pinName] = VERR;
                    for (var di = 0; di < drvs.length; di++) wireValues[drvs[di].id] = VERR;
                } else {
                    var dw = drvs[0];
                    var srcOut = nodeOutputs[dw.fromNode];
                    var val = (srcOut && srcOut[dw.fromPin] !== undefined) ? srcOut[dw.fromPin] : VX;
                    ins[pinName] = val;
                    wireValues[dw.id] = val;
                }
            }
            nodeInputs[nd.id] = ins;
        }

        // 2. Evaluate all nodes
        for (var ei = 0; ei < nodes.length; ei++) {
            var en = nodes[ei];
            var nextOut;
            if (ffTypes[en.type]) {
                var ffRes = evalFlipFlop(en, nodeInputs[en.id], prevClkMap[en.id]);
                updatedStates[en.id] = ffRes.nextQ;
                updatedClks[en.id] = ffRes.nextClk;
                nextOut = ffRes.outputs;
            } else {
                nextOut = evalCombinationalNode(en, nodeInputs[en.id], nodeMetas[ei]);
            }
            var oldOut = nodeOutputs[en.id] || {};
            for (var ok in nextOut) {
                if (oldOut[ok] !== nextOut[ok]) {
                    oldOut[ok] = nextOut[ok];
                    changed = true;
                }
            }
            nodeOutputs[en.id] = oldOut;
        }

        if (!changed) {
            converged = true;
            break;
        }
    }

    // Persist latched FF states & combinational last outputs if requested (live simulation mode)
    if (options.commitState !== false) {
        for (var ci = 0; ci < nodes.length; ci++) {
            var cn = nodes[ci];
            if (ffTypes[cn.type]) {
                if (updatedStates[cn.id] !== undefined) cn.state = updatedStates[cn.id];
                if (updatedClks[cn.id] !== undefined) cn.prevClk = updatedClks[cn.id];
            } else if (nodeOutputs[cn.id]) {
                cn._lastOut = Object.assign({}, nodeOutputs[cn.id]);
            }
        }
    }

    var oscillating = !converged;
    if (oscillating) {
        for (var wj = 0; wj < wires.length; wj++) {
            // Mark unresolved feedback wires as ERR so oscillation is visually obvious
            if (wireValues[wires[wj].id] === undefined) wireValues[wires[wj].id] = VERR;
        }
    }

    return {
        ok: true,
        nodeOutputs: nodeOutputs,
        nodeInputs: nodeInputs,
        wireValues: wireValues,
        conflicts: conflicts,
        oscillating: oscillating,
        iterations: iterations
    };
}

function seg7DisplayChar(ins) {
    if (!ins) return "-";
    var b3 = ins["B3"], b2 = ins["B2"], b1 = ins["B1"], b0 = ins["B0"];
    var bits = [b3, b2, b1, b0];
    for (var i = 0; i < 4; i++) {
        if (bits[i] === VERR) return "E";
        if (bits[i] !== V0 && bits[i] !== V1) return "-";
    }
    var n = (b3 << 3) | (b2 << 2) | (b1 << 1) | b0;
    return n.toString(16).toUpperCase();
}

function hasCombinationalCycle(circuit) {
    var nodes = (circuit && circuit.nodes) ? circuit.nodes : [];
    var wires = (circuit && circuit.wires) ? circuit.wires : [];
    var adj = {};
    for (var i = 0; i < nodes.length; i++) adj[nodes[i].id] = [];
    for (var w = 0; w < wires.length; w++) {
        if (adj[wires[w].fromNode]) adj[wires[w].fromNode].push(wires[w].toNode);
    }
    var color = {}; // 0=unvisited, 1=visiting, 2=done
    function dfs(u) {
        color[u] = 1;
        var nexts = adj[u] || [];
        for (var k = 0; k < nexts.length; k++) {
            var v = nexts[k];
            if (color[v] === 1) return true;
            if (!color[v] && dfs(v)) return true;
        }
        color[u] = 2;
        return false;
    }
    for (var j = 0; j < nodes.length; j++) {
        if (!color[nodes[j].id] && dfs(nodes[j].id)) return true;
    }
    return false;
}

function generateTruthTable(circuit) {
    var nodes = (circuit && circuit.nodes) ? circuit.nodes : [];
    var inputs = [];
    var outputs = [];
    var isSeq = false;

    for (var i = 0; i < nodes.length; i++) {
        var n = nodes[i];
        if (SEQUENTIAL_TYPES[n.type]) isSeq = true;
        if (n.type === "INPUT") inputs.push(n);
        if (n.type === "OUTPUT") outputs.push(n);
    }
    if (!isSeq && hasCombinationalCycle(circuit)) isSeq = true;

    inputs.sort(function(a, b) { return (a.label || a.id).localeCompare(b.label || b.id); });
    outputs.sort(function(a, b) { return (a.label || a.id).localeCompare(b.label || b.id); });

    if (inputs.length === 0) {
        return { ok: false, error: "Добавьте хотя бы один узел INPUT", isSequential: isSeq, inputCount: 0, rows: [] };
    }
    if (inputs.length > 6) {
        return {
            ok: false,
            tooManyInputs: true,
            isSequential: isSeq,
            inputCount: inputs.length,
            error: "Слишком много входов (" + inputs.length + " > 6, максимум 64 строки)"
        };
    }

    var totalComb = 1 << inputs.length;
    var rows = [];
    var clone = JSON.parse(JSON.stringify(circuit));
    var cloneMap = {};
    for (var ci = 0; ci < clone.nodes.length; ci++) cloneMap[clone.nodes[ci].id] = clone.nodes[ci];

    for (var mask = 0; mask < totalComb; mask++) {
        var inVals = [];
        for (var b = 0; b < inputs.length; b++) {
            var bit = (mask >> (inputs.length - 1 - b)) & 1;
            cloneMap[inputs[b].id].value = bit;
            inVals.push(bit);
        }
        var sim = simulate(clone, { maxIter: 48, commitState: false });
        var outVals = [];
        for (var o = 0; o < outputs.length; o++) {
            var oIns = sim.nodeInputs[outputs[o].id] || {};
            outVals.push(oIns["IN"] === undefined ? VX : oIns["IN"]);
        }
        rows.push({
            inputs: inVals,
            outputs: outVals,
            oscillating: sim.oscillating
        });
    }

    return {
        ok: true,
        isSequential: isSeq,
        inputIds: inputs.map(function(n) { return n.id; }),
        inputNames: inputs.map(function(n) { return n.label || n.id; }),
        outputNames: outputs.map(function(n) { return n.label || n.id; }),
        rows: rows
    };
}

function formatTruthTable(tt, fmt) {
    if (!tt || !tt.ok) return "";
    var headers = tt.inputNames.concat(tt.outputNames);
    if (fmt === "csv") {
        var lines = [headers.join(",")];
        for (var i = 0; i < tt.rows.length; i++) {
            lines.push(tt.rows[i].inputs.concat(tt.rows[i].outputs).join(","));
        }
        return lines.join("\n") + "\n";
    }
    if (fmt === "latex") {
        var colsSpec = "";
        for (var c = 0; c < tt.inputNames.length; c++) colsSpec += "c";
        colsSpec += "|";
        for (var o = 0; o < tt.outputNames.length; o++) colsSpec += "c";
        var lns = ["\\begin{array}{" + colsSpec + "}", headers.join(" & ") + " \\\\ \\hline"];
        for (var r = 0; r < tt.rows.length; r++) {
            lns.push(tt.rows[r].inputs.concat(tt.rows[r].outputs).join(" & ") + " \\\\");
        }
        lns.push("\\end{array}");
        return lns.join("\n");
    }
    // Markdown
    var md = [
        "| " + headers.join(" | ") + " |",
        "| " + headers.map(function() { return "---"; }).join(" | ") + " |"
    ];
    for (var m = 0; m < tt.rows.length; m++) {
        md.push("| " + tt.rows[m].inputs.concat(tt.rows[m].outputs).join(" | ") + " |");
    }
    return md.join("\n") + "\n";
}

function pinPosition(node, isOutput, pinIndex) {
    var meta = nodeMeta(node.type, node.inputCount);
    var list = isOutput ? meta.outputs : meta.inputs;
    var cnt = Math.max(1, list.length);
    var step = meta.h / (cnt + 1);
    return {
        x: node.x + (isOutput ? meta.w : 0),
        y: node.y + Math.round(step * (pinIndex + 1))
    };
}

function exportCircuitSvg(circuit, simState, colors) {
    var nodes = (circuit && circuit.nodes) ? circuit.nodes : [];
    var wires = (circuit && circuit.wires) ? circuit.wires : [];
    var c = colors || { bg: "#0f1117", card: "#1a1d26", accent: "#05d9e8", text: "#f2f2f5", dim: "#7a8090", danger: "#ef4444", warn: "#f59e0b" };
    var maxX = 480, maxY = 300;
    var nodeMap = {};
    for (var i = 0; i < nodes.length; i++) {
        var n = nodes[i];
        nodeMap[n.id] = n;
        var m = nodeMeta(n.type, n.inputCount);
        if (n.x + m.w + 48 > maxX) maxX = n.x + m.w + 48;
        if (n.y + m.h + 48 > maxY) maxY = n.y + m.h + 48;
    }

    function esc(s) { return String(s || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
    function sigColor(v) {
        if (v === V1) return c.accent;
        if (v === VERR) return c.danger;
        if (v === VX) return c.warn;
        return c.dim;
    }

    var parts = [
        '<svg xmlns="http://www.w3.org/2000/svg" width="' + maxX + '" height="' + maxY + '" viewBox="0 0 ' + maxX + ' ' + maxY + '">',
        '<rect width="100%" height="100%" fill="' + c.bg + '" rx="12"/>'
    ];

    // Wires
    for (var wi = 0; wi < wires.length; wi++) {
        var w = wires[wi];
        var fn = nodeMap[w.fromNode], tn = nodeMap[w.toNode];
        if (!fn || !tn) continue;
        var fm = nodeMeta(fn.type, fn.inputCount), tm = nodeMeta(tn.type, tn.inputCount);
        var fi = fm.outputs.indexOf(w.fromPin), ti = tm.inputs.indexOf(w.toPin);
        if (fi < 0 || ti < 0) continue;
        var p1 = pinPosition(fn, true, fi), p2 = pinPosition(tn, false, ti);
        var dx = Math.max(36, Math.abs(p2.x - p1.x) * 0.45);
        var wv = (simState && simState.wireValues) ? simState.wireValues[w.id] : VX;
        parts.push('<path d="M ' + p1.x + ' ' + p1.y + ' C ' + (p1.x + dx) + ' ' + p1.y + ', ' + (p2.x - dx) + ' ' + p2.y + ', ' + p2.x + ' ' + p2.y + '" fill="none" stroke="' + sigColor(wv) + '" stroke-width="' + (wv === V1 ? 3 : 2) + '"/>');
    }

    // Nodes
    for (var ni = 0; ni < nodes.length; ni++) {
        var nd = nodes[ni];
        var nm = nodeMeta(nd.type, nd.inputCount);
        parts.push('<rect x="' + nd.x + '" y="' + nd.y + '" width="' + nm.w + '" height="' + nm.h + '" rx="8" fill="' + c.card + '" stroke="' + c.accent + '" stroke-width="1.5"/>');
        parts.push('<text x="' + (nd.x + nm.w / 2) + '" y="' + (nd.y + nm.h / 2 + 4) + '" fill="' + c.text + '" font-family="monospace" font-size="11" font-weight="bold" text-anchor="middle">' + esc(nd.label || nm.title) + '</text>');
    }

    parts.push("</svg>");
    return parts.join("\n");
}

function presets() {
    return [
        {
            id: "half_adder",
            name: "Полусумматор (Half Adder)",
            circuit: {
                name: "Half Adder",
                nodes: [
                    { id: "in_a", type: "INPUT", label: "A", x: 60,  y: 80,  value: 1 },
                    { id: "in_b", type: "INPUT", label: "B", x: 60,  y: 180, value: 1 },
                    { id: "g_xor", type: "XOR",  label: "XOR", x: 250, y: 76,  inputCount: 2 },
                    { id: "g_and", type: "AND",  label: "AND", x: 250, y: 176, inputCount: 2 },
                    { id: "out_s", type: "OUTPUT", label: "SUM",   x: 450, y: 80 },
                    { id: "out_c", type: "OUTPUT", label: "CARRY", x: 450, y: 180 }
                ],
                wires: [
                    { id: "w1", fromNode: "in_a", fromPin: "OUT", toNode: "g_xor", toPin: "A" },
                    { id: "w2", fromNode: "in_b", fromPin: "OUT", toNode: "g_xor", toPin: "B" },
                    { id: "w3", fromNode: "in_a", fromPin: "OUT", toNode: "g_and", toPin: "A" },
                    { id: "w4", fromNode: "in_b", fromPin: "OUT", toNode: "g_and", toPin: "B" },
                    { id: "w5", fromNode: "g_xor", fromPin: "Y", toNode: "out_s", toPin: "IN" },
                    { id: "w6", fromNode: "g_and", fromPin: "Y", toNode: "out_c", toPin: "IN" }
                ]
            }
        },
        {
            id: "full_adder",
            name: "Полный сумматор (Full Adder)",
            circuit: {
                name: "Full Adder",
                nodes: [
                    { id: "fa_a",  type: "INPUT", label: "A",   x: 60,  y: 60,  value: 1 },
                    { id: "fa_b",  type: "INPUT", label: "B",   x: 60,  y: 136, value: 0 },
                    { id: "fa_ci", type: "INPUT", label: "Cin", x: 60,  y: 212, value: 1 },
                    { id: "fa_blk", type: "FULL_ADDER", label: "FULL ADD", x: 240, y: 120 },
                    { id: "fa_sum", type: "OUTPUT", label: "SUM",  x: 460, y: 100 },
                    { id: "fa_co",  type: "OUTPUT", label: "COUT", x: 460, y: 184 }
                ],
                wires: [
                    { id: "fw1", fromNode: "fa_a",  fromPin: "OUT", toNode: "fa_blk", toPin: "A" },
                    { id: "fw2", fromNode: "fa_b",  fromPin: "OUT", toNode: "fa_blk", toPin: "B" },
                    { id: "fw3", fromNode: "fa_ci", fromPin: "OUT", toNode: "fa_blk", toPin: "CIN" },
                    { id: "fw4", fromNode: "fa_blk", fromPin: "SUM",  toNode: "fa_sum", toPin: "IN" },
                    { id: "fw5", fromNode: "fa_blk", fromPin: "COUT", toNode: "fa_co",  toPin: "IN" }
                ]
            }
        },
        {
            id: "d_flipflop",
            name: "D-триггер (D Flip-Flop)",
            circuit: {
                name: "D Flip-Flop",
                nodes: [
                    { id: "d_in",  type: "INPUT", label: "D",   x: 60,  y: 90,  value: 1 },
                    { id: "d_clk", type: "CLOCK", label: "CLK", x: 60,  y: 180, value: 0, freqHz: 1.0 },
                    { id: "d_ff",  type: "DFF",   label: "D-FF", x: 250, y: 120, state: 0, prevClk: 0 },
                    { id: "d_q",   type: "OUTPUT", label: "Q",  x: 450, y: 96 },
                    { id: "d_qn",  type: "OUTPUT", label: "Q̄", x: 450, y: 176 }
                ],
                wires: [
                    { id: "dw1", fromNode: "d_in",  fromPin: "OUT", toNode: "d_ff", toPin: "D" },
                    { id: "dw2", fromNode: "d_clk", fromPin: "CLK", toNode: "d_ff", toPin: "CLK" },
                    { id: "dw3", fromNode: "d_ff",  fromPin: "Q",   toNode: "d_q",  toPin: "IN" },
                    { id: "dw4", fromNode: "d_ff",  fromPin: "QN",  toNode: "d_qn", toPin: "IN" }
                ]
            }
        }
    ];
}
