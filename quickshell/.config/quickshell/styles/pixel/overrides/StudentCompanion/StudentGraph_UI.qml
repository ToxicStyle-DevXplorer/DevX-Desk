pragma ComponentBehavior: Bound

// =========================================================================
// [UI] STUDENT COMPANION — CH.03 Interactive Obsidian Knowledge Graph
// 5 unique mode animations (GIT GRAPH, SKILL TREE, RADIAL, METRO MAP,
// CONSTELLATION), direct Obsidian click navigation with ripple feedback,
// smooth morph transitions, live physics node dragging, and lazy collapsible
// Obsidian-style Settings Drawer (Filters / Display / Forces).
// Zero idle CPU: VSync FrameAnimation auto-stops when animations/physics settle.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../../../services"
import "../../../../components/Settings"
import "StudentGraphLayout.js" as GraphLayout

ColumnLayout {
    id: gr

    required property var ui
    signal openNoteRequested(string subject, string absPath)
    signal openFlashcardsRequested(string subject)
    signal openTabRequested(int tabIdx)

    property string radialCenterId: "root"
    property string hoveredNodeId: ""
    property string selectedNodeId: ""
    property string filterSubject: ""
    property string searchQuery: ""

    property real zoom: 1.0
    property real panX: 0.0
    property real panY: 0.0

    property var layoutModel: null
    property var prevPos: ({})
    property bool settingsOpen: false
    property bool secFiltersOpen: false
    property bool secDisplayOpen: true
    property bool secForcesOpen: true

    // Unified bounded animation channels (ZERO idle CPU!)
    property real revealProg: 1.0
    property real morphProg: 1.0
    property bool timelapseActive: false
    property real physAlpha: 0.0
    property int physStep: 0
    property bool draggingNode: false
    property string draggedNodeId: ""
    property real focusBlend: 0.0
    property real rippleProg: 1.0
    property real rippleX: 0.0
    property real rippleY: 0.0
    property real rippleBaseR: 10.0
    property color rippleColor: ui.accent

    property string toastMsg: ""

    readonly property var gs: StudentService.graphSettings || GraphLayout.defaultSettings()
    readonly property string activeMode: StudentService.graphMode || "git"
    readonly property string activeModeLabel: GraphLayout.modeLabel(gr.activeMode)
    readonly property bool noMotion: Boolean(gr.ui.reduceMotion || gr.ui.perfMode || StudentService.fxOverrideOff)
    readonly property real speedMul: Math.max(0.5, Math.min(2.0, Number(gr.gs.animSpeedMul || 1.0)))

    readonly property bool hasVaultNotes: {
        const nodes = (StudentService.graphData && StudentService.graphData.nodes) ? StudentService.graphData.nodes : [];
        for (let i = 0; i < nodes.length; i++) {
            if (nodes[i] && nodes[i].type === "note") return true;
        }
        return false;
    }

    readonly property var selectedNode: {
        if (!gr.selectedNodeId || !gr.layoutModel || !gr.layoutModel.byId) return null;
        return gr.layoutModel.byId[gr.selectedNodeId] || null;
    }

    readonly property var subjectList: {
        const arr = (StudentService.graphData && Array.isArray(StudentService.graphData.subjects))
                    ? StudentService.graphData.subjects : [];
        return arr;
    }

    readonly property string timelapseDateText: {
        if (!gr.timelapseActive || !gr.layoutModel || !Array.isArray(gr.layoutModel.timelineEvents)) return "";
        const ev = gr.layoutModel.timelineEvents;
        if (ev.length === 0) return "";
        let last = ev[0];
        for (let i = 0; i < ev.length; i++) {
            if (ev[i].t <= gr.revealProg) last = ev[i];
            else break;
        }
        return last && last.date ? last.date : "";
    }

    readonly property var studyStatusItems: [
        { value: "all",    label: "Все" },
        { value: "review", label: "Повторить" },
        { value: "known",  label: "Изучено" }
    ]

    readonly property var clickActionItems: [
        { value: "obsidian",  label: "Obsidian" },
        { value: "editor",    label: "Редактор" },
        { value: "inspector", label: "Инспектор" }
    ]

    spacing: 10

    // --- Helpers ---
    function _clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
    function _outBack(t) {
        const c1 = 1.70158;
        const c3 = c1 + 1;
        const u = _clamp(t, 0, 1) - 1;
        return 1 + c3 * u * u * u + c1 * u * u;
    }
    function _outQuint(t) {
        const u = 1 - _clamp(t, 0, 1);
        return 1 - u * u * u * u * u;
    }

    function showToast(msg) {
        gr.toastMsg = msg;
        toastTimer.restart();
    }

    function _capturePositions() {
        const map = ({});
        if (gr.layoutModel && Array.isArray(gr.layoutModel.nodes)) {
            for (let i = 0; i < gr.layoutModel.nodes.length; i++) {
                const n = gr.layoutModel.nodes[i];
                if (n && n.visible) map[n.id] = { x: n.x, y: n.y };
            }
        }
        return map;
    }

    function _ensureAnimTimer(): void {
        if (!animLoop.running) animLoop.running = true;
    }

    function wakePhysics(alphaVal) {
        if (gr.activeMode !== "constellation") return;
        if (gr.noMotion) {
            if (gr.layoutModel) {
                for (let i = 0; i < 45; i++) {
                    GraphLayout.stepConstellation(gr.layoutModel, 0.35 * (1 - i / 50), gr.gs);
                }
            }
            graphCanvas.requestPaint();
            return;
        }
        gr.physAlpha = Math.max(gr.physAlpha, alphaVal || 0.35);
        gr.physStep = 0;
        _ensureAnimTimer();
    }

    function startClickRipple(node) {
        if (!node || gr.noMotion) return;
        gr.rippleX = node.x;
        gr.rippleY = node.y;
        gr.rippleBaseR = Math.max(6, node.r);
        gr.rippleColor = gr.nodeColor(node);
        gr.rippleProg = 0.0;
        _ensureAnimTimer();
    }

    function cycleMode(delta) {
        const nextMode = GraphLayout.cycleMode(gr.activeMode, delta);
        if (nextMode !== "radial") gr.radialCenterId = "root";
        StudentService.setGraphMode(nextMode);
    }

    function recomputeLayout(autoFit, doMorph, bigBang) {
        const raw = StudentService.graphData || ({ nodes: [], edges: [], subjects: [] });
        const snap = doMorph ? _capturePositions() : ({});
        const useBigBang = Boolean(bigBang && gr.activeMode === "constellation" && !gr.noMotion);
        gr.layoutModel = GraphLayout.computeLayout(raw, gr.activeMode, gr.radialCenterId, gr.gs, useBigBang);

        if (gr.selectedNodeId && (!gr.layoutModel.byId || !gr.layoutModel.byId[gr.selectedNodeId])) {
            gr.selectedNodeId = "";
        }

        if (gr.noMotion) {
            gr.prevPos = ({});
            gr.morphProg = 1.0;
            gr.revealProg = 1.0;
            gr.timelapseActive = false;
            gr.physAlpha = 0.0;
            if (gr.activeMode === "constellation" && gr.layoutModel.nodes.length > 1) {
                for (let s = 0; s < 65; s++) {
                    GraphLayout.stepConstellation(gr.layoutModel, 0.7 * (1 - s / 70), gr.gs);
                }
            }
            if (autoFit) Qt.callLater(gr.fitToView);
            else graphCanvas.requestPaint();
            return;
        }

        if (doMorph && Object.keys(snap).length > 0 && !useBigBang) {
            gr.prevPos = snap;
            gr.morphProg = 0.0;
        } else {
            gr.prevPos = ({});
            gr.morphProg = 1.0;
        }

        gr.revealProg = 0.0;
        gr.timelapseActive = (gr.activeMode === "git" || gr.activeMode === "constellation") && Boolean(bigBang);
        if (gr.activeMode === "constellation" && gr.layoutModel.nodes.length > 1) {
            gr.physAlpha = useBigBang ? 1.0 : 0.65;
            gr.physStep = 0;
        } else {
            gr.physAlpha = 0.0;
            gr.physStep = 0;
        }

        if (autoFit) {
            Qt.callLater(gr.fitToView);
        }
        _ensureAnimTimer();
    }

    function playAnimation() {
        gr.recomputeLayout(true, false, true);
        gr.timelapseActive = (gr.activeMode === "git" || gr.activeMode === "constellation");
        if (!gr.noMotion) {
            gr.revealProg = 0.0;
            _ensureAnimTimer();
        }
    }

    function fitToView(): void {
        if (!gr.layoutModel || !Array.isArray(gr.layoutModel.nodes)) return;
        gr.layoutModel.bounds = GraphLayout.calcBounds(gr.layoutModel.nodes);
        const w = Math.max(100, graphCanvas.width);
        const h = Math.max(100, graphCanvas.height);
        const b = gr.layoutModel.bounds;
        const bw = Math.max(160, b.maxX - b.minX);
        const bh = Math.max(120, b.maxY - b.minY);
        const zFit = _clamp(Math.min((w - 92) / bw, (h - 92) / bh), 0.4, 1.65);
        gr.zoom = zFit;
        gr.panX = w * 0.5 - ((b.minX + b.maxX) * 0.5) * zFit;
        gr.panY = h * 0.5 - ((b.minY + b.maxY) * 0.5) * zFit;
        graphCanvas.requestPaint();
    }

    function resetView() {
        gr.filterSubject = "";
        gr.radialCenterId = "root";
        if (gr.activeMode === "radial") {
            gr.recomputeLayout(true, true, false);
        } else {
            gr.fitToView();
        }
    }

    function nodeColor(n) {
        if (!n) return String(gr.ui.cTextDim);
        if (n.type === "root") return String(gr.ui.accent);
        if (n.type === "tag") return n.crossSubject ? String(gr.ui.cText) : String(gr.ui.cTextDim);
        return String(gr.ui.subjectColor(n.colorIdx));
    }

    function _renderPos(n) {
        let rx = n.x;
        let ry = n.y;
        const mode = gr.layoutModel ? gr.layoutModel.mode : "git";
        if (gr.morphProg < 1.0 && gr.prevPos && gr.prevPos[n.id]) {
            const p = _outQuint(gr.morphProg);
            const pr = gr.prevPos[n.id];
            rx = pr.x + (n.x - pr.x) * p;
            ry = pr.y + (n.y - pr.y) * p;
        } else if (mode === "radial" && gr.revealProg < 1.0 && n.ringIdx > 0) {
            const rp = _outQuint(_clamp((gr.revealProg - n.parentBirthT) / Math.max(0.18, 1.0 - n.parentBirthT), 0, 1));
            const curR = n.orbitR * (0.15 + 0.85 * rp);
            const curA = n.orbitAngle - 0.35 * (1.0 - rp);
            rx = Math.cos(curA) * curR;
            ry = Math.sin(curA) * curR;
        }
        return { x: rx, y: ry };
    }

    function hitTestNode(mx, my) {
        if (!gr.layoutModel || !Array.isArray(gr.layoutModel.nodes)) return null;
        const wx = (mx - gr.panX) / gr.zoom;
        const wy = (my - gr.panY) / gr.zoom;
        const nodes = gr.layoutModel.nodes;
        let best = null;
        let bestDist = Infinity;
        for (let i = nodes.length - 1; i >= 0; i--) {
            const n = nodes[i];
            if (!n.visible) continue;
            const rp = gr._renderPos(n);
            const dx = wx - rp.x;
            const dy = wy - rp.y;
            const hitR = Math.max(13, n.r + 7) / Math.min(1.25, Math.max(0.55, gr.zoom));
            const d = Math.sqrt(dx * dx + dy * dy);
            if (d <= hitR && d < bestDist) {
                bestDist = d;
                best = n;
            }
        }
        return best;
    }

    function handleNodeClick(hit, btn, mods) {
        if (!hit) {
            gr.selectedNodeId = "";
            graphCanvas.requestPaint();
            return;
        }
        gr.startClickRipple(hit);
        gr.selectedNodeId = hit.id;

        // Shift + LMB on subject in RADIAL morphs it to center
        if ((mods & Qt.ShiftModifier) && gr.activeMode === "radial" && (hit.type === "subject" || hit.type === "root")) {
            gr.radialCenterId = hit.id;
            gr.recomputeLayout(true, true, false);
            return;
        }

        // RMB or Ctrl + LMB on note -> built-in editor
        if ((btn === Qt.RightButton || (mods & Qt.ControlModifier)) && hit.type === "note" && hit.path !== "") {
            gr.openNoteRequested(hit.subject, hit.path);
            return;
        }

        const action = String(gr.gs.clickAction || "obsidian");
        if (action === "editor") {
            if (hit.type === "note" && hit.path !== "") {
                gr.openNoteRequested(hit.subject, hit.path);
            }
        } else if (action === "obsidian") {
            if (hit.type === "note" && hit.path !== "") {
                StudentService.openInObsidian(hit.path);
                gr.showToast("Открыто в Obsidian: " + hit.label);
            } else if (hit.type === "subject") {
                if (hit.indexPath && hit.indexPath !== "") {
                    StudentService.openInObsidian(hit.indexPath);
                    gr.showToast("Открыто оглавление: " + hit.label);
                } else {
                    gr.filterSubject = (gr.filterSubject === hit.subject) ? "" : hit.subject;
                }
            } else if (hit.type === "lab" || hit.type === "hw") {
                if (hit.sourcePath && hit.sourcePath !== "") {
                    StudentService.openInObsidian(hit.sourcePath);
                    gr.showToast("Открыто в Obsidian: " + hit.label);
                } else {
                    gr.openTabRequested(hit.type === "lab" ? 6 : 4);
                }
            }
        }
        graphCanvas.requestPaint();
    }

    function applySetting(patch, relayout, wakePhys) {
        StudentService.updateGraphSettings(patch);
        if (relayout) {
            gr.recomputeLayout(false, false, false);
        } else if (wakePhys && gr.activeMode === "constellation") {
            gr.wakePhysics(0.35);
        } else {
            graphCanvas.requestPaint();
        }
    }

    function handleKey(event) {
        if (searchField.activeFocus) return false;
        if (event.key === Qt.Key_Escape) {
            if (gr.selectedNodeId !== "") {
                gr.selectedNodeId = "";
                graphCanvas.requestPaint();
                return true;
            }
            if (gr.settingsOpen) {
                gr.settingsOpen = false;
                return true;
            }
            return false;
        }
        if (event.key === Qt.Key_BracketLeft || event.key === Qt.Key_Left) {
            gr.cycleMode(-1);
            return true;
        }
        if (event.key === Qt.Key_BracketRight || event.key === Qt.Key_Right) {
            gr.cycleMode(1);
            return true;
        }
        return false;
    }

    onActiveModeChanged: {
        if (gr.visible) gr.recomputeLayout(true, true, false);
    }

    onVisibleChanged: {
        if (gr.visible) {
            if (!gr.layoutModel) gr.recomputeLayout(true, false, true);
            else gr.playAnimation();
        } else {
            animLoop.running = false;
        }
    }

    Component.onDestruction: {
        animLoop.running = false;
        toastTimer.stop();
    }

    Component.onCompleted: {
        if (StudentService.graphData && StudentService.graphData.nodes && StudentService.graphData.nodes.length > 0) {
            gr.recomputeLayout(true, false, false);
        }
    }

    Connections {
        target: StudentService
        function onGraphDataChanged() {
            gr.recomputeLayout(true, true, false);
        }
    }

    Timer { id: toastTimer; interval: 2600; onTriggered: gr.toastMsg = "" }

    // SINGLE Unified Bounded VSync FrameAnimation (auto-stops when all channels finish!)
    FrameAnimation {
        id: animLoop
        running: false
        onTriggered: {
            let needMore = false;
            const rawDt = Math.min(0.05, frameTime > 0 ? frameTime : 0.016);
            const dt = rawDt * gr.speedMul;

            // 1. Mode morph (~420ms)
            if (gr.morphProg < 1.0) {
                gr.morphProg = Math.min(1.0, gr.morphProg + dt / 0.42);
                needMore = true;
            }

            // 2. Mode unique reveal (~1.05s, or ~2.1s in Timelapse)
            if (gr.revealProg < 1.0) {
                const durSec = gr.timelapseActive ? 2.1 : 1.05;
                gr.revealProg = Math.min(1.0, gr.revealProg + dt / durSec);
                needMore = true;
                if (gr.revealProg >= 1.0) gr.timelapseActive = false;
            }

            // 3. Click ripple (240ms)
            if (gr.rippleProg < 1.0) {
                gr.rippleProg = Math.min(1.0, gr.rippleProg + rawDt / 0.24);
                needMore = true;
            }

            // 4. Smooth hover focus blend (140ms)
            const targetFocus = (gr.hoveredNodeId !== "" || gr.selectedNodeId !== "") ? 1.0 : 0.0;
            if (Math.abs(gr.focusBlend - targetFocus) > 0.02) {
                const stepF = rawDt / 0.14;
                gr.focusBlend = targetFocus > gr.focusBlend
                                ? Math.min(1.0, gr.focusBlend + stepF)
                                : Math.max(0.0, gr.focusBlend - stepF);
                needMore = true;
            } else {
                gr.focusBlend = targetFocus;
            }

            // 5. Constellation force-directed physics
            if (gr.activeMode === "constellation" && gr.layoutModel && (gr.physAlpha >= 0.008 || gr.draggingNode)) {
                const res = GraphLayout.stepConstellation(gr.layoutModel, Math.max(0.08, gr.physAlpha), gr.gs);
                gr.physAlpha *= gr.draggingNode ? 0.99 : 0.965;
                gr.physStep += 1;
                if (gr.draggingNode || (gr.physAlpha >= 0.008 && res.avgSpeed >= 0.12 && gr.physStep < 320)) {
                    needMore = true;
                } else {
                    gr.physAlpha = 0.0;
                    gr.layoutModel.bounds = GraphLayout.calcBounds(gr.layoutModel.nodes);
                }
            }

            graphCanvas.requestPaint();
            if (!needMore) {
                running = false;
            }
        }
    }

    // =========================================================================
    // TOP TOOLBAR
    // =========================================================================
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: barRow.implicitHeight + 18
        radius: gr.ui.isManga ? gr.ui.r(18) : (gr.ui.isTui ? gr.ui.r(10) : gr.ui.r(22))
        color: gr.ui.cardColor
        border.width: 1
        border.color: gr.ui.isTui ? Qt.alpha(gr.ui.cText, 0.16) : (gr.ui.isManga ? gr.ui.inkBorder : gr.ui.glass(gr.ui.cText, 0.08))

        RowLayout {
            id: barRow
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: 9
            anchors.bottomMargin: 9
            spacing: 8

            Text {
                text: "── KNOWLEDGE GRAPH ──"
                color: gr.ui.cTextDim
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1.2
            }

            SettingsKit_UI.SField {
                id: searchField
                ui: gr.ui
                Layout.fillWidth: false
                Layout.preferredWidth: 195
                implicitHeight: 30
                placeholder: "Поиск узла..."
                onTextChanged: {
                    gr.searchQuery = text.trim().toLowerCase();
                    graphCanvas.requestPaint();
                }
            }

            StudentIosButton_UX {
                ui: gr.ui
                primary: false
                implicitHeight: 30
                icon: "\uf021"
                text: StudentService.graphLoading ? "Сканирую…" : "Обновить"
                enabled: !StudentService.graphLoading
                onClicked: StudentService.refreshGraphData()
            }

            StudentIosButton_UX {
                ui: gr.ui
                primary: false
                implicitHeight: 30
                icon: "\uf0e2"
                text: "Сбросить вид"
                onClicked: gr.resetView()
            }

            StudentIosButton_UX {
                visible: gr.activeMode === "radial" && gr.radialCenterId !== "root"
                ui: gr.ui
                primary: true
                implicitHeight: 30
                text: "К корню"
                onClicked: {
                    gr.radialCenterId = "root";
                    gr.recomputeLayout(true, true, false);
                }
            }

            Item { Layout.fillWidth: true }

            // Exact `[ < ]  MODE  [ > ]` cyclic switcher
            RowLayout {
                spacing: 6

                Rectangle {
                    id: prevModeBtn
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: Math.max(4, gr.ui.r(6))
                    color: prevModeM.pressed
                           ? Qt.alpha(gr.ui.accent, 0.22)
                           : (prevModeM.containsMouse ? Qt.alpha(gr.ui.cText, 0.12) : Qt.alpha(gr.ui.cText, 0.05))
                    border.width: 1
                    border.color: prevModeM.containsMouse ? Qt.alpha(gr.ui.accent, 0.55) : Qt.alpha(gr.ui.cText, 0.20)
                    scale: prevModeM.pressed ? 0.90 : 1.0
                    Behavior on scale {
                        enabled: !gr.ui.reduceMotion
                        NumberAnimation { duration: 100; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: "<"
                        color: gr.ui.cText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        font.bold: true
                    }
                    MouseArea {
                        id: prevModeM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: gr.cycleMode(-1)
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 28
                    implicitHeight: 28
                    Layout.minimumWidth: 132
                    radius: Math.max(4, gr.ui.r(6))
                    color: modePillM.containsMouse ? Qt.alpha(gr.ui.cText, 0.08) : Qt.alpha(gr.ui.cText, 0.04)
                    border.width: 1
                    border.color: modePillM.containsMouse ? Qt.alpha(gr.ui.accent, 0.45) : Qt.alpha(gr.ui.cText, 0.14)
                    Text {
                        anchors.centerIn: parent
                        text: gr.activeModeLabel
                        color: gr.ui.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.0
                        horizontalAlignment: Text.AlignHCenter
                    }
                    MouseArea {
                        id: modePillM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: gr.cycleMode(1)
                    }
                }

                Rectangle {
                    id: nextModeBtn
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: Math.max(4, gr.ui.r(6))
                    color: nextModeM.pressed
                           ? Qt.alpha(gr.ui.accent, 0.22)
                           : (nextModeM.containsMouse ? Qt.alpha(gr.ui.cText, 0.12) : Qt.alpha(gr.ui.cText, 0.05))
                    border.width: 1
                    border.color: nextModeM.containsMouse ? Qt.alpha(gr.ui.accent, 0.55) : Qt.alpha(gr.ui.cText, 0.20)
                    scale: nextModeM.pressed ? 0.90 : 1.0
                    Behavior on scale {
                        enabled: !gr.ui.reduceMotion
                        NumberAnimation { duration: 100; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: ">"
                        color: gr.ui.cText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12
                        font.bold: true
                    }
                    MouseArea {
                        id: nextModeM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: gr.cycleMode(1)
                    }
                }
            }

            // Gear Button -> Toggle Right Settings Drawer
            Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                implicitWidth: 28
                implicitHeight: 28
                radius: Math.max(4, gr.ui.r(6))
                color: gr.settingsOpen
                       ? Qt.alpha(gr.ui.accent, 0.24)
                       : (gearM.containsMouse ? Qt.alpha(gr.ui.cText, 0.12) : Qt.alpha(gr.ui.cText, 0.05))
                border.width: 1
                border.color: gr.settingsOpen ? gr.ui.accent : Qt.alpha(gr.ui.cText, 0.20)
                scale: gearM.pressed ? 0.90 : 1.0
                Behavior on scale {
                    enabled: !gr.ui.reduceMotion
                    NumberAnimation { duration: 100; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                }
                Text {
                    anchors.centerIn: parent
                    text: "\uf013"
                    color: gr.settingsOpen ? gr.ui.accent : gr.ui.cText
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                }
                MouseArea {
                    id: gearM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: gr.settingsOpen = !gr.settingsOpen
                }
            }
        }
    }

    // =========================================================================
    // MAIN BODY: CANVAS STAGE + COLLAPSIBLE RIGHT SETTINGS DRAWER (290px)
    // =========================================================================
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 10

        // --- CANVAS STAGE ---
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: gr.ui.isManga ? gr.ui.r(20) : (gr.ui.isTui ? gr.ui.r(10) : gr.ui.r(26))
            color: gr.ui.isTui ? gr.ui.cBg : gr.ui.cardColor
            border.width: 1
            border.color: gr.ui.isTui ? Qt.alpha(gr.ui.cText, 0.18) : (gr.ui.isManga ? gr.ui.inkBorder : gr.ui.glass(gr.ui.cText, 0.08))
            clip: true

            Rectangle {
                visible: gr.ui.isTui || gr.activeMode === "constellation"
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.topMargin: 8
                anchors.leftMargin: 16
                z: 5
                height: 18
                width: frameCapTxt.implicitWidth + 12
                radius: 4
                color: gr.ui.isTui ? gr.ui.cBg : gr.ui.cardColor
                Text {
                    id: frameCapTxt
                    anchors.centerIn: parent
                    text: "── GRAPH // " + gr.activeModeLabel + " ──"
                    color: gr.ui.cTextDim
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.1
                }
            }

            // Toast notification pill (top-center)
            Rectangle {
                visible: gr.toastMsg !== ""
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: 12
                z: 10
                height: 26
                width: toastTxt.implicitWidth + 24
                radius: gr.ui.r(13)
                color: gr.ui.accent
                Text {
                    id: toastTxt
                    anchors.centerIn: parent
                    text: gr.toastMsg
                    color: gr.ui.onColor(gr.ui.accent)
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            // Static GPU-cached background dot grid (paints once on resize/theme change, 0 cost during pan/zoom/morph!)
            Loader {
                active: gr.visible && (gr.ui.isTui || gr.activeMode === "constellation")
                anchors.fill: parent
                sourceComponent: Canvas {
                    anchors.fill: parent
                    renderStrategy: Canvas.Cooperative
                    layer.enabled: true
                    readonly property color dotCol: Qt.alpha(gr.ui.cText, gr.ui.isDark ? 0.07 : 0.06)
                    onDotColChanged: requestPaint()
                    onWidthChanged: if (width > 0 && height > 0) requestPaint()
                    onHeightChanged: if (width > 0 && height > 0) requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        if (width <= 0 || height <= 0) return;
                        ctx.fillStyle = dotCol;
                        for (let gx = 16; gx < width; gx += 32) {
                            for (let gy = 16; gy < height; gy += 32) {
                                ctx.fillRect(gx, gy, 1.5, 1.5);
                            }
                        }
                    }
                }
            }

            // Optimized Graph Canvas (0% idle CPU, hoisted palette strings)
            Canvas {
                id: graphCanvas
                anchors.fill: parent
                renderTarget: Canvas.FramebufferObject
                renderStrategy: Canvas.Cooperative

                onWidthChanged: if (gr.visible && gr.layoutModel) Qt.callLater(gr.fitToView)
                onHeightChanged: if (gr.visible && gr.layoutModel) Qt.callLater(gr.fitToView)

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const W = width;
                    const H = height;
                    if (W <= 0 || H <= 0) return;

                    const lm = gr.layoutModel;
                    if (!lm || !Array.isArray(lm.nodes) || lm.nodes.length === 0) return;

                    // Hoist all theme & palette color strings once per frame (0 String()/Qt.alpha() in loops!)
                    const colText = String(gr.ui.cText);
                    const colTextDim = String(gr.ui.cTextDim);
                    const colBg = String(gr.ui.cBg);
                    const colAccent = String(gr.ui.accent);
                    const colSuccess = String(gr.ui.cSuccess);
                    const colWarning = String(gr.ui.cWarning);
                    const rawPal = gr.ui.isDark ? gr.ui.tuiPaletteDark : gr.ui.tuiPaletteLight;
                    const palLen = rawPal.length;
                    function fastSubjCol(idx) {
                        return rawPal[Math.abs(Math.floor(idx || 0)) % palLen];
                    }
                    function fastNodeCol(n) {
                        if (n.type === "root") return colAccent;
                        if (n.type === "tag") return n.crossSubject ? colText : colTextDim;
                        return fastSubjCol(n.colorIdx);
                    }

                    const nodes = lm.nodes;
                    const edges = lm.edges;
                    const byId = lm.byId;
                    const nbMap = lm.neighbors;
                    const mode = lm.mode;
                    const cfg = gr.gs;
                    const showArrows = Boolean(cfg.showArrows);
                    const lineWBase = Math.max(0.5, Math.min(3.5, Number(cfg.lineThickness || 1.3)));
                    const fadeThrZoom = Math.pow(2.0, -Number(cfg.textFadeThreshold !== undefined ? cfg.textFadeThreshold : -0.40) * 0.42);
                    const baseTextAlpha = gr._clamp((gr.zoom - fadeThrZoom * 0.65) * 2.5, 0.0, 1.0);

                    const focusId = gr.hoveredNodeId || gr.selectedNodeId;
                    const focusNbs = focusId ? (nbMap[focusId] || ({})) : ({});
                    const chain = (mode === "skill" && focusId !== "") ? GraphLayout.ancestorChain(lm, focusId) : ({ nodes: ({}), edges: ({}) });
                    const fSubj = gr.filterSubject;
                    const q = gr.searchQuery;
                    const t = gr.revealProg;
                    const fb = gr.focusBlend;

                    function isNodeLit(n) {
                        if (fSubj !== "" && n.type !== "root" && n.subject !== fSubj) {
                            if (n.type === "tag") {
                                const tnb = nbMap[n.id] || ({});
                                let ok = false;
                                for (const pid in tnb) {
                                    if (byId[pid] && byId[pid].visible && byId[pid].subject === fSubj) { ok = true; break; }
                                }
                                if (!ok) return false;
                            } else {
                                return false;
                            }
                        }
                        if (focusId !== "" && n.id !== focusId && !focusNbs[n.id] && !chain.nodes[n.id]) return false;
                        return true;
                    }

                    function isSearchMatch(n) {
                        if (q === "") return false;
                        return n._searchHay ? (n._searchHay.indexOf(q) !== -1) : false;
                    }

                    function drawArrowHead(x1, y1, x2, y2, targetR, col, alphaVal) {
                        const dx = x2 - x1;
                        const dy = y2 - y1;
                        const len = Math.sqrt(dx * dx + dy * dy);
                        if (len < targetR + 8) return;
                        const ux = dx / len;
                        const uy = dy / len;
                        const tipX = x2 - ux * (targetR + 3);
                        const tipY = y2 - uy * (targetR + 3);
                        const aLen = Math.max(6, lineWBase * 4.5);
                        const aWid = Math.max(3.5, lineWBase * 2.3);
                        ctx.save();
                        ctx.globalAlpha = alphaVal;
                        ctx.fillStyle = col;
                        ctx.beginPath();
                        ctx.moveTo(tipX, tipY);
                        ctx.lineTo(tipX - ux * aLen - uy * aWid, tipY - uy * aLen + ux * aWid);
                        ctx.lineTo(tipX - ux * aLen + uy * aWid, tipY - uy * aLen - ux * aWid);
                        ctx.closePath();
                        ctx.fill();
                        ctx.restore();
                    }

                    function drawBezierPoint(x0, y0, cx1, cy1, cx2, cy2, x3, y3, u) {
                        const m = 1 - u;
                        return {
                            x: m*m*m*x0 + 3*m*m*u*cx1 + 3*m*u*u*cx2 + u*u*u*x3,
                            y: m*m*m*y0 + 3*m*m*u*cy1 + 3*m*u*u*cy2 + u*u*u*y3
                        };
                    }

                    ctx.save();
                    ctx.translate(gr.panX, gr.panY);
                    ctx.scale(gr.zoom, gr.zoom);

                    // --- Mode 3: RADIAL sweeping orbit rings ---
                    if (mode === "radial") {
                        ctx.strokeStyle = Qt.alpha(gr.ui.cText, 0.10);
                        ctx.lineWidth = Math.max(0.8, 1.0 / gr.zoom);
                        ctx.setLineDash([4, 6]);
                        const distK = gr._clamp(Number(cfg.linkDistance || 160) / 160.0, 0.6, 1.85);
                        const rings = lm.centerId === "root"
                                      ? [Math.round(170 * distK), Math.round(330 * distK), Math.round(455 * distK)]
                                      : [Math.round(185 * distK), Math.round(340 * distK)];
                        const sweep = Math.PI * 2 * gr._outQuint(t);
                        for (let ri = 0; ri < rings.length; ri++) {
                            ctx.beginPath();
                            ctx.arc(0, 0, rings[ri], -Math.PI / 2, -Math.PI / 2 + sweep);
                            ctx.stroke();
                        }
                        ctx.setLineDash([]);
                    }

                    // --- Mode 1: GIT GRAPH progressive trunk & branches + HEAD ---
                    if (mode === "git") {
                        const rootN = byId["root"];
                        if (rootN && lm.lanes.length > 0) {
                            const lastLane = lm.lanes[lm.lanes.length - 1];
                            const trunkLen = lastLane.endY - rootN.y;
                            const trProg = gr._clamp(t * 1.15, 0, 1);
                            ctx.strokeStyle = Qt.alpha(gr.ui.cTextDim, 0.45);
                            ctx.lineWidth = lineWBase * 1.65;
                            ctx.beginPath();
                            ctx.moveTo(rootN.x, rootN.y);
                            ctx.lineTo(rootN.x, rootN.y + trunkLen * trProg);
                            ctx.stroke();
                        }
                        for (let li = 0; li < lm.lanes.length; li++) {
                            const ln = lm.lanes[li];
                            const segP = gr._clamp((t - ln.birthT) / Math.max(0.08, ln.endT - ln.birthT + 0.08), 0, 1);
                            if (segP <= 0.001) continue;
                            const lCol = String(gr.ui.subjectColor(ln.colorIdx));
                            const dimmed = (fSubj !== "" && ln.subject !== fSubj);
                            ctx.globalAlpha = dimmed ? 0.20 : 0.92;
                            ctx.strokeStyle = lCol;
                            ctx.lineWidth = lineWBase * 1.8;
                            const forkY = Math.max(64, ln.startY - 32);
                            ctx.beginPath();
                            ctx.moveTo(76, forkY);
                            if (segP < 0.25) {
                                const k = segP / 0.25;
                                ctx.lineTo(76 + (ln.x - 76) * k, forkY + (ln.startY - forkY) * k);
                            } else {
                                const k2 = (segP - 0.25) / 0.75;
                                ctx.lineTo(ln.x, ln.startY);
                                ctx.lineTo(ln.x, ln.startY + (ln.endY - ln.startY) * k2);
                            }
                            ctx.stroke();
                        }
                        ctx.globalAlpha = 1.0;
                    }

                    // --- Mode 4: METRO MAP line laying & express train pulse ---
                    if (mode === "metro") {
                        const lineLayP = gr._clamp(t / 0.72, 0, 1);
                        const trainP = (t >= 0.70 && t < 0.99) ? ((t - 0.70) / 0.29) : -1;
                        for (let mi = 0; mi < lm.lanes.length; mi++) {
                            const ml = lm.lanes[mi];
                            const mCol = String(gr.ui.subjectColor(ml.colorIdx));
                            const dimmedM = (fSubj !== "" && ml.subject !== fSubj);
                            const endX = ml.x1 + (ml.x2 - ml.x1) * gr._outQuint(lineLayP);
                            ctx.globalAlpha = dimmedM ? 0.20 : 0.90;
                            ctx.strokeStyle = mCol;
                            ctx.lineWidth = Math.max(3.2, lineWBase * 3.4);
                            ctx.lineCap = "round";
                            ctx.beginPath();
                            ctx.moveTo(ml.x1, ml.y);
                            ctx.lineTo(endX, ml.y);
                            ctx.stroke();

                            if (trainP >= 0 && !dimmedM) {
                                const tx = ml.x1 + (ml.x2 - ml.x1) * trainP;
                                ctx.fillStyle = "#ffffff";
                                ctx.globalAlpha = 0.95;
                                ctx.beginPath();
                                ctx.arc(tx, ml.y, 4.5, 0, Math.PI * 2);
                                ctx.fill();
                                ctx.strokeStyle = mCol;
                                ctx.lineWidth = 2;
                                ctx.stroke();
                            }
                        }
                        ctx.globalAlpha = 1.0;
                    }

                    // --- Edges ---
                    for (let e = 0; e < edges.length; e++) {
                        const ed = edges[e];
                        const u = byId[ed.source];
                        const v = byId[ed.target];
                        if (!u || !v || !u.visible || !v.visible) continue;
                        if (mode === "git" && ed.kind === "hierarchy" && (v.type === "subject" || v.type === "note")) continue;
                        if (mode === "metro" && ed.kind === "hierarchy") continue;

                        const up = gr._renderPos(u);
                        const vp = gr._renderPos(v);
                        const inChain = Boolean(chain.edges[ed.source + "->" + ed.target]);
                        const directHit = (focusId === "" || ed.source === focusId || ed.target === focusId || inChain);
                        const subjOk = (fSubj === "" || u.subject === fSubj || v.subject === fSubj || u.type === "root");
                        const baseAlpha = ed.kind === "wikilink" ? 0.85 : 0.54;
                        const edgeAlpha = subjOk ? (directHit ? baseAlpha : (baseAlpha * (1 - fb) + 0.14 * fb)) : 0.12;

                        let col = colTextDim;
                        if (mode === "skill") {
                            col = (v.unlocked || inChain) ? fastNodeCol(v) : colTextDim;
                        } else if (ed.kind === "wikilink") {
                            col = colAccent;
                        } else if (ed.kind === "hierarchy") {
                            col = fastNodeCol(v);
                        }

                        let segProg = 1.0;
                        if ((mode === "skill" || mode === "git") && t < 1.0) {
                            segProg = gr._clamp((t - v.parentBirthT) / Math.max(0.10, v.birthT - v.parentBirthT + 0.08), 0, 1);
                            if (segProg <= 0.01) continue;
                        }

                        ctx.globalAlpha = edgeAlpha;
                        ctx.strokeStyle = col;
                        ctx.lineWidth = (ed.kind === "wikilink" || inChain || (mode === "skill" && v.unlocked))
                                        ? (lineWBase * 1.55) : lineWBase;
                        if (mode === "constellation" || ed.kind === "shared_tag" || (mode === "skill" && !v.unlocked && !inChain)) {
                            ctx.setLineDash([4, 4]);
                        } else {
                            ctx.setLineDash([]);
                        }

                        ctx.beginPath();
                        if (mode === "skill") {
                            const midX = (up.x + vp.x) * 0.5;
                            ctx.moveTo(up.x, up.y);
                            if (segProg < 1.0) {
                                const pt = drawBezierPoint(up.x, up.y, midX, up.y, midX, vp.y, vp.x, vp.y, segProg);
                                ctx.quadraticCurveTo(up.x + (midX - up.x) * segProg, up.y, pt.x, pt.y);
                            } else {
                                ctx.bezierCurveTo(midX, up.y, midX, vp.y, vp.x, vp.y);
                            }
                            ctx.stroke();

                            // Energy comet for unlocked nodes during reveal
                            if (v.unlocked && t < 0.98 && segProg > 0.02 && segProg < 1.0) {
                                const cpt = drawBezierPoint(up.x, up.y, midX, up.y, midX, vp.y, vp.x, vp.y, segProg);
                                ctx.setLineDash([]);
                                ctx.fillStyle = gr.nodeColor(v);
                                ctx.globalAlpha = 0.95;
                                ctx.beginPath();
                                ctx.arc(cpt.x, cpt.y, 4.0, 0, Math.PI * 2);
                                ctx.fill();
                            }
                            if (showArrows && segProg >= 0.98 && (ed.kind === "wikilink" || ed.kind === "hierarchy")) {
                                drawArrowHead(midX, vp.y, vp.x, vp.y, v.r, col, edgeAlpha);
                            }
                        } else if (mode === "git" && (v.type === "lab" || v.type === "hw")) {
                            ctx.moveTo(up.x, up.y);
                            ctx.lineTo(up.x, vp.y);
                            ctx.lineTo(vp.x, vp.y);
                            ctx.stroke();
                        } else {
                            ctx.moveTo(up.x, up.y);
                            ctx.lineTo(vp.x, vp.y);
                            ctx.stroke();
                            if (showArrows && (ed.kind === "wikilink" || ed.kind === "hierarchy")) {
                                drawArrowHead(up.x, up.y, vp.x, vp.y, v.r, col, edgeAlpha);
                            }
                        }
                    }
                    ctx.setLineDash([]);
                    ctx.globalAlpha = 1.0;

                    // --- Nodes ---
                    ctx.textBaseline = "middle";
                    for (let ni = 0; ni < nodes.length; ni++) {
                        const nd = nodes[ni];
                        if (!nd.visible) continue;

                        const rp = gr._renderPos(nd);
                        let popScale = 1.0;
                        let nodeAlphaMul = 1.0;
                        if (mode === "git" && t < 1.0) {
                            if (t < nd.birthT) continue;
                            const np = gr._clamp((t - nd.birthT) / 0.14, 0, 1);
                            popScale = gr._outBack(np);
                            // Sonar 1px ring at commit birth
                            if (np < 1.0) {
                                ctx.strokeStyle = gr.nodeColor(nd);
                                ctx.lineWidth = 1;
                                ctx.globalAlpha = (1 - np) * 0.7;
                                ctx.beginPath();
                                ctx.arc(rp.x, rp.y, nd.r * (1 + np * 2.2), 0, Math.PI * 2);
                                ctx.stroke();
                            }
                        } else if (mode === "skill" && t < 1.0) {
                            if (t < nd.birthT) continue;
                            popScale = gr._outBack(gr._clamp((t - nd.birthT) / 0.16, 0, 1));
                        } else if (mode === "metro" && t < 1.0 && nd.type !== "tag") {
                            const lineLayP2 = gr._clamp(t / 0.72, 0, 1);
                            if (lineLayP2 < nd.stationFrac) continue;
                            popScale = gr._outBack(gr._clamp((lineLayP2 - nd.stationFrac) / 0.12, 0, 1));
                        } else if (mode === "radial" && t < 1.0 && nd.ringIdx > 0) {
                            nodeAlphaMul = gr._clamp((t - nd.parentBirthT) / 0.25, 0, 1);
                        }

                        const lit = isNodeLit(nd);
                        const matched = isSearchMatch(nd);
                        const isFocused = (nd.id === gr.hoveredNodeId || nd.id === gr.selectedNodeId);
                        const nCol = fastNodeCol(nd);
                        const hoverMag = isFocused ? 1.25 : 1.0;
                        const drawR = Math.max(2, nd.r * popScale * hoverMag);

                        const targetNodeAlpha = (lit || matched) ? 1.0 : (1.0 - 0.80 * fb);
                        ctx.globalAlpha = targetNodeAlpha * nodeAlphaMul;

                        // Hover halo / search match ring
                        if (matched || isFocused) {
                            ctx.strokeStyle = matched ? colWarning : nCol;
                            ctx.lineWidth = matched ? 2.6 : 2.2;
                            ctx.globalAlpha = (matched ? 0.92 : 0.45) * nodeAlphaMul;
                            ctx.beginPath();
                            ctx.arc(rp.x, rp.y, drawR + 6, 0, Math.PI * 2);
                            ctx.stroke();
                            ctx.globalAlpha = targetNodeAlpha * nodeAlphaMul;
                        }

                        // Node body
                        if (mode === "metro" && nd.isTransfer) {
                            ctx.fillStyle = colBg;
                            ctx.strokeStyle = colText;
                            ctx.lineWidth = 2.6;
                            ctx.beginPath();
                            ctx.arc(rp.x, rp.y, drawR + 2, 0, Math.PI * 2);
                            ctx.fill();
                            ctx.stroke();
                            ctx.fillStyle = nCol;
                            ctx.beginPath();
                            ctx.arc(rp.x, rp.y, Math.max(3, drawR - 3), 0, Math.PI * 2);
                            ctx.fill();
                        } else if (mode === "skill" && !nd.unlocked && nd.type !== "subject") {
                            ctx.fillStyle = colBg;
                            ctx.strokeStyle = nCol;
                            ctx.lineWidth = 2;
                            ctx.beginPath();
                            ctx.arc(rp.x, rp.y, drawR, 0, Math.PI * 2);
                            ctx.fill();
                            ctx.globalAlpha = targetNodeAlpha * nodeAlphaMul * 0.55;
                            ctx.stroke();
                            ctx.globalAlpha = targetNodeAlpha * nodeAlphaMul;
                        } else {
                            ctx.fillStyle = nCol;
                            ctx.beginPath();
                            ctx.arc(rp.x, rp.y, drawR, 0, Math.PI * 2);
                            ctx.fill();
                            ctx.strokeStyle = colBg;
                            ctx.lineWidth = 1.8;
                            ctx.stroke();
                        }

                        // Progress arc directly around note circle
                        if (nd.type === "note" && nd.cardCount > 0 && nd.mastery > 0) {
                            ctx.strokeStyle = colSuccess;
                            ctx.lineWidth = 2.2;
                            ctx.beginPath();
                            ctx.arc(rp.x, rp.y, drawR + 2.8, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * nd.mastery);
                            ctx.stroke();
                        }

                        // Open HW indicator dot on rim
                        if (nd.type === "note" && nd.hasOpenHw) {
                            ctx.fillStyle = colWarning;
                            ctx.beginPath();
                            ctx.arc(rp.x + drawR * 0.78, rp.y - drawR * 0.78, 3.2, 0, Math.PI * 2);
                            ctx.fill();
                        }

                        // Label alpha with textFadeThreshold (always 1.0 on hover/neighbor/search!)
                        const forceLabel = isFocused || matched || (focusId !== "" && Boolean(focusNbs[nd.id]))
                                           || nd.type === "root" || nd.type === "subject";
                        const labelAlpha = forceLabel ? 1.0 : baseTextAlpha;
                        if (labelAlpha > 0.04) {
                            ctx.globalAlpha = targetNodeAlpha * nodeAlphaMul * labelAlpha;
                            const textCol = colText;
                            const dimCol = colTextDim;
                            ctx.font = (nd.type === "subject" || nd.type === "root")
                                       ? "bold 12px 'JetBrainsMono Nerd Font', monospace"
                                       : "11px 'JetBrainsMono Nerd Font', monospace";

                            if (mode === "git") {
                                const slideDx = (t < 1.0) ? (10 * (1 - gr._clamp((t - nd.birthT) / 0.14, 0, 1))) : 0;
                                const lx = nd.labelX + slideDx;
                                ctx.textAlign = "left";
                                ctx.fillStyle = (nd.type === "subject" || nd.type === "root") ? nCol : textCol;
                                const gitText = nd.type === "note"
                                                ? (nd.label + (nd.date ? "  " + nd.date : ""))
                                                : (nd.type === "lab" ? ("[LAB] " + nd.label) : (nd.type === "hw" ? ("[HW] " + nd.label) : nd.label));
                                ctx.fillText(gitText, lx, rp.y);
                                if (nd.type === "note" && (nd.tags.length > 0 || nd.hasOpenHw)) {
                                    let extraX = lx + ctx.measureText(gitText).width + 10;
                                    if (nd.hasOpenHw) {
                                        ctx.fillStyle = String(gr.ui.cWarning);
                                        ctx.fillText("● HW", extraX, rp.y);
                                        extraX += 42;
                                    }
                                    if (nd.tags.length > 0) {
                                        ctx.fillStyle = dimCol;
                                        ctx.fillText("#" + nd.tags.slice(0, 2).join(" #"), extraX, rp.y);
                                    }
                                }
                            } else if (mode === "metro") {
                                if (nd.type === "subject") {
                                    ctx.textAlign = "right";
                                    ctx.fillStyle = nCol;
                                    ctx.fillText(nd.label, rp.x - 16, rp.y);
                                } else {
                                    ctx.save();
                                    ctx.translate(rp.x, rp.y + (nd.labelAbove ? -16 : 16));
                                    ctx.rotate(nd.labelAbove ? -0.32 : 0.32);
                                    ctx.textAlign = "left";
                                    ctx.fillStyle = nd.isTransfer ? textCol : dimCol;
                                    ctx.fillText(nd.label.length > 22 ? (nd.label.slice(0, 20) + "…") : nd.label, 0, 0);
                                    ctx.restore();
                                }
                            } else if (mode === "skill") {
                                ctx.textAlign = nd.type === "subject" ? "right" : "left";
                                ctx.fillStyle = (nd.unlocked || chain.nodes[nd.id]) ? nCol : textCol;
                                const dxLbl = nd.type === "subject" ? -16 : (drawR + 8);
                                ctx.fillText(nd.label.length > 26 ? (nd.label.slice(0, 24) + "…") : nd.label, rp.x + dxLbl, rp.y);
                            } else {
                                ctx.textAlign = "center";
                                ctx.fillStyle = (nd.type === "subject" || nd.type === "root") ? nCol : textCol;
                                ctx.fillText(nd.label.length > 22 ? (nd.label.slice(0, 20) + "…") : nd.label, rp.x, rp.y + drawR + 12);
                            }
                        }
                    }

                    // --- Git Graph HEAD marker during Timelapse ---
                    if (mode === "git" && gr.timelapseActive && t < 0.99 && lm.timelineEvents.length > 0) {
                        let headEv = lm.timelineEvents[0];
                        for (let hi = 0; hi < lm.timelineEvents.length; hi++) {
                            if (lm.timelineEvents[hi].t <= t) headEv = lm.timelineEvents[hi];
                            else break;
                        }
                        ctx.globalAlpha = 0.95;
                        ctx.strokeStyle = String(gr.ui.accent);
                        ctx.lineWidth = 2;
                        ctx.beginPath();
                        ctx.arc(headEv.x, headEv.y, 13, 0, Math.PI * 2);
                        ctx.stroke();
                    }

                    // --- Tactile click ripple ---
                    if (gr.rippleProg < 1.0) {
                        const rpVal = gr.rippleProg;
                        ctx.globalAlpha = (1.0 - rpVal) * 0.85;
                        ctx.strokeStyle = String(gr.rippleColor);
                        ctx.lineWidth = 2.0;
                        ctx.beginPath();
                        ctx.arc(gr.rippleX, gr.rippleY, gr.rippleBaseR * (1.0 + rpVal * 1.8), 0, Math.PI * 2);
                        ctx.stroke();
                    }

                    ctx.globalAlpha = 1.0;
                    ctx.restore();
                }
            }

            // Interaction Layer: click (<5px) vs pan/node-drag (>=5px), RMB & Ctrl+LMB & Shift+LMB
            MouseArea {
                id: canvasMa
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property bool pressedActive: false
                property bool movedEnough: false
                property real pressX: 0
                property real pressY: 0
                property real lastX: 0
                property real lastY: 0
                property int pressBtn: Qt.LeftButton
                property int pressMods: 0
                property string pressedNodeId: ""

                onPressed: (mouse) => {
                    pressedActive = true;
                    movedEnough = false;
                    pressX = mouse.x;
                    pressY = mouse.y;
                    lastX = mouse.x;
                    lastY = mouse.y;
                    pressBtn = mouse.button;
                    pressMods = mouse.modifiers;
                    const hit = gr.hitTestNode(mouse.x, mouse.y);
                    pressedNodeId = hit ? hit.id : "";
                    cursorShape = hit ? Qt.PointingHandCursor : Qt.ClosedHandCursor;
                }
                onPositionChanged: (mouse) => {
                    if (pressedActive) {
                        const totalDist = Math.hypot(mouse.x - pressX, mouse.y - pressY);
                        if (totalDist >= 5) movedEnough = true;
                        if (movedEnough) {
                            if (gr.activeMode === "constellation" && pressedNodeId !== "" && pressBtn === Qt.LeftButton && gr.layoutModel && gr.layoutModel.byId[pressedNodeId]) {
                                const nd = gr.layoutModel.byId[pressedNodeId];
                                nd.pinned = true;
                                nd.x = (mouse.x - gr.panX) / gr.zoom;
                                nd.y = (mouse.y - gr.panY) / gr.zoom;
                                gr.draggingNode = true;
                                gr.draggedNodeId = pressedNodeId;
                                gr.wakePhysics(0.45);
                            } else {
                                gr.panX += (mouse.x - lastX);
                                gr.panY += (mouse.y - lastY);
                                graphCanvas.requestPaint();
                            }
                        }
                        lastX = mouse.x;
                        lastY = mouse.y;
                    } else {
                        const hit = gr.hitTestNode(mouse.x, mouse.y);
                        const nextId = hit ? hit.id : "";
                        cursorShape = hit ? Qt.PointingHandCursor : Qt.ArrowCursor;
                        if (nextId !== gr.hoveredNodeId) {
                            gr.hoveredNodeId = nextId;
                            gr._ensureAnimTimer();
                            graphCanvas.requestPaint();
                        }
                    }
                }
                onReleased: (mouse) => {
                    if (gr.draggingNode && gr.layoutModel && gr.layoutModel.byId[gr.draggedNodeId]) {
                        gr.layoutModel.byId[gr.draggedNodeId].pinned = false;
                        gr.draggingNode = false;
                        gr.draggedNodeId = "";
                        gr.wakePhysics(0.32);
                    }
                    const wasClick = !movedEnough && Math.hypot(mouse.x - pressX, mouse.y - pressY) < 5;
                    pressedActive = false;
                    cursorShape = Qt.ArrowCursor;
                    if (wasClick) {
                        const hit = gr.hitTestNode(mouse.x, mouse.y);
                        gr.handleNodeClick(hit, pressBtn, pressMods);
                    }
                }
                onCanceled: {
                    if (gr.draggingNode && gr.layoutModel && gr.layoutModel.byId[gr.draggedNodeId]) {
                        gr.layoutModel.byId[gr.draggedNodeId].pinned = false;
                    }
                    gr.draggingNode = false;
                    gr.draggedNodeId = "";
                    pressedActive = false;
                    movedEnough = false;
                    cursorShape = Qt.ArrowCursor;
                }
                onExited: {
                    if (gr.hoveredNodeId !== "" && !pressedActive) {
                        gr.hoveredNodeId = "";
                        gr._ensureAnimTimer();
                        graphCanvas.requestPaint();
                    }
                }
                onDoubleClicked: (mouse) => {
                    const hit = gr.hitTestNode(mouse.x, mouse.y);
                    if (!hit) return;
                    if (gr.activeMode === "radial" && (hit.type === "subject" || hit.type === "root")) {
                        gr.radialCenterId = hit.id;
                        gr.recomputeLayout(true, true, false);
                    } else if (hit.type === "note" && hit.path !== "") {
                        gr.openNoteRequested(hit.subject, hit.path);
                    }
                }
                onWheel: (wheel) => {
                    const factor = wheel.angleDelta.y > 0 ? 1.12 : (1.0 / 1.12);
                    const nextZoom = gr._clamp(gr.zoom * factor, 0.4, 2.5);
                    const wx = (wheel.x - gr.panX) / gr.zoom;
                    const wy = (wheel.y - gr.panY) / gr.zoom;
                    gr.zoom = nextZoom;
                    gr.panX = wheel.x - wx * nextZoom;
                    gr.panY = wheel.y - wy * nextZoom;
                    graphCanvas.requestPaint();
                }
            }

            // Empty State (lazy Loader: 0 nodes when notes exist)
            Loader {
                active: !StudentService.graphLoading && !gr.hasVaultNotes
                anchors.centerIn: parent
                width: Math.min(parent.width - 40, 440)
                sourceComponent: Rectangle {
                    width: Math.min(gr.width - 40, 440)
                    implicitHeight: emptyGCol.implicitHeight + 36
                    radius: gr.ui.r(16)
                    color: Qt.alpha(gr.ui.cardColor, 0.94)
                    border.width: 1
                    border.color: gr.ui.glass(gr.ui.cText, 0.14)
                    ColumnLayout {
                        id: emptyGCol
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 8
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "\uf126"
                            textFormat: Text.PlainText
                            color: gr.ui.accent
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 28
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: "Граф пуст — конспекты ещё не найдены"
                            textFormat: Text.PlainText
                            color: gr.ui.cText
                            font.family: gr.ui.fontUi
                            font.pixelSize: gr.ui.fs(15)
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: "Проверь путь Obsidian Vault во вкладке «Конспекты» или нажми «Обновить»."
                            textFormat: Text.PlainText
                            color: gr.ui.cTextDim
                            font.family: gr.ui.fontUi
                            font.pixelSize: gr.ui.fs(12)
                        }
                        StudentIosButton_UX {
                            Layout.alignment: Qt.AlignHCenter
                            ui: gr.ui
                            primary: true
                            implicitHeight: 32
                            icon: "\uf021"
                            text: "Обновить граф"
                            onClicked: StudentService.refreshGraphData()
                        }
                    }
                }
            }

            // Floating Mini-Legend (bottom-left)
            Rectangle {
                visible: gr.subjectList.length > 0
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 14
                implicitWidth: Math.min(parent.width * 0.50, legFlow.implicitWidth + 20)
                implicitHeight: legFlow.implicitHeight + 14
                radius: gr.ui.isTui ? 6 : gr.ui.r(12)
                color: Qt.alpha(gr.ui.cSurface, gr.ui.isDark ? 0.88 : 0.92)
                border.width: 1
                border.color: gr.ui.glass(gr.ui.cText, 0.14)

                Flow {
                    id: legFlow
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 8

                    Repeater {
                        model: gr.subjectList
                        delegate: Rectangle {
                            id: legChip
                            required property var modelData
                            readonly property string sName: String(legChip.modelData.name || "")
                            readonly property bool isActive: gr.filterSubject === sName
                            implicitHeight: 22
                            implicitWidth: legRow.implicitWidth + 12
                            radius: gr.ui.isTui ? 4 : 9
                            color: isActive ? Qt.alpha(gr.ui.subjectColor(legChip.modelData.colorIdx), 0.24) : "transparent"
                            border.width: isActive ? 1 : 0
                            border.color: gr.ui.subjectColor(legChip.modelData.colorIdx)

                            Row {
                                id: legRow
                                anchors.centerIn: parent
                                spacing: 5
                                Rectangle {
                                    width: 8; height: 8; radius: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: gr.ui.subjectColor(legChip.modelData.colorIdx)
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: legChip.sName
                                    color: isActive ? gr.ui.cText : gr.ui.cTextDim
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: isActive
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    gr.filterSubject = (gr.filterSubject === legChip.sName) ? "" : legChip.sName;
                                    graphCanvas.requestPaint();
                                }
                            }
                        }
                    }
                }
            }

            // Context hover tooltip pill (bottom-center)
            Rectangle {
                visible: gr.hoveredNodeId !== ""
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottomMargin: 14
                height: 24
                width: tipTxt.implicitWidth + 20
                radius: gr.ui.r(12)
                color: Qt.alpha(gr.ui.cBg, 0.88)
                border.width: 1
                border.color: gr.ui.glass(gr.ui.cText, 0.14)
                Text {
                    id: tipTxt
                    anchors.centerIn: parent
                    text: "ЛКМ — открыть в Obsidian · ПКМ — в редактор · Колесо — зум"
                    color: gr.ui.cTextDim
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 10
                }
            }

            // Timelapse running date badge (bottom-right)
            Rectangle {
                visible: gr.timelapseActive && gr.timelapseDateText !== ""
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 14
                height: 28
                width: tlTxt.implicitWidth + 20
                radius: gr.ui.r(8)
                color: Qt.alpha(gr.ui.accent, 0.22)
                border.width: 1
                border.color: gr.ui.accent
                Text {
                    id: tlTxt
                    anchors.centerIn: parent
                    text: "HEAD · " + gr.timelapseDateText
                    color: gr.ui.accent
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            // Floating Node Inspector Card (lazy Loader: 0 nodes when nothing selected)
            Loader {
                active: gr.selectedNode !== null && !(gr.timelapseActive && gr.timelapseDateText !== "")
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 14
                width: Math.min(340, parent.width - 28)
                sourceComponent: Rectangle {
                    width: Math.min(340, gr.width - 28)
                    implicitHeight: inspCol.implicitHeight + 24
                    radius: gr.ui.isTui ? 8 : gr.ui.r(16)
                    color: Qt.alpha(gr.ui.cSurface, gr.ui.isDark ? 0.94 : 0.96)
                    border.width: 1
                    border.color: gr.selectedNode ? Qt.alpha(gr.nodeColor(gr.selectedNode), 0.55) : gr.ui.inkBorder

                    ColumnLayout {
                        id: inspCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                radius: 4
                                implicitHeight: 18
                                implicitWidth: typeLbl.implicitWidth + 10
                                color: gr.selectedNode ? Qt.alpha(gr.nodeColor(gr.selectedNode), 0.22) : "transparent"
                                Text {
                                    id: typeLbl
                                    anchors.centerIn: parent
                                    text: gr.selectedNode ? String(gr.selectedNode.type || "").toUpperCase() : ""
                                    textFormat: Text.PlainText
                                    color: gr.selectedNode ? gr.nodeColor(gr.selectedNode) : gr.ui.cTextDim
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                            Text {
                                visible: gr.selectedNode !== null && gr.selectedNode.subject !== ""
                                text: gr.selectedNode ? gr.selectedNode.subject : ""
                                textFormat: Text.PlainText
                                color: gr.ui.cTextDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "×"
                                textFormat: Text.PlainText
                                color: gr.ui.cTextDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 14
                                font.bold: true
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { gr.selectedNodeId = ""; gr._ensureAnimTimer(); graphCanvas.requestPaint(); }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: gr.selectedNode ? gr.selectedNode.label : ""
                            textFormat: Text.PlainText
                            color: gr.ui.cText
                            font.family: gr.ui.fontUi
                            font.pixelSize: gr.ui.fs(13)
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            visible: gr.selectedNode !== null && (
                                gr.selectedNode.date !== ""
                                || (gr.selectedNode.cardCount && gr.selectedNode.cardCount > 0)
                                || gr.selectedNode.hasOpenHw
                            )
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            color: gr.ui.cTextDim
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            textFormat: Text.PlainText
                            text: {
                                if (!gr.selectedNode) return "";
                                const parts = [];
                                if (gr.selectedNode.date) parts.push(gr.selectedNode.date);
                                if (gr.selectedNode.cardCount > 0) {
                                    parts.push("Карточки: " + gr.selectedNode.knownCount + "/" + gr.selectedNode.cardCount
                                               + " (" + Math.round(gr.selectedNode.mastery * 100) + "%)");
                                }
                                if (gr.selectedNode.hasOpenHw) parts.push("Есть открытое ДЗ");
                                if (gr.selectedNode.type === "lab" && gr.selectedNode.status) parts.push("Статус: " + gr.selectedNode.status);
                                return parts.join(" · ");
                            }
                        }

                        Text {
                            visible: gr.selectedNode !== null && gr.selectedNode.tags && gr.selectedNode.tags.length > 0
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            color: gr.ui.accent
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            textFormat: Text.PlainText
                            text: gr.selectedNode && gr.selectedNode.tags ? gr.selectedNode.tags.map(t => "#" + t).join("  ") : ""
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            StudentIosButton_UX {
                                visible: gr.selectedNode !== null && gr.selectedNode.path !== ""
                                ui: gr.ui
                                primary: true
                                implicitHeight: 28
                                text: "В Конспектах"
                                onClicked: gr.openNoteRequested(gr.selectedNode.subject, gr.selectedNode.path)
                            }

                            StudentIosButton_UX {
                                visible: gr.selectedNode !== null && gr.selectedNode.path !== ""
                                ui: gr.ui
                                primary: false
                                implicitHeight: 28
                                icon: "\uf08e"
                                text: "Obsidian"
                                onClicked: StudentService.openInObsidian(gr.selectedNode.path)
                            }

                            StudentIosButton_UX {
                                visible: gr.selectedNode !== null && gr.selectedNode.subject !== ""
                                ui: gr.ui
                                primary: false
                                implicitHeight: 28
                                text: "Карточки"
                                onClicked: gr.openFlashcardsRequested(gr.selectedNode.subject)
                            }

                            StudentIosButton_UX {
                                visible: gr.activeMode === "radial" && gr.selectedNode !== null && gr.selectedNode.type === "subject"
                                ui: gr.ui
                                primary: true
                                implicitHeight: 28
                                text: "В центр"
                                onClicked: {
                                    gr.radialCenterId = gr.selectedNode.id;
                                    gr.recomputeLayout(true, true, false);
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- COLLAPSIBLE RIGHT SETTINGS DRAWER (lazy Loader: 0 nodes when closed!) ---
        Loader {
            id: settingsDrawerLoader
            active: gr.settingsOpen
            visible: active
            Layout.preferredWidth: 290
            Layout.fillHeight: true
            sourceComponent: Rectangle {
                id: settingsDrawer
                radius: gr.ui.isManga ? gr.ui.r(18) : (gr.ui.isTui ? gr.ui.r(10) : gr.ui.r(24))
                color: gr.ui.cardColor
                border.width: 1
                border.color: gr.ui.isTui ? Qt.alpha(gr.ui.cText, 0.16) : (gr.ui.isManga ? gr.ui.inkBorder : gr.ui.glass(gr.ui.cText, 0.08))
                clip: true

                Flickable {
                    id: gsFlick
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.topMargin: 12
                    anchors.bottomMargin: 12
                    anchors.rightMargin: 2
                    readonly property bool needsScroll: gsCol.implicitHeight > gsFlick.height + 4
                    contentWidth: width
                    contentHeight: needsScroll ? (gsCol.implicitHeight + 12) : height
                    clip: true
                    pixelAligned: true
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: needsScroll
                    ScrollBar.vertical: SScrollBar {
                        ui: gr.ui
                        visible: gsFlick.needsScroll
                        enabled: gsFlick.needsScroll
                        policy: gsFlick.needsScroll ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                    }

                    ColumnLayout {
                        id: gsCol
                        width: gsFlick.needsScroll ? (gsFlick.width - 22) : (gsFlick.width - 10)
                        spacing: 10

                        // Drawer Header
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "── GRAPH SETTINGS ──"
                                textFormat: Text.PlainText
                                color: gr.ui.accent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.bold: true
                                font.letterSpacing: 1.0
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "×"
                                textFormat: Text.PlainText
                                color: gr.ui.cTextDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 14
                                font.bold: true
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: gr.settingsOpen = false
                                }
                            }
                        }

                        // --- SECTION 1: FILTERS ---
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: fSecCol.implicitHeight + 16
                            radius: gr.ui.r(12)
                            color: gr.ui.glass(gr.ui.cBg, 0.50)
                            border.width: 1
                            border.color: gr.ui.glass(gr.ui.cText, 0.08)

                            ColumnLayout {
                                id: fSecCol
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 20
                                    RowLayout {
                                        anchors.fill: parent
                                        Text { text: "── Фильтры ──"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true; Layout.fillWidth: true }
                                        Text { text: gr.secFiltersOpen ? "▾" : "▸"; textFormat: Text.PlainText; color: gr.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: gr.secFiltersOpen = !gr.secFiltersOpen }
                                }

                                ColumnLayout {
                                    visible: gr.secFiltersOpen
                                    Layout.fillWidth: true
                                    spacing: 7

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Показать теги"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        SettingsKit_UI.SToggle { ui: gr.ui; checked: Boolean(gr.gs.showTags); onToggled: (v) => gr.applySetting({ showTags: v }, true, false) }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Показать ДЗ и лабы"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        SettingsKit_UI.SToggle { ui: gr.ui; checked: Boolean(gr.gs.showTasks); onToggled: (v) => gr.applySetting({ showTasks: v }, true, false) }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Скрыть без связей"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        SettingsKit_UI.SToggle { ui: gr.ui; checked: Boolean(gr.gs.hideOrphans); onToggled: (v) => gr.applySetting({ hideOrphans: v }, true, false) }
                                    }
                                    Text { text: "Статус изучения"; textFormat: Text.PlainText; color: gr.ui.cTextDim; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(10) }
                                    StudentSegmentedBar_UX {
                                        ui: gr.ui; Layout.fillWidth: true; proportionalWidth: true; trackHeight: 28; fontSize: gr.ui.fs(10)
                                        items: gr.studyStatusItems; currentValue: String(gr.gs.studyStatus || "all")
                                        onSelected: (v) => gr.applySetting({ studyStatus: String(v) }, true, false)
                                    }
                                }
                            }
                        }

                        // --- SECTION 2: DISPLAY ---
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: dSecCol.implicitHeight + 16
                            radius: gr.ui.r(12)
                            color: gr.ui.glass(gr.ui.cBg, 0.50)
                            border.width: 1
                            border.color: gr.ui.glass(gr.ui.cText, 0.08)

                            ColumnLayout {
                                id: dSecCol
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 20
                                    RowLayout {
                                        anchors.fill: parent
                                        Text { text: "── Отображение ──"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true; Layout.fillWidth: true }
                                        Text { text: gr.secDisplayOpen ? "▾" : "▸"; textFormat: Text.PlainText; color: gr.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: gr.secDisplayOpen = !gr.secDisplayOpen }
                                }

                                ColumnLayout {
                                    visible: gr.secDisplayOpen
                                    Layout.fillWidth: true
                                    spacing: 7

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Направление связей"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        SettingsKit_UI.SToggle { ui: gr.ui; checked: Boolean(gr.gs.showArrows); onToggled: (v) => gr.applySetting({ showArrows: v }, false, false) }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Порог текста"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        Text { text: Number(gr.gs.textFadeThreshold).toFixed(2); textFormat: Text.PlainText; color: gr.ui.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                    }
                                    SettingsKit_UI.SSlider { ui: gr.ui; from: -3.0; to: 3.0; stepSize: 0.05; value: Number(gr.gs.textFadeThreshold); onMoved: (v) => gr.applySetting({ textFadeThreshold: Math.round(v * 20) / 20 }, false, false) }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Размер узла"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        Text { text: Number(gr.gs.nodeSizeScale).toFixed(2); textFormat: Text.PlainText; color: gr.ui.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                    }
                                    SettingsKit_UI.SSlider { ui: gr.ui; from: 0.50; to: 2.20; stepSize: 0.05; value: Number(gr.gs.nodeSizeScale); onMoved: (v) => gr.applySetting({ nodeSizeScale: Math.round(v * 20) / 20 }, true, false) }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Размер от связей"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        SettingsKit_UI.SToggle { ui: gr.ui; checked: Boolean(gr.gs.scaleByDegree); onToggled: (v) => gr.applySetting({ scaleByDegree: v }, true, false) }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Толщина линий"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        Text { text: Number(gr.gs.lineThickness).toFixed(2); textFormat: Text.PlainText; color: gr.ui.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                    }
                                    SettingsKit_UI.SSlider { ui: gr.ui; from: 0.50; to: 3.50; stepSize: 0.05; value: Number(gr.gs.lineThickness); onMoved: (v) => gr.applySetting({ lineThickness: Math.round(v * 20) / 20 }, false, false) }

                                    Text { text: "Действие при клике"; textFormat: Text.PlainText; color: gr.ui.cTextDim; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(10) }
                                    StudentSegmentedBar_UX {
                                        ui: gr.ui; Layout.fillWidth: true; proportionalWidth: true; trackHeight: 28; fontSize: gr.ui.fs(10)
                                        items: gr.clickActionItems; currentValue: String(gr.gs.clickAction || "obsidian")
                                        onSelected: (v) => gr.applySetting({ clickAction: String(v) }, false, false)
                                    }

                                    StudentIosButton_UX {
                                        ui: gr.ui; Layout.fillWidth: true; primary: true; implicitHeight: 32; icon: "\uf04b"; text: "Запустить анимацию"
                                        onClicked: gr.playAnimation()
                                    }
                                }
                            }
                        }

                        // --- SECTION 3: FORCES ---
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: pSecCol.implicitHeight + 16
                            radius: gr.ui.r(12)
                            color: gr.ui.glass(gr.ui.cBg, 0.50)
                            border.width: 1
                            border.color: gr.ui.glass(gr.ui.cText, 0.08)

                            ColumnLayout {
                                id: pSecCol
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 7

                                Item {
                                    Layout.fillWidth: true
                                    implicitHeight: 20
                                    RowLayout {
                                        anchors.fill: parent
                                        Text { text: "── Силы ──"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true; Layout.fillWidth: true }
                                        Text { text: gr.secForcesOpen ? "▾" : "▸"; textFormat: Text.PlainText; color: gr.ui.cTextDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11 }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: gr.secForcesOpen = !gr.secForcesOpen }
                                }

                                ColumnLayout {
                                    visible: gr.secForcesOpen
                                    Layout.fillWidth: true
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Сила притяжения"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        Text { text: Number(gr.gs.centerForce).toFixed(2); textFormat: Text.PlainText; color: gr.ui.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                    }
                                    SettingsKit_UI.SSlider { ui: gr.ui; from: 0.0; to: 1.0; stepSize: 0.02; value: Number(gr.gs.centerForce); onMoved: (v) => gr.applySetting({ centerForce: Math.round(v * 50) / 50 }, false, true) }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Сила отталкивания"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        Text { text: Number(gr.gs.repelForce).toFixed(1); textFormat: Text.PlainText; color: gr.ui.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                    }
                                    SettingsKit_UI.SSlider { ui: gr.ui; from: 1.0; to: 25.0; stepSize: 0.5; value: Number(gr.gs.repelForce); onMoved: (v) => gr.applySetting({ repelForce: Math.round(v * 2) / 2 }, false, true) }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Сила связи"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        Text { text: Number(gr.gs.linkForce).toFixed(2); textFormat: Text.PlainText; color: gr.ui.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                    }
                                    SettingsKit_UI.SSlider { ui: gr.ui; from: 0.05; to: 1.0; stepSize: 0.02; value: Number(gr.gs.linkForce); onMoved: (v) => gr.applySetting({ linkForce: Math.round(v * 50) / 50 }, false, true) }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Расстояние"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        Text { text: Math.round(Number(gr.gs.linkDistance)) + " px"; textFormat: Text.PlainText; color: gr.ui.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                    }
                                    SettingsKit_UI.SSlider { ui: gr.ui; from: 60; to: 500; stepSize: 10; value: Number(gr.gs.linkDistance); onMoved: (v) => gr.applySetting({ linkDistance: Math.round(v / 10) * 10 }, gr.activeMode !== "constellation", true) }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Скорость анимаций"; textFormat: Text.PlainText; color: gr.ui.cText; font.family: gr.ui.fontUi; font.pixelSize: gr.ui.fs(11); Layout.fillWidth: true }
                                        Text { text: Number(gr.gs.animSpeedMul).toFixed(1) + "×"; textFormat: Text.PlainText; color: gr.ui.accent; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                    }
                                    SettingsKit_UI.SSlider { ui: gr.ui; from: 0.5; to: 2.0; stepSize: 0.1; value: Number(gr.gs.animSpeedMul); onMoved: (v) => gr.applySetting({ animSpeedMul: Math.round(v * 10) / 10 }, false, false) }
                                }
                            }
                        }

                        StudentIosButton_UX {
                            ui: gr.ui
                            Layout.fillWidth: true
                            primary: false
                            implicitHeight: 32
                            icon: "\uf0e2"
                            text: "Сбросить настройки"
                            onClicked: {
                                StudentService.resetGraphSettings();
                                gr.recomputeLayout(true, true, false);
                                gr.showToast("Настройки графа сброшены");
                            }
                        }
                    }
                }
            }
        }
    }
}
