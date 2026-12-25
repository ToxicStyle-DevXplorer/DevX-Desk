.pragma library

// =========================================================================
// [Lib] STUDENT COMPANION — Knowledge Graph Layout & Physics Engine
// Modes: GIT GRAPH | SKILL TREE | RADIAL | METRO MAP | CONSTELLATION
// Computes filtering, degree scaling, per-mode animation metadata, ancestor
// chains, and bounded Obsidian-style force-directed physics.
// =========================================================================

var MODES = [
    { id: "git",           label: "GIT GRAPH" },
    { id: "skill",         label: "SKILL TREE" },
    { id: "radial",        label: "RADIAL" },
    { id: "metro",         label: "METRO MAP" },
    { id: "constellation", label: "CONSTELLATION" }
];

function defaultSettings() {
    return {
        showTags: true,
        showTasks: true,
        hideOrphans: false,
        studyStatus: "all",
        showArrows: true,
        textFadeThreshold: -0.40,
        nodeSizeScale: 1.00,
        scaleByDegree: true,
        lineThickness: 1.30,
        clickAction: "obsidian",
        centerForce: 0.45,
        repelForce: 11.00,
        linkForce: 0.50,
        linkDistance: 160.0,
        animSpeedMul: 1.00
    };
}

function mergeSettings(raw) {
    var base = defaultSettings();
    if (!raw || typeof raw !== "object") return base;
    for (var k in base) {
        if (raw[k] !== undefined && raw[k] !== null) base[k] = raw[k];
    }
    return base;
}

function modeLabel(modeId) {
    var m = String(modeId || "git");
    for (var i = 0; i < MODES.length; i++) {
        if (MODES[i].id === m) return MODES[i].label;
    }
    return "GIT GRAPH";
}

function cycleMode(currentId, delta) {
    var idx = 0;
    for (var i = 0; i < MODES.length; i++) {
        if (MODES[i].id === currentId) { idx = i; break; }
    }
    var n = MODES.length;
    return MODES[(idx + delta + n) % n].id;
}

function _cloneNodes(rawNodes) {
    var out = [];
    for (var i = 0; i < rawNodes.length; i++) {
        var s = rawNodes[i];
        if (!s) continue;
        var baseR = (s.type === "root") ? 14 : (s.type === "subject" ? 11 : (s.type === "tag" ? (s.crossSubject ? 9 : 6) : 7));
        var tagsArr = Array.isArray(s.tags) ? s.tags.slice() : [];
        var lblStr = String(s.label || "");
        var subjStr = String(s.subject || "");
        var searchHay = (lblStr + " " + subjStr + " " + tagsArr.join(" ")).toLowerCase();
        out.push({
            id: String(s.id || ("n_" + i)),
            type: String(s.type || "note"),
            label: lblStr,
            stem: String(s.stem || s.label || ""),
            subject: subjStr,
            _searchHay: searchHay,
            colorIdx: (s.colorIdx !== undefined && s.colorIdx !== null) ? Number(s.colorIdx) : 0,
            path: String(s.path || ""),
            indexPath: String(s.indexPath || ""),
            sourcePath: String(s.sourcePath || ""),
            date: String(s.date || ""),
            tags: tagsArr,
            links: Array.isArray(s.links) ? s.links.slice() : [],
            progress: Number(s.progress || 0),
            mastery: (s.mastery !== undefined && s.mastery !== null) ? Number(s.mastery) : -1,
            cardCount: Number(s.cardCount || 0),
            knownCount: Number(s.knownCount || 0),
            hasOpenHw: Boolean(s.hasOpenHw),
            isDraft: Boolean(s.isDraft),
            status: String(s.status || ""),
            due: String(s.due || ""),
            crossSubject: Boolean(s.crossSubject),
            x: 0,
            y: 0,
            vx: 0,
            vy: 0,
            baseR: baseR,
            r: baseR,
            degree: 0,
            inDegree: 0,
            outDegree: 0,
            laneX: 0,
            labelX: 0,
            labelAbove: true,
            isTransfer: false,
            unlocked: false,
            visible: true,
            pinned: false,
            parentId: "",
            depth: 0,
            birthT: 0.0,
            parentBirthT: 0.0,
            orbitR: 0.0,
            orbitAngle: 0.0,
            ringIdx: 0,
            laneStartX: 0,
            laneEndX: 0,
            stationFrac: 0.0
        });
    }
    return out;
}

