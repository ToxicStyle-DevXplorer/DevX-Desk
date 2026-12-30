pragma ComponentBehavior: Bound
// =========================================================================
// [Core] RUNEFORGE IDE OVERLAY — Pixel Concept Override for CodeEditor
// Dwarven Brass · Oak Wood · Crimson Explorer · Blueprint Grid · Parchment
// Preserves 100% of DevX CodeEditor functionality & morphing window UX.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../../../theme"
import "../../../../services"

PanelWindow {
    id: editorWin

    WlrLayershell.namespace: "devx-codeeditor"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: EditorService.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: EditorService.visible || _morphAnimating || frameOpacity > 0.01

    // Precision Wayland mask: clicks outside editorFrame pass straight through to desktop
    mask: Region {
        item: editorFrame
    }

    // --- UI Popups, Panels & Inline Banner State ---
    property bool stylePickerOpen: false
    property bool _stylePickerLoadedOnce: false
    onStylePickerOpenChanged: if (stylePickerOpen) _stylePickerLoadedOnce = true
    property bool showLeftPanel: true
    property bool showRightPanel: true
    readonly property bool effectiveLeftPanel: showLeftPanel && frameW >= 680
    readonly property bool effectiveRightPanel: showRightPanel && EditorService.sizeMode !== "compact" && frameW >= 900
    readonly property string forgeFont: Theme.uiFontMono
    property bool searchOpen: false
    property bool gotoOpen: false
    property string searchQuery: ""
    property int searchMatchCur: 0
    property int searchMatchTotal: 0
    property bool pkexecPromptOpen: false
    property string pkexecPromptPath: ""
    property bool dirtyPromptOpen: false
    property int dirtyPromptTabIdx: -1 // -2 means closing entire editor
    property bool archiveSyncPromptOpen: false
    property var archiveSyncTab: null
    property bool dropActive: false

    // --- Project Tree, Git Graph, TODOs & Forge Heat Telemetry ---
    property string projectRoot: ""
    property string _lastScannedDir: ""
    property string gitBranch: ""
    property var gitCommits: []
    property var treeItems: []
    property var todoItems: []
    property string forgeHeatText: "1420°C"

    readonly property string _projectScanPy: "import json,os,subprocess,sys\n" +
        "start=sys.argv[1] if len(sys.argv)>1 else ''\n" +
        "if not start or not os.path.isdir(start):\n" +
        "    print(json.dumps({'rootDir':'','branch':'','commits':[],'tree':[]})); raise SystemExit(0)\n" +
        "root=os.path.abspath(start)\n" +
        "branch=''\n" +
        "commits=[]\n" +
        "try:\n" +
        "    r=subprocess.run(['git','-C',root,'rev-parse','--show-toplevel'],capture_output=True,text=True,timeout=2)\n" +
        "    if r.returncode==0 and r.stdout.strip(): root=r.stdout.strip()\n" +
        "except Exception: pass\n" +
        "try:\n" +
        "    b=subprocess.run(['git','-C',root,'rev-parse','--abbrev-ref','HEAD'],capture_output=True,text=True,timeout=2)\n" +
        "    if b.returncode==0: branch=b.stdout.strip()\n" +
        "except Exception: pass\n" +
        "try:\n" +
        "    lg=subprocess.run(['git','-C',root,'log','-n','6','--pretty=format:%h%x1f%D%x1f%s%x1f%P'],capture_output=True,text=True,timeout=2)\n" +
        "    if lg.returncode==0:\n" +
        "        for i,line in enumerate(lg.stdout.splitlines()):\n" +
        "            ps=line.split('\\x1f')\n" +
        "            if len(ps)>=4:\n" +
        "                h,refs,subj,par=ps[0],ps[1],ps[2],ps[3]\n" +
        "                is_merge=(' ' in par.strip())\n" +
        "                short_ref=refs.split(',')[0].replace('HEAD -> ','').strip() if refs else ''\n" +
        "                commits.append({'hash':h,'refs':short_ref,'subject':subj[:42],'isMerge':is_merge,'lane':1 if (not is_merge and i==1 and short_ref and short_ref!=branch) else 0})\n" +
        "except Exception: pass\n" +
        "skip={'.git','node_modules','__pycache__','.cache','target','build','dist','.venv','venv'}\n" +
        "tree=[]\n" +
        "q=[(root,0)]\n" +
        "while q and len(tree)<240:\n" +
        "    d,depth=q.pop(0)\n" +
        "    if depth>2: continue\n" +
        "    try:\n" +
        "        with os.scandir(d) as it:\n" +
        "            ents=[]\n" +
        "            for e in it:\n" +
        "                nm=e.name\n" +
        "                if nm in skip or (nm.startswith('.') and depth>0 and nm not in ('.env','.gitignore')): continue\n" +
        "                ents.append((not e.is_dir(follow_symlinks=False),nm.lower(),e.path,nm,e.is_dir(follow_symlinks=False)))\n" +
        "                if len(ents)>=120: break\n" +
        "            ents.sort()\n" +
        "    except Exception: continue\n" +
        "    for _,_,ep,nm,isd in ents:\n" +
        "        if len(tree)>=240: break\n" +
        "        tree.append({'path':ep,'name':nm,'isDir':isd,'depth':depth,'parentPath':d})\n" +
        "        if isd and depth<2: q.append((ep,depth+1))\n" +
        "print(json.dumps({'rootDir':root,'branch':branch,'commits':commits,'tree':tree}))\n"

    // --- Cached Service / Perf State ---
    readonly property var actTab: EditorService.activeTab
    readonly property bool fastPerf: Theme.uiPerfMode
    readonly property bool showArchiveBanner: Boolean(archiveSyncPromptOpen && archiveSyncTab && archiveSyncTab.archiveContext)
    readonly property bool showExternalBanner: actTab !== null && Boolean(actTab.externalChanged)
    readonly property bool showGuardCard: actTab !== null && actTab.blockedReason !== ""
    readonly property bool showEmptyState: actTab === null

    // --- Runeforge Palette Tokens (brass, dark oak, parchment, blueprint) ---
    property var sty: Theme.resolveStyle("code-editor")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "code-editor") editorWin.sty = Theme.resolveStyle("code-editor");
        }
    }
    readonly property string preset: EditorService.stylePreset
    readonly property bool isDark: true
    readonly property color cAccent: "#F5C754"
    readonly property color cText: "#FFF2D0"
    readonly property color cTextDim: "#C9AD88"
    readonly property color cBg: "#2B190E"
    readonly property color cBarBg: "#382012"
    readonly property color cGutterBg: "#101924"
    readonly property color cBorder: "#9B6E36"
    readonly property color cActiveLineBg: "#2D2A1E"
    readonly property int rOuter: 0
    readonly property int rSmall: 2

    // --- Cached Alpha Colors (shared across all 5 editor files; 0 per-delegate Qt.alpha) ---
    readonly property color cShadow: isDark ? Qt.rgba(0, 0, 0, 0.56) : Qt.alpha(sty.text, 0.14)
    readonly property color cSelection: Qt.alpha(cAccent, isDark ? 0.34 : 0.28)
    readonly property color cWarnBg: Qt.alpha(sty.warning, isDark ? 0.18 : 0.14)
    readonly property color cWarnBgStrong: Qt.alpha(sty.warning, isDark ? 0.20 : 0.15)
    readonly property color cWarnBorder: Qt.alpha(Theme.uiWarning, 0.62)
    readonly property color cWarnBorder55: Qt.alpha(Theme.uiWarning, 0.55)
    readonly property color cDangerBg: Qt.alpha(Theme.uiDanger, isDark ? 0.20 : 0.14)
    readonly property color cAccentBg14: Qt.alpha(cAccent, 0.14)
    readonly property color cAccentBg16: Qt.alpha(cAccent, 0.16)
    readonly property color cAccentBg18: Qt.alpha(cAccent, 0.18)
    readonly property color cAccentBg20: Qt.alpha(cAccent, 0.20)
    readonly property color cAccentBg22: Qt.alpha(cAccent, 0.22)
    readonly property color cAccentBannerBg: Qt.alpha(cAccent, isDark ? 0.18 : 0.13)
    readonly property color cAccentBorder50: Qt.alpha(cAccent, 0.50)
    readonly property color cAccentBorder55: Qt.alpha(cAccent, 0.55)
    readonly property color cAccentBorder62: Qt.alpha(cAccent, 0.62)
    readonly property color cAccentBorder65: Qt.alpha(cAccent, 0.65)
    readonly property color cTextHover04: Qt.alpha(cText, 0.04)
    readonly property color cTextHover05: Qt.alpha(cText, 0.05)
    readonly property color cTextHover06: Qt.alpha(cText, 0.06)
    readonly property color cTextHover07: Qt.alpha(cText, 0.07)
    readonly property color cTextHover10: Qt.alpha(cText, 0.10)
    readonly property color cTextHover14: Qt.alpha(cText, 0.14)
    readonly property color cPickerBg: "#26170E"

    // --- Target Geometry Calculation (clamped safely away from Bar & Dock) ---
    readonly property real sw: Math.max(640, editorWin.width > 0 ? editorWin.width : (screen ? screen.width : 1920))
    readonly property real sh: Math.max(480, editorWin.height > 0 ? editorWin.height : (screen ? screen.height : 1200))
    readonly property real safeLeft: EditorService.sizeMode === "max" ? 68 : 74
    readonly property real safeRight: EditorService.sizeMode === "max" ? 18 : 22
    readonly property real safeTop: EditorService.sizeMode === "max" ? 18 : 22
    readonly property real safeBottom: EditorService.sizeMode === "max" ? 20 : 76

    function computeTargetRect(): var {
        const availW = Math.max(520, sw - safeLeft - safeRight);
        const availH = Math.max(380, sh - safeTop - safeBottom);
        let w = 0;
        let h = 0;
        let cx = safeLeft + availW * 0.5;
        let cy = safeTop + availH * 0.5;

        if (EditorService.sizeMode === "max") {
            w = Math.round(availW);
            h = Math.round(availH);
        } else if (EditorService.sizeMode === "compact") {
            w = Math.round(Math.max(720, Math.min(availW, sw * 0.58)));
            h = Math.round(Math.max(480, Math.min(availH, sh * 0.64)));
        } else {
            const sr = EditorService.sourceRect;
            if (EditorService.openedFromFileManager && sr && sr.width > 100 && sr.height > 100) {
                w = Math.round(Math.max(1040, Math.min(sw * 0.90, sr.width * 1.32, availW)));
                h = Math.round(Math.max(680, Math.min(sh * 0.88, sr.height * 1.26, availH)));
                cx = sr.x + sr.width * 0.5;
                cy = sr.y + sr.height * 0.5;
            } else {
                w = Math.round(Math.max(1040, Math.min(availW, sw * 0.86)));
                h = Math.round(Math.max(680, Math.min(availH, sh * 0.88)));
            }
        }

        const x = Math.round(Math.max(safeLeft, Math.min(sw - safeRight - w, cx - w * 0.5)));
        const y = Math.round(Math.max(safeTop, Math.min(sh - safeBottom - h, cy - h * 0.5)));
        return { x: x, y: y, width: w, height: h };
    }

    // GPU-composited morph state properties (zero per-frame TextEdit relayout!)
    property real frameX: 100
    property real frameY: 50
    property real frameW: 1120
    property real frameH: 740
    property real frameOpacity: 0.0
    property real morphOffsetX: 0.0
    property real morphOffsetY: 0.0
    property real morphScaleX: 1.0
    property real morphScaleY: 1.0
    property bool _morphAnimating: false

    function startMorphOpen(): void {
        const tgt = computeTargetRect();
        const sr = EditorService.sourceRect;
        const fromFm = EditorService.openedFromFileManager && sr && sr.width > 100 && sr.height > 100;

        morphCloseAnim.stop();
        morphOpenAnim.stop();

        frameX = Math.round(tgt.x);
        frameY = Math.round(tgt.y);
        frameW = Math.round(tgt.width);
        frameH = Math.round(tgt.height);

        if (fromFm) {
            const srCx = sr.x + sr.width * 0.5;
            const srCy = sr.y + sr.height * 0.5;
            const tgtCx = tgt.x + tgt.width * 0.5;
            const tgtCy = tgt.y + tgt.height * 0.5;
            morphOffsetX = srCx - tgtCx;
            morphOffsetY = srCy - tgtCy;
            morphScaleX = Math.max(0.45, Math.min(1.4, sr.width / Math.max(1, tgt.width)));
            morphScaleY = Math.max(0.45, Math.min(1.4, sr.height / Math.max(1, tgt.height)));
            frameOpacity = 0.28;
        } else {
            morphOffsetX = 0;
            morphOffsetY = 10;
            morphScaleX = 0.955;
            morphScaleY = 0.955;
            frameOpacity = 0.0;
        }

        _morphAnimating = true;
        morphOpenAnim.restart();
    }

    function startMorphResize(): void {
        if (!EditorService.visible) return;
        const oldCx = frameX + frameW * 0.5;
        const oldCy = frameY + frameH * 0.5;
        const oldW = Math.max(1, frameW);
        const oldH = Math.max(1, frameH);
        const tgt = computeTargetRect();

        morphCloseAnim.stop();
        morphOpenAnim.stop();

        frameX = Math.round(tgt.x);
        frameY = Math.round(tgt.y);
        frameW = Math.round(tgt.width);
        frameH = Math.round(tgt.height);

        morphOffsetX = oldCx - (tgt.x + tgt.width * 0.5);
        morphOffsetY = oldCy - (tgt.y + tgt.height * 0.5);
        morphScaleX = Math.max(0.55, Math.min(1.45, oldW / Math.max(1, tgt.width)));
        morphScaleY = Math.max(0.55, Math.min(1.45, oldH / Math.max(1, tgt.height)));
        _morphAnimating = true;
        morphOpenAnim.restart();
    }

    function startMorphClose(): void {
        const sr = EditorService.sourceRect;
        const toFm = EditorService.openedFromFileManager && sr && sr.width > 100 && sr.height > 100;
        morphOpenAnim.stop();
        morphCloseAnim.stop();

        if (toFm) {
            const srCx = sr.x + sr.width * 0.5;
            const srCy = sr.y + sr.height * 0.5;
            const curCx = frameX + frameW * 0.5;
            const curCy = frameY + frameH * 0.5;
            closeOffXAnim.to = srCx - curCx;
            closeOffYAnim.to = srCy - curCy;
            closeScaleXAnim.to = Math.max(0.45, Math.min(1.4, sr.width / Math.max(1, frameW)));
            closeScaleYAnim.to = Math.max(0.45, Math.min(1.4, sr.height / Math.max(1, frameH)));
        } else {
            closeOffXAnim.to = 0;
            closeOffYAnim.to = 8;
            closeScaleXAnim.to = 0.955;
            closeScaleYAnim.to = 0.955;
        }
        _morphAnimating = true;
        morphCloseAnim.restart();
    }

    ParallelAnimation {
        id: morphOpenAnim
        NumberAnimation { target: editorWin; property: "morphOffsetX"; to: 0.0; duration: editorWin.fastPerf ? 85 : 220; easing.type: Easing.OutExpo }
        NumberAnimation { target: editorWin; property: "morphOffsetY"; to: 0.0; duration: editorWin.fastPerf ? 85 : 220; easing.type: Easing.OutExpo }
        NumberAnimation { target: editorWin; property: "morphScaleX"; to: 1.0; duration: editorWin.fastPerf ? 85 : 220; easing.type: Easing.OutExpo }
        NumberAnimation { target: editorWin; property: "morphScaleY"; to: 1.0; duration: editorWin.fastPerf ? 85 : 220; easing.type: Easing.OutExpo }
        NumberAnimation { target: editorWin; property: "frameOpacity"; to: 1.0; duration: editorWin.fastPerf ? 70 : 165; easing.type: Easing.OutCubic }
        onFinished: {
            editorWin._morphAnimating = false;
            if (EditorService.visible) editorCanvas.focusEdit();
        }
    }

    ParallelAnimation {
        id: morphCloseAnim
        NumberAnimation { id: closeOffXAnim; target: editorWin; property: "morphOffsetX"; duration: editorWin.fastPerf ? 75 : 185; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeOffYAnim; target: editorWin; property: "morphOffsetY"; duration: editorWin.fastPerf ? 75 : 185; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeScaleXAnim; target: editorWin; property: "morphScaleX"; duration: editorWin.fastPerf ? 75 : 185; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeScaleYAnim; target: editorWin; property: "morphScaleY"; duration: editorWin.fastPerf ? 75 : 185; easing.type: Easing.OutCubic }
        NumberAnimation { target: editorWin; property: "frameOpacity"; to: 0.0; duration: editorWin.fastPerf ? 65 : 160; easing.type: Easing.OutQuad }
        onFinished: {
            editorWin._morphAnimating = false;
            editorWin.morphOffsetX = 0;
            editorWin.morphOffsetY = 0;
            editorWin.morphScaleX = 1.0;
            editorWin.morphScaleY = 1.0;
            const returnToStudio = !EditorService.openedFromFileManager && StudioRouter.navStack.length > 0;
            EditorService.completeMorphClose();
            if (returnToStudio) {
                StudioRouter.completeMorphClose();
            }
        }
    }

    Timer {
        id: searchDebounceTimer
        interval: 90
        repeat: false
        onTriggered: {
            editorWin.searchMatchTotal = editorCanvas.countMatches(editorWin.searchQuery);
            editorWin.searchMatchCur = 0;
        }
    }

    signal searchFocusRequested(bool selectExisting)
    signal gotoFocusRequested(string initialLine)

    // --- Helper Actions & Priority Esc Chain ---
    function flushCanvasContent(): void {
        editorCanvas.flushPendingContent();
    }

    function openSearchBar(): void {
        flushCanvasContent();
        gotoOpen = false;
        const sel = editorCanvas.selectedShortText();
        if (sel !== "") {
            searchQuery = sel;
        }
        searchOpen = true;
        Qt.callLater(() => editorWin.searchFocusRequested(sel !== ""));
    }

    function openGotoBar(): void {
        searchOpen = false;
        gotoOpen = true;
        Qt.callLater(() => editorWin.gotoFocusRequested(String(editorCanvas.cursorLine)));
    }

    function jumpToLine(lineNum: int): void {
        editorCanvas.gotoLine(lineNum);
    }

    function focusCanvas(): void {
        editorCanvas.focusEdit();
    }

    function dirForActiveContext(): string {
        const t = EditorService.activeTab;
        if (t && t.path && String(t.path).length > 0) {
            const p = String(t.path);
            const sl = p.lastIndexOf("/");
            if (sl > 0) return p.slice(0, sl);
        }
        if (EditorService.returnDir && EditorService.returnDir !== "") return EditorService.returnDir;
        if (EditorService.recentFiles && EditorService.recentFiles.length > 0) {
            const rp = String(EditorService.recentFiles[0].path || "");
            const sl = rp.lastIndexOf("/");
            if (sl > 0) return rp.slice(0, sl);
        }
        return "";
    }

    function isInsideDir(p: string, root: string): bool {
        if (!p || !root) return false;
        if (p === root) return true;
        return p.startsWith(root === "/" ? "/" : root + "/");
    }

    property int _scanSeq: 0

    function scanProjectDir(dirPath: string, force: bool): void {
        if (!EditorService.visible) return;
        const d = String(dirPath || "").trim();
        if (d === "") return;
        if (!force && d === _lastScannedDir && treeItems.length > 0) return;
        _lastScannedDir = d;
        _scanSeq = _scanSeq + 1;
        projectScanProc.activeSeq = _scanSeq;
        if (projectScanProc.running) projectScanProc.running = false;
        projectScanProc.command = ["python3", "-c", _projectScanPy, d];
        projectScanProc.running = true;
    }

    function rescanProjectTree(): void {
        const d = projectRoot !== "" ? projectRoot : dirForActiveContext();
        if (d !== "") scanProjectDir(d, true);
    }

    function navigateProjectUp(): void {
        const cur = projectRoot !== "" ? projectRoot : dirForActiveContext();
        if (!cur) return;
        const sl = cur.replace(/\/+$/, "").lastIndexOf("/");
        if (sl <= 0) return;
        scanProjectDir(cur.slice(0, sl), true);
    }

    function extractTodosFromActive(): void {
        const t = EditorService.activeTab;
        if (!t || t.blockedReason !== "" || !t.content) {
            if (todoItems.length > 0) todoItems = [];
            return;
        }
        const txt = String(t.content);
        if (txt.indexOf("TODO") === -1 && txt.indexOf("FIXME") === -1) {
            if (todoItems.length > 0) todoItems = [];
            return;
        }
        const lines = txt.split("\n");
        const out = [];
        const re = /\b(TODO|FIXME)\b[:\s-]*(.*)$/;
        for (let i = 0; i < lines.length && out.length < 6; i++) {
            const m = re.exec(lines[i]);
            if (m) {
                const body = (m[2] || "").trim().slice(0, 64);
                out.push({ line: i + 1, text: body !== "" ? (m[1] + " " + body) : m[1] });
            }
        }
        todoItems = out;
    }

    Process {
        id: projectScanProc
        property int activeSeq: 0
        stdout: StdioCollector {
            onStreamFinished: {
                if (projectScanProc.activeSeq !== editorWin._scanSeq) return;
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const data = JSON.parse(raw);
                    editorWin.gitBranch = String(data.branch || "");
                    editorWin.gitCommits = Array.isArray(data.commits) ? data.commits : [];
                    // Update treeItems before projectRoot so ForgeExplorer expands the new project's folders
                    editorWin.treeItems = Array.isArray(data.tree) ? data.tree : [];
                    if (data.rootDir) editorWin.projectRoot = String(data.rootDir);
                } catch (e) {}
            }
        }
    }

    FileView {
        id: heatFile
        path: EditorService.visible ? "/sys/class/thermal/thermal_zone0/temp" : ""
        blockLoading: false
        onLoaded: {
            const raw = parseInt((text() || "").trim());
            if (!isNaN(raw) && raw > 1000 && raw < 150000) {
                editorWin.forgeHeatText = Math.round(raw / 1000) + "°C";
            }
        }
        onLoadFailed: editorWin.forgeHeatText = "--°C"
    }

    Timer {
        id: heatTimer
        interval: 5000
        repeat: true
        running: EditorService.visible
        onTriggered: heatFile.reload()
    }

    // Unified global shortcut handler (Latin + Cyrillic layout) used by both editorKeyScope and codeEdit
    function handleGlobalShortcut(ev: var): bool {
        const ctrl = Boolean(ev.modifiers & Qt.ControlModifier);
        const shift = Boolean(ev.modifiers & Qt.ShiftModifier);
        const k = ev.key;
        if (k === Qt.Key_Escape) {
            handleEscape();
            return true;
        }
        if ((ctrl && shift && k === Qt.Key_M) || k === Qt.Key_F11) {
            if (k === Qt.Key_F11) EditorService.toggleMaxMode();
            else EditorService.cycleSizeMode();
            return true;
        }
        if (ctrl && (k === Qt.Key_S || k === 0x044b || k === 0x042b)) {
            saveAllDirtyTabs();
            return true;
        }
        if (ctrl && (k === Qt.Key_F || k === 0x0430 || k === 0x0410)) {
            openSearchBar();
            return true;
        }
        if (ctrl && (k === Qt.Key_G || k === 0x043f || k === 0x041f)) {
            openGotoBar();
            return true;
        }
        if (ctrl && (k === Qt.Key_W || k === 0x0446 || k === 0x0426) && EditorService.activeTab) {
            requestCloseTab(EditorService.activeTabIndex);
            return true;
        }
        if (ctrl && k === Qt.Key_Tab) {
            flushCanvasContent();
            if (shift) EditorService.prevTab();
            else EditorService.nextTab();
            return true;
        }
        if (ctrl && k === Qt.Key_Backtab) {
            flushCanvasContent();
            EditorService.prevTab();
            return true;
        }
        return false;
    }

    function saveTabAt(idx: int): void {
        flushCanvasContent();
        if (idx < 0 || idx >= EditorService.tabs.length) return;
        if (idx === EditorService.activeTabIndex) {
            EditorService.saveActiveTab();
            return;
        }
        const prev = EditorService.activeTabIndex;
        EditorService.switchTab(idx);
        EditorService.saveActiveTab();
        EditorService.switchTab(prev);
    }

    function saveAllDirtyTabs(): void {
        flushCanvasContent();
        const prev = EditorService.activeTabIndex;
        for (let i = 0; i < EditorService.tabs.length; i++) {
            const t = EditorService.tabs[i];
            if (t && t.isDirty) saveTabAt(i);
        }
        if (prev >= 0 && prev < EditorService.tabs.length && EditorService.activeTabIndex !== prev) {
            EditorService.switchTab(prev);
        }
        dirtyPromptOpen = false;
    }

    function requestCloseTab(idx: int): void {
        flushCanvasContent();
        if (idx < 0 || idx >= EditorService.tabs.length) return;
        const t = EditorService.tabs[idx];
        if (t && t.isDirty) {
            dirtyPromptTabIdx = idx;
            dirtyPromptOpen = true;
            return;
        }
        EditorService.closeTabForce(idx);
    }

    function requestCloseEditor(): void {
        flushCanvasContent();
        if (EditorService.hasAnyDirtyTabs()) {
            dirtyPromptTabIdx = -2;
            dirtyPromptOpen = true;
            return;
        }
        stylePickerOpen = false;
        searchOpen = false;
        gotoOpen = false;
        pkexecPromptOpen = false;
        dirtyPromptOpen = false;
        if (EditorService.openedFromFileManager) {
            EditorService.returnToFileManager();
        } else {
            startMorphClose();
        }
    }

    function handleEscape(): void {
        if (archiveSyncPromptOpen) { archiveSyncPromptOpen = false; editorCanvas.focusEdit(); return; }
        if (dirtyPromptOpen) { dirtyPromptOpen = false; editorCanvas.focusEdit(); return; }
        if (pkexecPromptOpen) { pkexecPromptOpen = false; editorCanvas.focusEdit(); return; }
        if (stylePickerOpen) { stylePickerOpen = false; editorCanvas.focusEdit(); return; }
        if (searchOpen) { searchOpen = false; editorCanvas.focusEdit(); return; }
        if (gotoOpen) { gotoOpen = false; editorCanvas.focusEdit(); return; }
        requestCloseEditor();
    }

    Connections {
        target: EditorService
        function onMorphOpenRequested() {
            editorWin.startMorphOpen();
        }
        function onMorphCloseRequested() {
            editorWin.startMorphClose();
        }
        function onSizeModeChanged() {
            editorWin.startMorphResize();
        }
        function onVisibleChanged() {
            if (EditorService.visible) {
                heatFile.reload();
                editorWin.extractTodosFromActive();
                editorWin.scanProjectDir(editorWin.dirForActiveContext(), false);
            } else {
                if (projectScanProc.running) projectScanProc.running = false;
                if (editorWin.frameOpacity > 0.01 && !morphCloseAnim.running) {
                    editorWin.frameOpacity = 0.0;
                }
            }
        }
        function onActiveTabChanged() {
            if (EditorService.visible) {
                editorWin.extractTodosFromActive();
                const d = editorWin.dirForActiveContext();
                if (d !== "" && !editorWin.isInsideDir(d, editorWin.projectRoot)) {
                    editorWin.scanProjectDir(d, false);
                }
            }
        }
        function onBufferVersionChanged() {
            if (EditorService.visible) editorWin.extractTodosFromActive();
        }
        function onPromptPkexecSave(filePath) {
            editorWin.pkexecPromptPath = filePath;
            editorWin.pkexecPromptOpen = true;
        }
        function onPromptArchiveSync(tabObj) {
            editorWin.archiveSyncTab = tabObj;
            editorWin.archiveSyncPromptOpen = true;
        }
    }

    Component.onDestruction: {
        morphOpenAnim.stop();
        morphCloseAnim.stop();
        searchDebounceTimer.stop();
        heatTimer.stop();
        if (projectScanProc.running) projectScanProc.running = false;
    }

    // =========================================================================
    // MORPHING EDITOR WINDOW FRAME
    // =========================================================================
    Item {
        id: editorFrame
        x: Math.round(editorWin.frameX)
        y: Math.round(editorWin.frameY)
        width: Math.round(editorWin.frameW)
        height: Math.round(editorWin.frameH)
        opacity: editorWin.frameOpacity
        layer.enabled: editorWin._morphAnimating
        layer.smooth: true
        transform: [
            Scale {
                origin.x: editorFrame.width * 0.5
                origin.y: editorFrame.height * 0.5
                xScale: editorWin.morphScaleX
                yScale: editorWin.morphScaleY
            },
            Translate {
                x: editorWin.morphOffsetX
                y: editorWin.morphOffsetY
            }
        ]

        // Crisp hard offset drop shadow
        Rectangle {
            visible: editorWin.preset !== "glass"
            x: 3
            y: 4
            width: parent.width
            height: parent.height
            radius: editorWin.rOuter
            color: editorWin.cShadow
        }

        Rectangle {
            id: surfaceCard
            anchors.fill: parent
            radius: 0
            color: "#2B190E"
            border.width: 0
            clip: true

            // Outer ornate Dwarven brass/oak frame, corner plates, pixel controls & title bar
            ForgeFrame_UI {
                id: forgeFrame
                anchors.fill: parent
                editor: editorWin
                z: 2
            }

            // Check if EditorService.visible is already true at mount time
            Component.onCompleted: {
                if (EditorService.visible) {
                    heatFile.reload();
                    editorWin.extractTodosFromActive();
                    editorWin.scanProjectDir(editorWin.dirForActiveContext(), false);
                }
            }
            FocusScope {
                id: editorKeyScope
                anchors.fill: parent
                anchors.leftMargin: forgeFrame.framePadX
                anchors.rightMargin: forgeFrame.framePadX
                anchors.topMargin: forgeFrame.headerH
                anchors.bottomMargin: forgeFrame.framePadBottom
                focus: true
                z: 5

                Keys.onPressed: (ev) => {
                    if (editorWin.handleGlobalShortcut(ev)) {
                        ev.accepted = true;
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // 1. Top Bar (z: 30 — strictly above scrolled TextEdit hit-testing)
                    EditorTopBar {
                        editor: editorWin
                        z: 30
                    }

                    // 1b. Inline Banner: Update Inside Archive or Save Copy Beside Archive (lazy)
                    Loader {
                        z: 20
                        active: editorWin.showArchiveBanner
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 38 : 0
                        sourceComponent: Component {
                            Rectangle {
                                color: editorWin.cAccentBannerBg
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        readonly property var ctx: (editorWin.archiveSyncTab && editorWin.archiveSyncTab.archiveContext) ? editorWin.archiveSyncTab.archiveContext : null
                                        text: ctx
                                              ? (ctx.updatable
                                                 ? ("Файл из архива («" + ctx.innerPath + "»): обновить внутри архива?")
                                                 : ("Архив только для чтения («" + ctx.innerPath + "»): сохранить копию рядом?"))
                                              : ""
                                        textFormat: Text.PlainText
                                        color: editorWin.cText
                                        font.family: Theme.uiFontDisplay
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    BannerBtn {
                                        visible: Boolean(editorWin.archiveSyncTab && editorWin.archiveSyncTab.archiveContext && editorWin.archiveSyncTab.archiveContext.updatable)
                                        label: "Обновить внутри архива"
                                        accentColor: editorWin.cAccent
                                        onTriggered: {
                                            EditorService.updateArchiveFromTab(editorWin.archiveSyncTab);
                                            editorWin.archiveSyncPromptOpen = false;
                                        }
                                    }
                                    BannerBtn {
                                        label: "Сохранить копию рядом"
                                        accentColor: Theme.uiSuccess
                                        onTriggered: {
                                            EditorService.saveArchiveCopyFromTab(editorWin.archiveSyncTab);
                                            editorWin.archiveSyncPromptOpen = false;
                                        }
                                    }
                                    BannerBtn {
                                        label: "Закрыть"
                                        onTriggered: editorWin.archiveSyncPromptOpen = false
                                    }
                                }
                            }
                        }
                    }

                    // 2. Inline Banner: External File Modified on Disk (lazy)
                    Loader {
                        z: 20
                        active: editorWin.showExternalBanner
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 36 : 0
                        sourceComponent: Component {
                            Rectangle {
                                color: editorWin.cWarnBg
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Файл изменён на диске (есть несохранённые правки):"
                                        textFormat: Text.PlainText
                                        color: editorWin.cText
                                        font.family: Theme.uiFontDisplay
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }
                                    BannerBtn {
                                        label: "Перезагрузить"
                                        accentColor: Theme.uiWarning
                                        onTriggered: EditorService.reloadActiveFromDisk()
                                    }
                                    BannerBtn {
                                        label: "Оставить"
                                        onTriggered: EditorService.keepLocalChanges()
                                    }
                                }
                            }
                        }
                    }

                    // 3. Inline Banner: Read-Only pkexec tee Save Confirmation (lazy)
                    Loader {
                        z: 20
                        active: editorWin.pkexecPromptOpen
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 36 : 0
                        sourceComponent: Component {
                            Rectangle {
                                color: editorWin.cWarnBgStrong
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Только для чтения (" + EditorService.shortenPath(editorWin.pkexecPromptPath) + ") — сохранить через pkexec tee?"
                                        textFormat: Text.PlainText
                                        color: editorWin.cText
                                        font.family: Theme.uiFontDisplay
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }
                                    BannerBtn {
                                        label: "Сохранить (pkexec)"
                                        accentColor: editorWin.cAccent
                                        onTriggered: {
                                            editorWin.pkexecPromptOpen = false;
                                            EditorService.saveActiveWithPkexec();
                                        }
                                    }
                                    BannerBtn {
                                        label: "Отмена"
                                        onTriggered: editorWin.pkexecPromptOpen = false
                                    }
                                }
                            }
                        }
                    }

                    // 4. Inline Banner: Dirty Close / Return to FileManager Prompt (lazy)
                    Loader {
                        z: 20
                        active: editorWin.dirtyPromptOpen
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 38 : 0
                        sourceComponent: Component {
                            Rectangle {
                                color: editorWin.cDangerBg
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Есть несохранённые изменения. Сохранить перед закрытием?"
                                        textFormat: Text.PlainText
                                        color: editorWin.cText
                                        font.family: Theme.uiFontDisplay
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    BannerBtn {
                                        label: "Сохранить"
                                        accentColor: Theme.uiSuccess
                                        onTriggered: {
                                            const idx = editorWin.dirtyPromptTabIdx;
                                            editorWin.dirtyPromptOpen = false;
                                            if (idx === -2) {
                                                editorWin.saveAllDirtyTabs();
                                                if (EditorService.openedFromFileManager) EditorService.returnToFileManager();
                                                else editorWin.startMorphClose();
                                            } else if (idx >= 0) {
                                                editorWin.saveTabAt(idx);
                                                EditorService.closeTabForce(idx);
                                            }
                                        }
                                    }
                                    BannerBtn {
                                        label: "Выйти без сохранения"
                                        accentColor: Theme.uiDanger
                                        onTriggered: {
                                            const idx = editorWin.dirtyPromptTabIdx;
                                            editorWin.dirtyPromptOpen = false;
                                            if (idx === -2) {
                                                if (EditorService.openedFromFileManager) EditorService.returnToFileManager();
                                                else editorWin.startMorphClose();
                                            } else if (idx >= 0) {
                                                EditorService.closeTabForce(idx);
                                            }
                                        }
                                    }
                                    BannerBtn {
                                        label: "Отмена"
                                        onTriggered: editorWin.dirtyPromptOpen = false
                                    }
                                }
                            }
                        }
                    }

                    // 5. Inline Ctrl+F Search Bar (lazy)
                    Loader {
                        id: searchBarLoader
                        z: 20
                        active: editorWin.searchOpen
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 36 : 0
                        sourceComponent: Component {
                            Rectangle {
                                id: searchBarRect
                                color: editorWin.cBarBg

                                function focusInput(selectExisting: bool): void {
                                    if (searchField.text !== editorWin.searchQuery) {
                                        searchField.text = editorWin.searchQuery;
                                    }
                                    searchField.forceActiveFocus();
                                    if (selectExisting) searchField.selectAll();
                                }

                                Component.onCompleted: Qt.callLater(() => searchBarRect.focusInput(editorWin.searchQuery !== ""))

                                Connections {
                                    target: editorWin
                                    function onSearchFocusRequested(selectExisting) {
                                        searchBarRect.focusInput(selectExisting);
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        text: "\uf002"
                                        textFormat: Text.PlainText
                                        color: editorWin.cAccent
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 11
                                    }
                                    TextInput {
                                        id: searchField
                                        Layout.fillWidth: true
                                        text: editorWin.searchQuery
                                        color: editorWin.cText
                                        selectionColor: editorWin.cSelection
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 12
                                        clip: true
                                        onTextEdited: {
                                            editorWin.searchQuery = text;
                                            searchDebounceTimer.restart();
                                        }
                                        Keys.onPressed: (ev) => {
                                            if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_F3) {
                                                searchDebounceTimer.stop();
                                                const back = Boolean(ev.modifiers & Qt.ShiftModifier);
                                                const r = editorCanvas.findMatch(text, !back);
                                                editorWin.searchMatchTotal = r.total;
                                                editorWin.searchMatchCur = r.current;
                                                ev.accepted = true;
                                            } else if (ev.key === Qt.Key_Escape) {
                                                editorWin.searchOpen = false;
                                                editorCanvas.focusEdit();
                                                ev.accepted = true;
                                            }
                                        }
                                        Text {
                                            visible: searchField.text === ""
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Найти в файле (Enter — далее, Shift+Enter — назад)..."
                                            textFormat: Text.PlainText
                                            color: editorWin.cTextDim
                                            opacity: 0.7
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 11
                                        }
                                    }
                                    Text {
                                        text: editorWin.searchMatchTotal > 0 ? (editorWin.searchMatchCur + " / " + editorWin.searchMatchTotal) : (searchField.text !== "" ? "0" : "")
                                        textFormat: Text.PlainText
                                        color: editorWin.searchMatchTotal > 0 ? editorWin.cAccent : Theme.uiDanger
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    BannerBtn {
                                        label: "↑"
                                        onTriggered: {
                                            searchDebounceTimer.stop();
                                            const r = editorCanvas.findMatch(searchField.text, false);
                                            editorWin.searchMatchTotal = r.total;
                                            editorWin.searchMatchCur = r.current;
                                        }
                                    }
                                    BannerBtn {
                                        label: "↓"
                                        onTriggered: {
                                            searchDebounceTimer.stop();
                                            const r = editorCanvas.findMatch(searchField.text, true);
                                            editorWin.searchMatchTotal = r.total;
                                            editorWin.searchMatchCur = r.current;
                                        }
                                    }
                                    BannerBtn {
                                        label: "×"
                                        onTriggered: {
                                            editorWin.searchOpen = false;
                                            editorCanvas.focusEdit();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 6. Inline Ctrl+G Go-To-Line Bar (lazy)
                    Loader {
                        id: gotoBarLoader
                        z: 20
                        active: editorWin.gotoOpen
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 36 : 0
                        sourceComponent: Component {
                            Rectangle {
                                id: gotoBarRect
                                color: editorWin.cBarBg

                                function focusInput(initialLine: string): void {
                                    gotoField.text = initialLine;
                                    gotoField.forceActiveFocus();
                                    gotoField.selectAll();
                                }

                                Component.onCompleted: Qt.callLater(() => gotoBarRect.focusInput(String(editorCanvas.cursorLine)))

                                Connections {
                                    target: editorWin
                                    function onGotoFocusRequested(initialLine) {
                                        gotoBarRect.focusInput(initialLine);
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    Text {
                                        text: "Строка (1.." + editorCanvas.totalLines + "):"
                                        textFormat: Text.PlainText
                                        color: editorWin.cAccent
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    TextInput {
                                        id: gotoField
                                        Layout.preferredWidth: 110
                                        color: editorWin.cText
                                        selectionColor: editorWin.cSelection
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 12
                                        validator: IntValidator { bottom: 1; top: 9999999 }
                                        Keys.onPressed: (ev) => {
                                            if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                                                editorWin.gotoOpen = false;
                                                editorCanvas.gotoLine(parseInt(text) || 1);
                                                ev.accepted = true;
                                            } else if (ev.key === Qt.Key_Escape) {
                                                editorWin.gotoOpen = false;
                                                editorCanvas.focusEdit();
                                                ev.accepted = true;
                                            }
                                        }
                                    }
                                    BannerBtn {
                                        label: "Перейти"
                                        accentColor: editorWin.cAccent
                                        onTriggered: {
                                            editorWin.gotoOpen = false;
                                            editorCanvas.gotoLine(parseInt(gotoField.text) || 1);
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    BannerBtn {
                                        label: "×"
                                        onTriggered: {
                                            editorWin.gotoOpen = false;
                                            editorCanvas.focusEdit();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 7. Main 3-Column Body: RUNES & FORGE | Blueprint Code Canvas | Parchment Git Graph
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        z: 1
                        spacing: 0

                        // Left Crimson Explorer ("RUNES & FORGE")
                        ForgeExplorer_UI {
                            visible: editorWin.effectiveLeftPanel
                            Layout.fillHeight: true
                            Layout.preferredWidth: editorWin.effectiveLeftPanel ? 232 : 0
                            editor: editorWin
                            treeItems: editorWin.treeItems
                            rootDir: editorWin.projectRoot
                            gitBranch: editorWin.gitBranch
                            z: 20
                        }

                        // Center: Deep Blueprint EditorCanvas OR Binary/Large Card OR Empty Start Screen
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            z: 1
                            clip: true

                        // Active text canvas
                        EditorCanvas {
                            id: editorCanvas
                            anchors.fill: parent
                            editor: editorWin
                            visible: editorWin.actTab !== null && editorWin.actTab.blockedReason === ""
                        }

                        // Guard Card: Binary / Media / >1.5 MB File (lazy)
                        Loader {
                            anchors.fill: parent
                            active: editorWin.showGuardCard
                            visible: active
                            sourceComponent: Component {
                                Item {
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: Math.round(Math.min(parent.width - 48, 460))
                                        height: Math.round(guardCol.implicitHeight + 36)
                                        radius: editorWin.rOuter
                                        color: editorWin.cBarBg
                                        border.width: 1
                                        border.color: editorWin.cWarnBorder55

                                        ColumnLayout {
                                            id: guardCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.margins: 18
                                            spacing: 10

                                            Text {
                                                text: "\uf071  Файл не открыт в микро-редакторе"
                                                textFormat: Text.PlainText
                                                color: Theme.uiWarning
                                                font.family: Theme.uiFontDisplay
                                                font.pixelSize: 14
                                                font.bold: true
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: editorWin.actTab ? (editorWin.actTab.name + " · " + editorWin.actTab.blockedReason) : ""
                                                textFormat: Text.PlainText
                                                color: editorWin.cText
                                                font.family: Theme.uiFontMono
                                                font.pixelSize: 11
                                                wrapMode: Text.WordWrap
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8
                                                BannerBtn {
                                                    label: "Открыть в VS Code"
                                                    accentColor: editorWin.cAccent
                                                    onTriggered: if (editorWin.actTab) EditorService.openInVsCode(editorWin.actTab.path)
                                                }
                                                BannerBtn {
                                                    label: "Открыть системно"
                                                    onTriggered: if (editorWin.actTab) EditorService.openSystemDefault(editorWin.actTab.path)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Empty State / Recent Files Start Screen (lazy)
                        Loader {
                            anchors.fill: parent
                            active: editorWin.showEmptyState
                            visible: active
                            sourceComponent: Component {
                                Item {
                                    id: emptyStateItem
                                    readonly property var topRecent: EditorService.recentFiles.slice(0, 6)

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        width: Math.round(Math.min(parent.width - 56, 520))
                                        spacing: 14

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text {
                                                text: "DEVX // CODE MICRO-EDITOR"
                                                textFormat: Text.PlainText
                                                color: editorWin.cAccent
                                                font.family: Theme.uiFontMono
                                                font.pixelSize: 11
                                                font.bold: true
                                                font.letterSpacing: 1.4
                                            }
                                            Text {
                                                text: "Перетащите файл сюда, выберите из недавних или создайте временный буфер"
                                                textFormat: Text.PlainText
                                                color: editorWin.cTextDim
                                                font.family: Theme.uiFontDisplay
                                                font.pixelSize: 12
                                                wrapMode: Text.WordWrap
                                                Layout.fillWidth: true
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8
                                            BannerBtn {
                                                label: "+ Новый временный файл"
                                                accentColor: editorWin.cAccent
                                                onTriggered: EditorService.openScratchTab("", "")
                                            }
                                            BannerBtn {
                                                label: "Открыть из буфера"
                                                onTriggered: EditorService.openFromClipboard()
                                            }
                                            BannerBtn {
                                                label: "Стиль и шрифт"
                                                onTriggered: editorWin.stylePickerOpen = true
                                            }
                                        }

                                        // Recent Files List
                                        Rectangle {
                                            visible: emptyStateItem.topRecent.length > 0
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: Math.round(Math.min(240, recentCol.implicitHeight + 16))
                                            radius: editorWin.rSmall
                                            color: editorWin.cBarBg
                                            border.width: 1
                                            border.color: editorWin.cBorder
                                            clip: true

                                            ColumnLayout {
                                                id: recentCol
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                anchors.margins: 8
                                                spacing: 3

                                                Text {
                                                    text: "НЕДАВНИЕ ФАЙЛЫ"
                                                    textFormat: Text.PlainText
                                                    color: editorWin.cTextDim
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    Layout.leftMargin: 4
                                                    Layout.bottomMargin: 2
                                                }

                                                Repeater {
                                                    model: emptyStateItem.topRecent
                                                    delegate: Rectangle {
                                                        id: recRow
                                                        required property var modelData
                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: 32
                                                        radius: editorWin.rSmall
                                                        color: recM.containsMouse ? editorWin.cAccentBg16 : "transparent"

                                                        RowLayout {
                                                            anchors.fill: parent
                                                            anchors.leftMargin: 8
                                                            anchors.rightMargin: 8
                                                            spacing: 8
                                                            Text {
                                                                text: recRow.modelData.name
                                                                textFormat: Text.PlainText
                                                                color: recM.containsMouse ? editorWin.cAccent : editorWin.cText
                                                                font.family: Theme.uiFontDisplay
                                                                font.pixelSize: 12
                                                                font.weight: Font.Medium
                                                            }
                                                            Text {
                                                                Layout.fillWidth: true
                                                                horizontalAlignment: Text.AlignRight
                                                                text: EditorService.shortenPath(recRow.modelData.path)
                                                                textFormat: Text.PlainText
                                                                color: editorWin.cTextDim
                                                                font.family: Theme.uiFontMono
                                                                font.pixelSize: 10
                                                                elide: Text.ElideMiddle
                                                            }
                                                        }
                                                        MouseArea {
                                                            id: recM
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: EditorService.openFile(recRow.modelData.path, 0)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        }

                        // Right Aged Parchment Panel ("BLUEPRINT & GIT GRAPH")
                        ForgeBlueprintPanel_UI {
                            visible: editorWin.effectiveRightPanel
                            Layout.fillHeight: true
                            Layout.preferredWidth: editorWin.effectiveRightPanel ? 256 : 0
                            editor: editorWin
                            gitCommits: editorWin.gitCommits
                            todoItems: editorWin.todoItems
                            z: 20
                        }
                    }

                    // 8. Bottom Status Bar (z: 30 — strictly above scrolled TextEdit hit-testing)
                    EditorStatusBar {
                        editor: editorWin
                        cursorLine: editorCanvas.cursorLine
                        cursorCol: editorCanvas.cursorCol
                        totalLines: editorCanvas.totalLines
                        z: 30
                    }
                }
            }

            // Floating Style & Syntax Theme Picker (lazy-loaded on first open)
            Loader {
                id: stylePickerLoader
                active: editorWin._stylePickerLoadedOnce || editorWin.stylePickerOpen
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 50
                anchors.rightMargin: 24
                width: 348
                height: surfaceCard.height
                z: 80
                sourceComponent: Component {
                    EditorStylePicker {
                        editor: editorWin
                    }
                }
            }

            // Drag & Drop Area (active only when editor is visible)
            DropArea {
                anchors.fill: parent
                enabled: EditorService.visible
                onEntered: (drag) => {
                    if (drag.hasUrls) editorWin.dropActive = true;
                }
                onExited: editorWin.dropActive = false
                onDropped: (drop) => {
                    editorWin.dropActive = false;
                    if (!drop.hasUrls) return;
                    editorWin.flushCanvasContent();
                    for (let i = 0; i < drop.urls.length; i++) {
                        const raw = String(drop.urls[i] || "");
                        if (raw) EditorService.openFile(raw, 0);
                    }
                }
            }

            // Visual Drop Overlay (lazy)
            Loader {
                anchors.fill: parent
                z: 90
                active: editorWin.dropActive
                sourceComponent: Component {
                    Rectangle {
                        color: editorWin.cAccentBg14
                        border.width: 2
                        border.color: editorWin.cAccent
                        radius: editorWin.rOuter
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "Отпустите файл для открытия"
                            textFormat: Text.PlainText
                            color: editorWin.cAccent
                            font.family: Theme.uiFontDisplay
                            font.pixelSize: 16
                            font.bold: true
                        }
                    }
                }
            }
        }
    }

    component BannerBtn: Rectangle {
        id: bBtn
        property string label: ""
        property color accentColor: "transparent"
        readonly property bool hasAccent: accentColor.a > 0.01
        signal triggered()

        height: 24
        width: Math.round(bTxt.implicitWidth + 16)
        radius: editorWin.rSmall
        color: bM.containsMouse
               ? (hasAccent ? Qt.alpha(accentColor, 0.30) : editorWin.cTextHover14)
               : (hasAccent ? Qt.alpha(accentColor, 0.18) : editorWin.cTextHover07)
        border.width: 1
        border.color: hasAccent ? Qt.alpha(accentColor, 0.72) : editorWin.cBorder

        Text {
            id: bTxt
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: bBtn.label
            textFormat: Text.PlainText
            renderType: Text.QtRendering
            color: bBtn.hasAccent ? bBtn.accentColor : editorWin.cText
            font.family: Theme.uiFontDisplay
            font.pixelSize: 11
            font.bold: bBtn.hasAccent
        }
        MouseArea {
            id: bM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: bBtn.triggered()
        }
    }
}
