pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // =========================================================================
    // [Core Service] DEVX STUDIO ROUTER — Unified Dispatcher & Nav Stack
    // - Routes files by double extensions, MIME & content to the right studio
    // - Manages return navStack (FileManager -> ArchiveStudio -> CodeEditor, etc.)
    // - Persists recentByStudio & sizeMode to ~/.config/quickshell/config/studio_state.json
    // - Strictly typed IPC (target: "studio")
    // =========================================================================

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string statePath: homeDir + "/.config/quickshell/config/studio_state.json"

    // --- Registry of all 7 Built-in Studios ---
    readonly property var studioDefs: [
        { id: "DataGrid",      name: "DataGrid",      shortName: "Данные",   icon: "\uf0ce", desc: "SQLite, CSV, TSV и табличный JSON",       peers: ["DataGrid", "SchemaEditor", "CodeEditor"] },
        { id: "SchemaEditor",  name: "SchemaEditor",  shortName: "Схема",    icon: "\uf0e8", desc: "Визуальный конструктор таблиц SQLite",    peers: ["DataGrid", "SchemaEditor"] },
        { id: "ArchiveStudio", name: "ArchiveStudio", shortName: "Архив",    icon: "\uf1c6", desc: "Менеджер .zip, .tar.*, .7z, .rar",        peers: ["ArchiveStudio"] },
        { id: "LogicEditor",   name: "LogicEditor",   shortName: "Логика",   icon: "\uf2db", desc: "Симулятор цифровых схем и вентилей",      peers: ["LogicEditor", "CodeEditor"] },
        { id: "DiagramEditor", name: "DiagramEditor", shortName: "Диаграмма",icon: "\uf542", desc: "Mermaid, PlantUML и Graphviz",            peers: ["DiagramEditor", "CodeEditor"] },
        { id: "FormulaEditor", name: "FormulaEditor", shortName: "Формула",  icon: "\uf661", desc: "Конструктор формул LaTeX и Typst",        peers: ["FormulaEditor", "CodeEditor"] },
        { id: "WidgetEditor",  name: "WidgetEditor",  shortName: "Виджеты",  icon: "\uf009", desc: "Визуальный конструктор виджетов Theme",   peers: ["WidgetEditor", "CodeEditor"] }
    ]

    // --- Active Studio & Window State ---
    property bool visible: false
    property bool dockOpen: false
    property string activeStudioId: ""
    property string activePath: ""
    property bool activeDirty: false
    property var activePayload: ({}) // optional extra params (e.g. archive packFiles, inline block from CodeEditor)
    property string sizeMode: "expanded" // "compact" | "expanded" | "max"
    property var sourceRect: ({ x: 0, y: 0, width: 0, height: 0 })

    // navStack entry: { sourceType: "filemanager"|"studio"|"editor", sourceId, path, returnDir, returnFilePath, sourceRect }
    property var navStack: []
    property var recentByStudio: ({}) // studioId -> [{ path, name, ts }]
    property bool _stateLoaded: false

    // --- Signals for StudioShell, FileManager, CodeEditor, DesktopWidgets ---
    signal morphOpenRequested()
    signal morphCloseRequested()
    signal returnToFileManagerRequested(string dirPath, string filePath)
    signal applyCodeEditorBlockRequested(string newText, int startIdx, int endIdx)
    signal toggleWidgetsEditModeRequested()
    signal saveActiveStudioRequested()
    signal undoActiveStudioRequested()
    signal redoActiveStudioRequested()
    signal statusMessageEmitted(string msg, bool isErr)

    // =========================================================================
    // IPC HANDLER (target: "studio" — explicit types on all args & returns)
    // =========================================================================
    property IpcHandler ipc: IpcHandler {
        target: "studio"
        function open(path: string): void { root.open(path); }
        function openWith(studioId: string, path: string): void { root.openWith(studioId, path); }
        function toggle(studioId: string): void { root.toggleStudio(studioId); }
        function toggleDock(): void { root.dockOpen = !root.dockOpen; }
        function cycleSize(): void { root.cycleSizeMode(); }
        function close(): void { root.closeStudio(); }
    }

    // =========================================================================
    // PATH & FORMAT ROUTING HELPERS
    // =========================================================================
    function normalizePath(raw) {
        let p = String(raw || "").trim();
        if (!p) return "";
        if (p.startsWith("file://")) {
            try { p = decodeURIComponent(p.slice(7)); } catch (e) { p = p.slice(7); }
        }
        if (p === "~") return homeDir;
        if (p.startsWith("~/")) return homeDir + p.slice(1);
        return p;
    }

    function baseName(p) {
        if (!p) return "";
        let idx = p.lastIndexOf("/");
        return idx >= 0 ? p.slice(idx + 1) : p;
    }

    function shortenPath(p) {
        if (!p) return "Новый холст";
        if (homeDir && p.startsWith(homeDir + "/")) return "~" + p.slice(homeDir.length);
        if (homeDir && p === homeDir) return "~";
        return p;
    }

    function studioMeta(id) {
        for (let i = 0; i < studioDefs.length; i++) {
            if (studioDefs[i].id === id) return studioDefs[i];
        }
        if (id === "CodeEditor") {
            return { id: "CodeEditor", name: "CodeEditor", shortName: "Код", icon: "\uf121", desc: "Микро-редактор кода", peers: [] };
        }
        return null;
    }

    function isArchiveName(lowName) {
        return lowName.endsWith(".zip") || lowName.endsWith(".tar") ||
               lowName.endsWith(".tar.gz") || lowName.endsWith(".tgz") ||
               lowName.endsWith(".tar.xz") || lowName.endsWith(".txz") ||
               lowName.endsWith(".tar.bz2") || lowName.endsWith(".tbz2") ||
               lowName.endsWith(".tar.zst") || lowName.endsWith(".tzst") ||
               lowName.endsWith(".7z") || lowName.endsWith(".rar");
    }

    // Fast synchronous compatibility list for FileManager Hover Action Pill & Routing
    // Returns { defaultId, options: [{ id, label, icon, action }] }
    function routeOptionsForFile(filePath, category, fileSize) {
        let p = normalizePath(filePath);
        if (!p) return { defaultId: "", options: [] };
        let low = baseName(p).toLowerCase();
        let lowPath = p.toLowerCase();
        let sz = Number(fileSize) || 0;

        // 1. SQLite Databases
        if (low.endsWith(".db") || low.endsWith(".sqlite") || low.endsWith(".sqlite3")) {
            return {
                defaultId: "DataGrid",
                options: [
                    { id: "DataGrid",     label: "DataGrid",     icon: "\uf0ce", action: "studio" },
                    { id: "SchemaEditor", label: "SchemaEditor", icon: "\uf0e8", action: "studio" }
                ]
            };
        }

        // 2. CSV / TSV
        if (low.endsWith(".csv") || low.endsWith(".tsv")) {
            let opts = [{ id: "DataGrid", label: "DataGrid", icon: "\uf0ce", action: "studio" }];
            if (sz <= 0 || sz <= 1572864) {
                opts.push({ id: "CodeEditor", label: "CodeEditor", icon: "\uf121", action: "editor" });
            }
            return { defaultId: "DataGrid", options: opts };
        }

        // 3. Archives (double extensions handled before generic ext)
        if (isArchiveName(low)) {
            return {
                defaultId: "ArchiveStudio",
                options: [
                    { id: "ArchiveStudio", label: "ArchiveStudio", icon: "\uf1c6", action: "studio" },
                    { id: "ExtractHere",   label: "Извлечь сюда",  icon: "\uf090", action: "extract_here" }
                ]
            };
        }

        // 4. Logic Circuits (.logic.json)
        if (low.endsWith(".logic.json")) {
            return {
                defaultId: "LogicEditor",
                options: [
                    { id: "LogicEditor", label: "LogicEditor", icon: "\uf2db", action: "studio" },
                    { id: "CodeEditor",  label: "CodeEditor",  icon: "\uf121", action: "editor" }
                ]
            };
        }

        // 5. Diagrams (.mmd, .mermaid, .puml, .plantuml, .dot, .gv)
        if (low.endsWith(".mmd") || low.endsWith(".mermaid") ||
            low.endsWith(".puml") || low.endsWith(".plantuml") ||
            low.endsWith(".dot") || low.endsWith(".gv")) {
            return {
                defaultId: "DiagramEditor",
                options: [
                    { id: "DiagramEditor", label: "DiagramEditor", icon: "\uf542", action: "studio" },
                    { id: "CodeEditor",    label: "CodeEditor",    icon: "\uf121", action: "editor" }
                ]
            };
        }

        // 6. Formulas (.math.json, .tex, .typ)
        if (low.endsWith(".math.json") || low.endsWith(".tex") || low.endsWith(".typ")) {
            let isSnippet = low.endsWith(".math.json") || (sz > 0 && sz <= 4096);
            return {
                defaultId: isSnippet ? "FormulaEditor" : "CodeEditor",
                options: [
                    { id: "FormulaEditor", label: "FormulaEditor", icon: "\uf661", action: "studio" },
                    { id: "CodeEditor",    label: "CodeEditor",    icon: "\uf121", action: "editor" }
                ]
            };
        }

        // 7. Widgets (.widget.json or .qml inside components/Widgets/)
        if (low.endsWith(".widget.json") || (low.endsWith(".qml") && lowPath.indexOf("/components/widgets/") !== -1)) {
            return {
                defaultId: low.endsWith(".widget.json") ? "WidgetEditor" : "CodeEditor",
                options: [
                    { id: "WidgetEditor", label: "WidgetEditor", icon: "\uf009", action: "studio" },
                    { id: "CodeEditor",   label: "CodeEditor",   icon: "\uf121", action: "editor" }
                ]
            };
        }

        // 8. JSON (offer DataGrid + CodeEditor; open() probes if tabular array)
        if (low.endsWith(".json")) {
            return {
                defaultId: "CodeEditor",
                options: [
                    { id: "CodeEditor", label: "CodeEditor", icon: "\uf121", action: "editor" },
                    { id: "DataGrid",   label: "DataGrid",   icon: "\uf0ce", action: "studio" }
                ]
            };
        }

        // 9. Standard editable text/code files -> CodeEditor
        if (EditorService.isLikelyEditableFile(p, category)) {
            return {
                defaultId: "CodeEditor",
                options: [
                    { id: "CodeEditor", label: "CodeEditor", icon: "\uf121", action: "editor" }
                ]
            };
        }

        return { defaultId: "", options: [] };
    }

    function hasStudioRoute(filePath, category, fileSize) {
        let r = routeOptionsForFile(filePath, category, fileSize);
        return r.defaultId !== "" && r.defaultId !== "CodeEditor";
    }

    // =========================================================================
    // PERSISTENCE (~/.config/quickshell/config/studio_state.json)
    // =========================================================================
    property Timer saveStateTimer: Timer {
        interval: 160
        repeat: false
        onTriggered: root._writeStateNow()
    }

    function scheduleStateSave() {
        if (!_stateLoaded) return;
        saveStateTimer.restart();
    }

    function _writeStateNow() {
        let payload = JSON.stringify({
            sizeMode: sizeMode,
            recentByStudio: recentByStudio
        }, null, 2);
        saveStateProc.command = [
            "python3", "-c",
            "import os, sys, tempfile\n" +
            "p, data = sys.argv[1], sys.argv[2]\n" +
            "d = os.path.dirname(p)\n" +
            "os.makedirs(d, exist_ok=True)\n" +
            "fd, tmp = tempfile.mkstemp(dir=d, prefix='.studio_state_')\n" +
            "with os.fdopen(fd, 'w', encoding='utf-8') as f: f.write(data)\n" +
            "os.replace(tmp, p)\n",
            statePath, payload
        ];
        saveStateProc.running = false;
        saveStateProc.running = true;
    }

    property Process saveStateProc: Process {}

    onSizeModeChanged: scheduleStateSave()

    property FileView stateFileView: FileView {
        path: root.statePath
        blockLoading: false
        onLoaded: {
            try {
                let d = JSON.parse((text() || "").trim() || "{}");
                if (d.sizeMode === "compact" || d.sizeMode === "expanded" || d.sizeMode === "max") {
                    root.sizeMode = d.sizeMode;
                }
                if (d.recentByStudio && typeof d.recentByStudio === "object") {
                    root.recentByStudio = d.recentByStudio;
                }
            } catch (e) {}
            root._stateLoaded = true;
        }
        onLoadFailed: {
            root._stateLoaded = true;
        }
    }

    function recordRecent(studioId, filePath) {
        if (!studioId || !filePath) return;
        let map = Object.assign({}, recentByStudio || {});
        let prev = Array.isArray(map[studioId]) ? map[studioId] : [];
        let next = [{ path: filePath, name: baseName(filePath), ts: Date.now() }];
        for (let i = 0; i < prev.length; i++) {
            if (prev[i] && prev[i].path !== filePath) next.push(prev[i]);
            if (next.length >= 10) break;
        }
        map[studioId] = next;
        recentByStudio = map;
        scheduleStateSave();
    }

    function recentsFor(studioId) {
        if (!recentByStudio || !Array.isArray(recentByStudio[studioId])) return [];
        return recentByStudio[studioId];
    }

    // =========================================================================
    // OPENING, NAVIGATION STACK & MORPH TRANSITIONS
    // =========================================================================
    property var _pendingOpenCtx: null

    function open(rawPath) {
        let absPath = normalizePath(rawPath);
        if (!absPath) {
            dockOpen = !dockOpen;
            return;
        }
        let r = routeOptionsForFile(absPath, "", 0);
        // For .json files, quickly probe whether it's a tabular array of objects
        if (absPath.toLowerCase().endsWith(".json") && !absPath.toLowerCase().endsWith(".logic.json") && !absPath.toLowerCase().endsWith(".math.json") && !absPath.toLowerCase().endsWith(".widget.json")) {
            _pendingOpenCtx = { path: absPath, fromFm: false, rect: null, dir: "" };
            jsonProbeProc.command = [
                "python3", "-c",
                "import json, sys\n" +
                "try:\n" +
                "    with open(sys.argv[1], 'r', encoding='utf-8', errors='ignore') as f:\n" +
                "        raw = f.read(131072)\n" +
                "    data = json.loads(raw)\n" +
                "    is_tab = isinstance(data, list) and len(data) > 0 and all(isinstance(x, dict) for x in data[:20])\n" +
                "    print('TABULAR' if is_tab else 'PLAIN')\n" +
                "except Exception:\n" +
                "    print('PLAIN')\n",
                absPath
            ];
            jsonProbeProc.running = false;
            jsonProbeProc.running = true;
            return;
        }
        if (r.defaultId === "CodeEditor" || r.defaultId === "") {
            EditorService.openFile(absPath, 0);
            return;
        }
        openWith(r.defaultId, absPath);
    }

    property Process jsonProbeProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                let ctx = root._pendingOpenCtx;
                root._pendingOpenCtx = null;
                if (!ctx) return;
                let isTab = (text || "").trim() === "TABULAR";
                if (isTab) {
                    if (ctx.fromFm) root.openStudioFromFileManager("DataGrid", ctx.path, ctx.rect, ctx.dir);
                    else root.openWith("DataGrid", ctx.path);
                } else {
                    if (ctx.fromFm) EditorService.openFromFileManager(ctx.path, ctx.rect, ctx.dir);
                    else EditorService.openFile(ctx.path, 0);
                }
            }
        }
    }

    function openWith(studioId, rawPath) {
        let absPath = normalizePath(rawPath);
        dockOpen = false;
        if (studioId === "CodeEditor") {
            if (visible && activeStudioId !== "") {
                // Push current studio onto navStack before switching to CodeEditor
                let stack = navStack.slice();
                stack.push({
                    sourceType: "studio",
                    sourceId: activeStudioId,
                    path: activePath,
                    returnDir: "",
                    returnFilePath: "",
                    sourceRect: sourceRect
                });
                navStack = stack;
                visible = false;
            }
            EditorService.openFile(absPath, 0);
            return;
        }
        if (!studioMeta(studioId)) return;

        // If switching between sibling studios (e.g. DataGrid <-> SchemaEditor) on the same file, keep smooth continuity
        let wasVisible = visible;
        activeStudioId = studioId;
        activePath = absPath;
        activeDirty = false;
        activePayload = {};
        if (absPath) recordRecent(studioId, absPath);
        visible = true;
        if (!wasVisible) {
            sourceRect = { x: 0, y: 0, width: 0, height: 0 };
            morphOpenRequested();
        }
    }

    function openPackArchive(filePaths) {
        dockOpen = false;
        activeStudioId = "ArchiveStudio";
        activePath = "";
        activeDirty = false;
        activePayload = { mode: "pack", files: filePaths || [] };
        sourceRect = { x: 0, y: 0, width: 0, height: 0 };
        visible = true;
        morphOpenRequested();
    }

    function openSmartFromFileManager(rawPath, category, fileSize, rect, dirPath) {
        let absPath = normalizePath(rawPath);
        if (!absPath) return false;
        let low = baseName(absPath).toLowerCase();
        // Probe generic .json files to decide DataGrid (tabular) vs CodeEditor
        if (low.endsWith(".json") && !low.endsWith(".logic.json") && !low.endsWith(".math.json") && !low.endsWith(".widget.json")) {
            _pendingOpenCtx = { path: absPath, fromFm: true, rect: rect || { x: 0, y: 0, width: 0, height: 0 }, dir: dirPath || "" };
            jsonProbeProc.command = [
                "python3", "-c",
                "import json, sys\n" +
                "try:\n" +
                "    with open(sys.argv[1], 'r', encoding='utf-8', errors='ignore') as f:\n" +
                "        raw = f.read(131072)\n" +
                "    data = json.loads(raw)\n" +
                "    is_tab = isinstance(data, list) and len(data) > 0 and all(isinstance(x, dict) for x in data[:20])\n" +
                "    print('TABULAR' if is_tab else 'PLAIN')\n" +
                "except Exception:\n" +
                "    print('PLAIN')\n",
                absPath
            ];
            jsonProbeProc.running = false;
            jsonProbeProc.running = true;
            return true;
        }
        let r = routeOptionsForFile(absPath, category, fileSize);
        if (r.defaultId !== "" && r.defaultId !== "CodeEditor") {
            openStudioFromFileManager(r.defaultId, absPath, rect, dirPath);
            return true;
        }
        return false;
    }

    function openStudioFromFileManager(studioId, rawPath, rect, dirPath) {
        let absPath = normalizePath(rawPath);
        dockOpen = false;
        if (studioId === "CodeEditor") {
            EditorService.openFromFileManager(absPath, rect, dirPath);
            return;
        }
        let stack = navStack.slice();
        stack.push({
            sourceType: "filemanager",
            sourceId: "FileManager",
            path: absPath,
            returnDir: dirPath || "",
            returnFilePath: absPath,
            sourceRect: rect || { x: 0, y: 0, width: 0, height: 0 }
        });
        navStack = stack;
        sourceRect = rect || { x: 0, y: 0, width: 0, height: 0 };
        activeStudioId = studioId;
        activePath = absPath;
        activeDirty = false;
        activePayload = {};
        if (absPath) recordRecent(studioId, absPath);
        visible = true;
        morphOpenRequested();
    }

    function openBlockFromCodeEditor(studioId, blockText, lang, startIdx, endIdx, rect) {
        dockOpen = false;
        let stack = navStack.slice();
        stack.push({
            sourceType: "editor",
            sourceId: "CodeEditor",
            path: EditorService.activeTab ? EditorService.activeTab.path : "",
            returnDir: "",
            returnFilePath: "",
            sourceRect: rect || { x: 0, y: 0, width: 0, height: 0 }
        });
        navStack = stack;
        sourceRect = rect || { x: 0, y: 0, width: 0, height: 0 };
        activeStudioId = studioId;
        activePath = "";
        activeDirty = false;
        activePayload = {
            fromCodeEditor: true,
            blockText: blockText || "",
            lang: lang || "",
            startIdx: startIdx,
            endIdx: endIdx
        };
        EditorService.visible = false;
        visible = true;
        morphOpenRequested();
    }

    function applyBlockBack(newText) {
        if (!activePayload || !activePayload.fromCodeEditor) return;
        let s = activePayload.startIdx;
        let e = activePayload.endIdx;
        activeDirty = false;
        goBack();
        applyCodeEditorBlockRequested(newText, s, e);
    }

    function switchPeerStudio(peerId) {
        if (!peerId || peerId === activeStudioId) return;
        if (peerId === "CodeEditor") {
            let p = activePath;
            let sr = sourceRect;
            let stack = navStack.slice();
            stack.push({
                sourceType: "studio",
                sourceId: activeStudioId,
                path: activePath,
                returnDir: "",
                returnFilePath: "",
                sourceRect: sr
            });
            navStack = stack;
            visible = false;
            EditorService.openFile(p, 0);
            return;
        }
        activeStudioId = peerId;
        activeDirty = false;
        if (activePath) recordRecent(peerId, activePath);
    }

    function toggleStudio(studioId) {
        if (!studioId) {
            dockOpen = !dockOpen;
            return;
        }
        if (visible && activeStudioId === studioId) {
            closeStudio();
            return;
        }
        openWith(studioId, "");
    }

    function cycleSizeMode() {
        if (sizeMode === "compact") sizeMode = "expanded";
        else if (sizeMode === "expanded") sizeMode = "max";
        else sizeMode = "compact";
    }

    function toggleMaxMode() {
        sizeMode = (sizeMode === "max") ? "expanded" : "max";
    }

    // Safe quick-extract archive right next to it (from FileManager Hover Pill)
    function extractArchiveHere(archivePath) {
        let absPath = normalizePath(archivePath);
        if (!absPath) return;
        extractQuickProc.command = [
            "python3",
            Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_peek.py",
            "--extract-safe", absPath
        ];
        extractQuickProc.running = false;
        extractQuickProc.running = true;
    }

    property Process extractQuickProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                let msg = (text || "").trim();
                if (msg) root.statusMessageEmitted(msg, msg.startsWith("ERR:"));
            }
        }
    }

    function goBack() {
        if (navStack.length === 0) {
            closeStudio();
            return;
        }
        morphCloseRequested();
    }

    function closeStudio() {
        if (!visible) return;
        navStack = [];
        morphCloseRequested();
    }

    function completeMorphClose() {
        visible = false;
        if (navStack.length === 0) return;
        let stack = navStack.slice();
        let entry = stack.pop();
        navStack = stack;
        if (!entry) return;
        if (entry.sourceType === "filemanager") {
            returnToFileManagerRequested(entry.returnDir || "", entry.returnFilePath || "");
        } else if (entry.sourceType === "editor") {
            EditorService.visible = true;
            EditorService.morphOpenRequested();
            EditorService.focusEditorRequested();
        } else if (entry.sourceType === "studio" && entry.sourceId) {
            activeStudioId = entry.sourceId;
            activePath = entry.path || "";
            sourceRect = entry.sourceRect || { x: 0, y: 0, width: 0, height: 0 };
            visible = true;
            morphOpenRequested();
        }
    }

    Component.onCompleted: {
        stateFileView.reload();
    }
}