function _buildMaps(nodes, edges) {
    var byId = {};
    var neighbors = {};
    var parentById = {};
    for (var i = 0; i < nodes.length; i++) {
        byId[nodes[i].id] = nodes[i];
        neighbors[nodes[i].id] = {};
    }
    for (var e = 0; e < edges.length; e++) {
        var ed = edges[e];
        if (!ed || !byId[ed.source] || !byId[ed.target]) continue;
        neighbors[ed.source][ed.target] = true;
        neighbors[ed.target][ed.source] = true;
        if (ed.kind === "hierarchy") {
            parentById[ed.target] = ed.source;
            byId[ed.target].parentId = ed.source;
        }
    }
    return { byId: byId, neighbors: neighbors, parentById: parentById };
}

function _calcBounds(nodes) {
    var minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
    for (var i = 0; i < nodes.length; i++) {
        var n = nodes[i];
        if (!n.visible) continue;
        var padR = Math.max(26, n.r + 22);
        if (n.x - padR < minX) minX = n.x - padR;
        if (n.y - padR < minY) minY = n.y - padR;
        if (n.x + padR + 140 > maxX) maxX = n.x + padR + 140;
        if (n.y + padR > maxY) maxY = n.y + padR;
    }
    if (!isFinite(minX)) return { minX: -200, minY: -150, maxX: 200, maxY: 150 };
    return { minX: minX, minY: minY, maxX: maxX, maxY: maxY };
}

function _nodeUnlocked(n) {
    if (n.type === "root") return n.progress >= 0.6;
    if (n.type === "subject") return n.progress >= 0.8;
    if (n.type === "lab") return n.status === "graded";
    if (n.type === "note") return n.mastery >= 0.8;
    return false;
}

function computeDisplayRadius(node, settings) {
    var cfg = settings || defaultSettings();
    var scale = Math.max(0.5, Math.min(2.2, Number(cfg.nodeSizeScale || 1.0)));
    var degBonus = cfg.scaleByDegree ? Math.min(9, Math.sqrt(Math.max(0, node.degree)) * 2.4) : 0;
    return Math.max(3, (node.baseR + degBonus) * scale);
}

function ancestorChain(layout, nodeId) {
    var nodesMap = {};
    var edgeMap = {};
    if (!layout || !nodeId || !layout.parentById) return { nodes: nodesMap, edges: edgeMap };
    var cur = String(nodeId);
    var guard = 0;
    while (cur && guard < 16) {
        nodesMap[cur] = true;
        var p = layout.parentById[cur];
        if (!p) break;
        edgeMap[p + "->" + cur] = true;
        cur = p;
        guard++;
    }
    return { nodes: nodesMap, edges: edgeMap };
}

function computeLayout(graphData, modeId, radialCenterId, rawSettings, bigBangSeed) {
    var cfg = mergeSettings(rawSettings);
    var distK = Math.max(0.45, Math.min(2.8, Number(cfg.linkDistance || 160) / 160.0));
    var rawNodes = (graphData && Array.isArray(graphData.nodes)) ? graphData.nodes : [];
    var rawEdges = (graphData && Array.isArray(graphData.edges)) ? graphData.edges : [];
    var nodes = _cloneNodes(rawNodes);
    var edges = [];
    for (var ei = 0; ei < rawEdges.length; ei++) {
        var ed = rawEdges[ei];
        if (ed && ed.source && ed.target) {
            edges.push({ source: String(ed.source), target: String(ed.target), kind: String(ed.kind || "hierarchy") });
        }
    }

    var maps = _buildMaps(nodes, edges);

    // 1. Pre-compute semantic link count (for orphan filter) and full degree
    var semanticLinks = {};
    for (var dIdx = 0; dIdx < edges.length; dIdx++) {
        var de = edges[dIdx];
        if (!maps.byId[de.source] || !maps.byId[de.target]) continue;
        maps.byId[de.source].degree += 1;
        maps.byId[de.source].outDegree += 1;
        maps.byId[de.target].degree += 1;
        maps.byId[de.target].inDegree += 1;
        if (de.kind === "wikilink" || de.kind === "shared_tag") {
            semanticLinks[de.source] = (semanticLinks[de.source] || 0) + 1;
            semanticLinks[de.target] = (semanticLinks[de.target] || 0) + 1;
        }
    }

    // 2. Apply Settings Filters
    for (var fi = 0; fi < nodes.length; fi++) {
        var fnNode = nodes[fi];
        fnNode.unlocked = _nodeUnlocked(fnNode);
        fnNode.r = computeDisplayRadius(fnNode, cfg);
        if (fnNode.type === "tag" && !cfg.showTags) {
            fnNode.visible = false;
        } else if ((fnNode.type === "hw" || fnNode.type === "lab") && !cfg.showTasks) {
            fnNode.visible = false;
        } else if (fnNode.type === "note") {
            if (cfg.hideOrphans && !(semanticLinks[fnNode.id] > 0)) {
                fnNode.visible = false;
            } else if (cfg.studyStatus === "review" && fnNode.cardCount > 0 && fnNode.mastery >= 0.8) {
                fnNode.visible = false;
            } else if (cfg.studyStatus === "known" && !(fnNode.cardCount > 0 && fnNode.mastery >= 0.8)) {
                fnNode.visible = false;
            }
        }
    }

    // Group visible nodes
    var subjects = [];
    var notesBySubj = {};
    var extrasBySubj = {};
    var tags = [];
    var rootNode = null;

    for (var i = 0; i < nodes.length; i++) {
        var n = nodes[i];
        if (!n.visible) continue;
        if (n.type === "root") {
            rootNode = n;
            n.depth = 0;
        } else if (n.type === "subject") {
            subjects.push(n);
            notesBySubj[n.subject] = [];
            extrasBySubj[n.subject] = [];
            n.depth = 0;
        } else if (n.type === "note") {
            if (!notesBySubj[n.subject]) notesBySubj[n.subject] = [];
            notesBySubj[n.subject].push(n);
            n.depth = 1;
        } else if (n.type === "tag") {
            n.isTransfer = n.crossSubject;
            tags.push(n);
            n.depth = 2;
        } else {
            if (!extrasBySubj[n.subject]) extrasBySubj[n.subject] = [];
            extrasBySubj[n.subject].push(n);
            n.depth = 2;
        }
    }

    var m = String(modeId || "git");
    var lanes = [];
    var timelineEvents = [];
    var centerId = radialCenterId || "root";

    if (m === "git") {
        var trunkX = 76;
        var laneGap = Math.round(34 * Math.max(0.75, Math.min(1.6, distK)));
        var labelColX = trunkX + 54 + Math.max(1, subjects.length) * laneGap + 22;
        var rowStepNote = Math.round(36 * Math.max(0.72, Math.min(1.65, distK)));
        var rowStepExtra = Math.round(28 * Math.max(0.72, Math.min(1.5, distK)));
        var rowY = 64;

        if (rootNode) {
            rootNode.x = trunkX;
            rootNode.y = rowY;
            rootNode.labelX = labelColX;
            rootNode.birthT = 0.0;
            rootNode.parentBirthT = 0.0;
            rowY += 54;
        }

        var chronoList = [];
        for (var si = 0; si < subjects.length; si++) {
            var sNode = subjects[si];
            var lx = trunkX + 54 + si * laneGap;
            sNode.laneX = lx;
            sNode.x = lx;
            sNode.y = rowY;
            sNode.labelX = labelColX;
            lanes.push({ x: lx, colorIdx: sNode.colorIdx, startY: rowY, endY: rowY, subject: sNode.subject, birthT: 0.0, endT: 0.0 });
            chronoList.push({ node: sNode, date: "0000-" + (si < 10 ? "0" : "") + si, laneIdx: si });
            rowY += Math.round(40 * Math.max(0.8, Math.min(1.5, distK)));

            var sNotes = (notesBySubj[sNode.subject] || []).slice();
            sNotes.sort(function (a, b) { return a.date < b.date ? -1 : (a.date > b.date ? 1 : 0); });
            for (var ni = 0; ni < sNotes.length; ni++) {
                var nt = sNotes[ni];
                nt.x = lx;
                nt.y = rowY;
                nt.laneX = lx;
                nt.labelX = labelColX;
                lanes[lanes.length - 1].endY = rowY;
                chronoList.push({ node: nt, date: nt.date || "9999-99-99", laneIdx: si });
                rowY += rowStepNote;
            }

            var sEx = extrasBySubj[sNode.subject] || [];
            for (var xi = 0; xi < sEx.length; xi++) {
                var ex = sEx[xi];
                ex.x = lx + 18;
                ex.y = rowY;
                ex.laneX = lx;
                ex.labelX = labelColX + 12;
                lanes[lanes.length - 1].endY = rowY;
                chronoList.push({ node: ex, date: ex.date || ex.due || "9999-99-99", laneIdx: si });
                rowY += rowStepExtra;
            }
            rowY += 16;
        }

        // Assign progressive birthT top-to-bottom + record Timelapse events
        var totalGit = Math.max(1, chronoList.length);
        for (var gi = 0; gi < chronoList.length; gi++) {
            var item = chronoList[gi];
            var bt = 0.06 + (gi / totalGit) * 0.78;
            item.node.birthT = bt;
            var par = maps.byId[item.node.parentId];
            item.node.parentBirthT = par ? Math.min(bt, par.birthT) : 0.0;
            if (lanes[item.laneIdx]) {
                if (item.node.type === "subject") lanes[item.laneIdx].birthT = bt;
                lanes[item.laneIdx].endT = Math.max(lanes[item.laneIdx].endT, bt);
            }
            timelineEvents.push({
                t: bt,
                x: item.node.x,
                y: item.node.y,
                date: item.node.date || "",
                label: item.node.label
            });
        }

        for (var ti = 0; ti < tags.length; ti++) tags[ti].visible = false;
    } else if (m === "skill") {
        var colGap = Math.round(285 * Math.max(0.65, Math.min(1.85, distK)));
        var xSubj = 110;
        var xNote = xSubj + colGap;
        var xExtra = xNote + colGap;
        var curY = 70;
        var rowUnit = Math.round(44 * Math.max(0.72, Math.min(1.6, distK)));

        if (rootNode) rootNode.visible = false;
        for (var st = 0; st < tags.length; st++) tags[st].visible = false;

        for (var ss = 0; ss < subjects.length; ss++) {
            var sn = subjects[ss];
            var snNotes = notesBySubj[sn.subject] || [];
            var snEx = extrasBySubj[sn.subject] || [];
            var rows = Math.max(1, snNotes.length, snEx.length);
            var bandH = Math.max(64, rows * rowUnit);
            sn.x = xSubj;
            sn.y = curY + bandH / 2;
            sn.birthT = 0.04 + (ss / Math.max(1, subjects.length)) * 0.16;
            sn.parentBirthT = 0.0;

            for (var nn = 0; nn < snNotes.length; nn++) {
                var nStep = bandH / (snNotes.length + 1);
                snNotes[nn].x = xNote;
                snNotes[nn].y = curY + nStep * (nn + 1);
                snNotes[nn].birthT = 0.30 + (nn / Math.max(1, snNotes.length)) * 0.24;
                snNotes[nn].parentBirthT = sn.birthT;
            }
            for (var xx = 0; xx < snEx.length; xx++) {
                var eStep = bandH / (snEx.length + 1);
                snEx[xx].x = xExtra;
                snEx[xx].y = curY + eStep * (xx + 1);
                snEx[xx].birthT = 0.62 + (xx / Math.max(1, snEx.length)) * 0.22;
                var xp = maps.byId[snEx[xx].parentId];
                snEx[xx].parentBirthT = xp ? xp.birthT : 0.45;
            }
            curY += bandH + 28;
        }
    } else if (m === "radial") {
        var rScale = Math.max(0.6, Math.min(1.85, distK));
        var rCenter = (maps.byId[centerId] && maps.byId[centerId].visible) ? centerId : "root";
        centerId = rCenter;

        if (rCenter === "root" || !maps.byId[rCenter] || maps.byId[rCenter].type !== "subject") {
            centerId = "root";
            if (rootNode) {
                rootNode.x = 0; rootNode.y = 0;
                rootNode.orbitR = 0; rootNode.orbitAngle = 0; rootNode.ringIdx = 0;
                rootNode.birthT = 0.0;
            }
            var r1 = Math.round(170 * rScale);
            var r2 = Math.round(330 * rScale);
            var r3 = Math.round(455 * rScale);
            var sCount = Math.max(1, subjects.length);
            for (var rs = 0; rs < subjects.length; rs++) {
                var angS = (rs / sCount) * Math.PI * 2 - Math.PI / 2;
                var sub = subjects[rs];
                sub.x = Math.cos(angS) * r1;
                sub.y = Math.sin(angS) * r1;
                sub.orbitR = r1; sub.orbitAngle = angS; sub.ringIdx = 1;
                sub.birthT = 0.14; sub.parentBirthT = 0.0;

                var subNotes = notesBySubj[sub.subject] || [];
                var arcSpan = Math.min(Math.PI * 1.45, (Math.PI * 2 / sCount) * 0.86);
                for (var rn = 0; rn < subNotes.length; rn++) {
                    var t = subNotes.length === 1 ? 0 : (rn / (subNotes.length - 1)) - 0.5;
                    var angN = angS + t * arcSpan;
                    subNotes[rn].x = Math.cos(angN) * r2;
                    subNotes[rn].y = Math.sin(angN) * r2;
                    subNotes[rn].orbitR = r2; subNotes[rn].orbitAngle = angN; subNotes[rn].ringIdx = 2;
                    subNotes[rn].birthT = 0.34; subNotes[rn].parentBirthT = 0.14;
                }
                var subEx = extrasBySubj[sub.subject] || [];
                for (var re = 0; re < subEx.length; re++) {
                    var te = subEx.length === 1 ? 0 : (re / (subEx.length - 1)) - 0.5;
                    var angE = angS + te * arcSpan * 0.9;
                    subEx[re].x = Math.cos(angE) * r3;
                    subEx[re].y = Math.sin(angE) * r3;
                    subEx[re].orbitR = r3; subEx[re].orbitAngle = angE; subEx[re].ringIdx = 3;
                    subEx[re].birthT = 0.54; subEx[re].parentBirthT = 0.34;
                }
            }
            for (var rt = 0; rt < tags.length; rt++) {
                var angT = (rt / Math.max(1, tags.length)) * Math.PI * 2 - Math.PI / 2 + 0.15;
                tags[rt].x = Math.cos(angT) * r3;
                tags[rt].y = Math.sin(angT) * r3;
                tags[rt].orbitR = r3; tags[rt].orbitAngle = angT; tags[rt].ringIdx = 3;
                tags[rt].birthT = 0.58; tags[rt].parentBirthT = 0.34;
            }
        } else {
            var focusNode = maps.byId[rCenter];
            var focusSubj = focusNode.subject;
            var rf1 = Math.round(185 * rScale);
            var rf2 = Math.round(340 * rScale);
            focusNode.x = 0; focusNode.y = 0;
            focusNode.orbitR = 0; focusNode.orbitAngle = 0; focusNode.ringIdx = 0;
            focusNode.birthT = 0.0;
            if (rootNode) rootNode.visible = false;
            for (var os = 0; os < subjects.length; os++) {
                if (subjects[os].id !== rCenter) subjects[os].visible = false;
            }
            for (var an = 0; an < nodes.length; an++) {
                var cand = nodes[an];
                if ((cand.type === "note" || cand.type === "lab" || cand.type === "hw") && cand.subject !== focusSubj) {
                    cand.visible = false;
                }
            }
            var fNotes = notesBySubj[focusSubj] || [];
            for (var fn = 0; fn < fNotes.length; fn++) {
                var fa = (fn / Math.max(1, fNotes.length)) * Math.PI * 2 - Math.PI / 2;
                fNotes[fn].x = Math.cos(fa) * rf1;
                fNotes[fn].y = Math.sin(fa) * rf1;
                fNotes[fn].orbitR = rf1; fNotes[fn].orbitAngle = fa; fNotes[fn].ringIdx = 1;
                fNotes[fn].birthT = 0.22; fNotes[fn].parentBirthT = 0.0;
            }
            var fEx = extrasBySubj[focusSubj] || [];
            for (var fx = 0; fx < fEx.length; fx++) {
                var fxa = (fx / Math.max(1, fEx.length)) * Math.PI * 2 - Math.PI / 2 + 0.2;
                fEx[fx].x = Math.cos(fxa) * rf2;
                fEx[fx].y = Math.sin(fxa) * rf2;
                fEx[fx].orbitR = rf2; fEx[fx].orbitAngle = fxa; fEx[fx].ringIdx = 2;
                fEx[fx].birthT = 0.48; fEx[fx].parentBirthT = 0.22;
            }
            var visTags = [];
            for (var ft = 0; ft < tags.length; ft++) {
                var linked = false;
                var nb = maps.neighbors[tags[ft].id] || {};
                for (var nbId in nb) {
                    if (maps.byId[nbId] && maps.byId[nbId].subject === focusSubj) { linked = true; break; }
                }
                tags[ft].visible = linked;
                if (linked) visTags.push(tags[ft]);
            }
            for (var vt = 0; vt < visTags.length; vt++) {
                var vta = (vt / Math.max(1, visTags.length)) * Math.PI * 2;
                visTags[vt].x = Math.cos(vta) * rf2;
                visTags[vt].y = Math.sin(vta) * rf2;
                visTags[vt].orbitR = rf2; visTags[vt].orbitAngle = vta; visTags[vt].ringIdx = 2;
                visTags[vt].birthT = 0.52; visTags[vt].parentBirthT = 0.22;
            }
        }
    } else if (m === "metro") {
        if (rootNode) rootNode.visible = false;
        var yStep = Math.round(108 * Math.max(0.75, Math.min(1.5, distK)));
        var xStart = 96;
        var stStep = Math.round(145 * Math.max(0.65, Math.min(1.8, distK)));

        for (var ms = 0; ms < subjects.length; ms++) {
            var mSub = subjects[ms];
            var lineY = 96 + ms * yStep;
            mSub.x = xStart;
            mSub.y = lineY;

            var mNotes = (notesBySubj[mSub.subject] || []).slice();
            mNotes.sort(function (a, b) { return a.date < b.date ? -1 : (a.date > b.date ? 1 : 0); });
            var maxX = xStart + stStep;
            for (var mn = 0; mn < mNotes.length; mn++) {
                var stX = xStart + stStep + mn * stStep;
                mNotes[mn].x = stX;
                mNotes[mn].y = lineY;
                mNotes[mn].labelAbove = (mn % 2 === 0);
                maxX = stX;
            }
            var mEx = extrasBySubj[mSub.subject] || [];
            for (var mx = 0; mx < mEx.length; mx++) {
                mEx[mx].x = maxX + 90 + mx * 62;
                mEx[mx].y = lineY;
                mEx[mx].labelAbove = (mx % 2 === 1);
            }
            var lineEndX = maxX + (mEx.length > 0 ? 90 + (mEx.length - 1) * 62 : 48);
            var span = Math.max(1, lineEndX - xStart);
            mSub.laneStartX = xStart; mSub.laneEndX = lineEndX; mSub.stationFrac = 0.0;
            for (var mn2 = 0; mn2 < mNotes.length; mn2++) {
                mNotes[mn2].laneStartX = xStart;
                mNotes[mn2].laneEndX = lineEndX;
                mNotes[mn2].stationFrac = (mNotes[mn2].x - xStart) / span;
            }
            for (var mx2 = 0; mx2 < mEx.length; mx2++) {
                mEx[mx2].laneStartX = xStart;
                mEx[mx2].laneEndX = lineEndX;
                mEx[mx2].stationFrac = (mEx[mx2].x - xStart) / span;
            }
            lanes.push({ y: lineY, x1: xStart, x2: lineEndX, colorIdx: mSub.colorIdx, subject: mSub.subject });
        }

        for (var mt = 0; mt < tags.length; mt++) {
            var tagN = tags[mt];
            var tNb = maps.neighbors[tagN.id] || {};
            var sx = 0, sy = 0, sc = 0;
            for (var tId in tNb) {
                var peer = maps.byId[tId];
                if (peer && peer.visible) { sx += peer.x; sy += peer.y; sc++; }
            }
            if (sc > 0) {
                tagN.x = sx / sc;
                tagN.y = sy / sc + ((mt % 2 === 0) ? -24 : 24);
                tagN.isTransfer = tagN.crossSubject;
                tagN.stationFrac = 0.5;
            } else {
                tagN.visible = false;
            }
        }
    } else {
        // CONSTELLATION: circular seed or dense Big Bang cluster
        var cScale = bigBangSeed ? 0.14 : Math.max(0.65, Math.min(1.9, distK));
        if (rootNode) { rootNode.x = 0; rootNode.y = 0; rootNode.birthT = 0.0; }
        var scnt = Math.max(1, subjects.length);
        for (var cs = 0; cs < subjects.length; cs++) {
            var cAng = (cs / scnt) * Math.PI * 2 - Math.PI / 2;
            var csNode = subjects[cs];
            csNode.x = Math.cos(cAng) * 155 * cScale;
            csNode.y = Math.sin(cAng) * 155 * cScale;
            csNode.birthT = 0.05;
            var cNotes = notesBySubj[csNode.subject] || [];
            for (var cn = 0; cn < cNotes.length; cn++) {
                var na = cAng + ((cn - (cNotes.length - 1) / 2) * 0.28);
                var nr = (240 + (cn % 3) * 48) * cScale;
                cNotes[cn].x = Math.cos(na) * nr;
                cNotes[cn].y = Math.sin(na) * nr;
                timelineEvents.push({ t: 0, x: cNotes[cn].x, y: cNotes[cn].y, date: cNotes[cn].date || "", label: cNotes[cn].label });
            }
            var cEx = extrasBySubj[csNode.subject] || [];
            for (var cx = 0; cx < cEx.length; cx++) {
                var xa = cAng + ((cx - (cEx.length - 1) / 2) * 0.22);
                cEx[cx].x = Math.cos(xa) * 365 * cScale;
                cEx[cx].y = Math.sin(xa) * 365 * cScale;
            }
        }
        for (var ct = 0; ct < tags.length; ct++) {
            var ta = (ct / Math.max(1, tags.length)) * Math.PI * 2;
            tags[ct].x = Math.cos(ta) * 310 * cScale;
            tags[ct].y = Math.sin(ta) * 310 * cScale;
        }
        timelineEvents.sort(function (a, b) { return a.date < b.date ? -1 : (a.date > b.date ? 1 : 0); });
        for (var teIdx = 0; teIdx < timelineEvents.length; teIdx++) {
            timelineEvents[teIdx].t = 0.05 + (teIdx / Math.max(1, timelineEvents.length)) * 0.85;
        }
    }

    return {
        mode: m,
        nodes: nodes,
        edges: edges,
        byId: maps.byId,
        neighbors: maps.neighbors,
        parentById: maps.parentById,
        lanes: lanes,
        timelineEvents: timelineEvents,
        centerId: centerId,
        bounds: _calcBounds(nodes)
    };
}

function calcBounds(nodes) {
    return _calcBounds(nodes);
}

function stepConstellation(layout, alpha, rawSettings) {
    if (!layout || !Array.isArray(layout.nodes)) return { layout: layout, avgSpeed: 0 };
    var cfg = mergeSettings(rawSettings);
    var nodes = layout.nodes;
    var edges = layout.edges;
    var byId = layout.byId;
    var a = Math.max(0.005, Number(alpha || 0.3));
    var n = nodes.length;

    var centerF = Math.max(0.0, Math.min(1.0, Number(cfg.centerForce || 0.45))) * 0.045;
    var repelK = Math.max(1.0, Math.min(25.0, Number(cfg.repelForce || 11.0))) * 320.0;
    var linkK = Math.max(0.05, Math.min(1.0, Number(cfg.linkForce || 0.50))) * 0.10;
    var targetDist = Math.max(60.0, Math.min(500.0, Number(cfg.linkDistance || 160.0)));
    var damping = 0.80;

    // Pairwise repulsion + soft collision separation
    for (var i = 0; i < n; i++) {
        var ni = nodes[i];
        if (!ni.visible) continue;
        for (var j = i + 1; j < n; j++) {
            var nj = nodes[j];
            if (!nj.visible) continue;
            var dx = ni.x - nj.x;
            var dy = ni.y - nj.y;
            var distSq = dx * dx + dy * dy + 16;
            if (distSq > 360000) continue;
            var dist = Math.sqrt(distSq);
            var force = (repelK / distSq) * a;
            var minDist = ni.r + nj.r + 14;
            if (dist < minDist) {
                force += (minDist - dist) * 0.25 * a;
            }
            var fx = (dx / dist) * force;
            var fy = (dy / dist) * force;
            if (!ni.pinned) { ni.vx += fx; ni.vy += fy; }
            if (!nj.pinned) { nj.vx -= fx; nj.vy -= fy; }
        }
    }

    // Spring attraction along edges
    for (var e = 0; e < edges.length; e++) {
        var ed = edges[e];
        var u = byId[ed.source];
        var v = byId[ed.target];
        if (!u || !v || !u.visible || !v.visible) continue;
        var ex = v.x - u.x;
        var ey = v.y - u.y;
        var edist = Math.sqrt(ex * ex + ey * ey) + 0.01;
        var ideal = ed.kind === "hierarchy" ? (targetDist * 0.72) : (ed.kind === "wikilink" ? (targetDist * 0.90) : (targetDist * 1.05));
        var k = ed.kind === "wikilink" ? (linkK * 1.2) : (ed.kind === "shared_tag" ? (linkK * 0.65) : linkK);
        var pull = (edist - ideal) * k * a;
        var sx = (ex / edist) * pull;
        var sy = (ey / edist) * pull;
        if (!u.pinned) { u.vx += sx; u.vy += sy; }
        if (!v.pinned) { v.vx -= sx; v.vy -= sy; }
    }

    // Center attraction + velocity integration
    var speedSum = 0;
    var activeCount = 0;
    for (var kIdx = 0; kIdx < n; kIdx++) {
        var nd = nodes[kIdx];
        if (!nd.visible) continue;
        if (nd.pinned) {
            nd.vx = 0;
            nd.vy = 0;
            continue;
        }
        var cMul = nd.type === "root" ? (centerF * 3.0) : centerF;
        nd.vx -= nd.x * cMul * a;
        nd.vy -= nd.y * cMul * a;
        nd.vx *= damping;
        nd.vy *= damping;
        var vmax = 22;
        if (nd.vx > vmax) nd.vx = vmax;
        if (nd.vx < -vmax) nd.vx = -vmax;
        if (nd.vy > vmax) nd.vy = vmax;
        if (nd.vy < -vmax) nd.vy = -vmax;
        nd.x += nd.vx;
        nd.y += nd.vy;
        speedSum += Math.sqrt(nd.vx * nd.vx + nd.vy * nd.vy);
        activeCount++;
    }

    return { layout: layout, avgSpeed: activeCount > 0 ? (speedSum / activeCount) : 0 };
}
