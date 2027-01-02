pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Singleton {
    id: root

    // =========================================================================
    // [Core Service] DEVX CODE EDITOR SERVICE (Singleton)
    // - Multi-tab text buffers with atomic FileView writes & self-reload guard
    // - Size (>1.5 MB) & binary MIME guard + Read-Only / pkexec tee save flow
    // - Persistent style preset, syntax theme, typography & recentFiles JSON
    // - Seamless FileManager morph state & strictly-typed IPC (target: "editor")
    // =========================================================================

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string statePath: homeDir + "/.config/quickshell/config/editor_state.json"
    readonly property int maxFileBytes: 1572864 // 1.5 MB guard

    // --- Window & Morph State ---
    property bool visible: false
    property string sizeMode: "expanded" // "compact" | "expanded" | "max"
    property bool openedFromFileManager: false
    property string returnDir: ""
    property string returnFilePath: ""
    property var sourceRect: ({ x: 0, y: 0, width: 0, height: 0 })
    property bool morphReversePending: false

    // --- Tabs & Active Buffer State ---
    // Tab object shape:
    // { id, path, name, content, savedContent, isDirty, isReadOnly, isScratch,
    //   language, manualLanguage, cursorPos, scrollY, fileSize,
    //   externalChanged, blockedReason, blockedMime }
    property var tabs: []
    property int activeTabIndex: -1
    property var activeTab: null
    property bool _syncingActiveTab: false
    property string _activeFileViewPath: ""

    function _syncActiveState() {
        if (_syncingActiveTab) return;
        _syncingActiveTab = true;
        let t = (activeTabIndex >= 0 && activeTabIndex < tabs.length) ? tabs[activeTabIndex] : null;
        if (activeTab !== t) activeTab = t;
        let nextPath = (t && !t.isScratch && t.blockedReason === "") ? t.path : "";
        if (_activeFileViewPath !== nextPath) _activeFileViewPath = nextPath;
        _syncingActiveTab = false;
    }

    onTabsChanged: _syncActiveState()
    onActiveTabIndexChanged: _syncActiveState()
    property int bufferVersion: 0 // bumped when active tab content is loaded/reloaded programmatically

    // --- Recent Files & Persisted Editor Preferences ---
    property var recentFiles: [] // [{ path, name, ts }]
    property string stylePreset: "devx" // "devx" | "oled" | "hud" | "glass" | "soft"
    property string syntaxTheme: "auto" // "auto" or KSyntaxHighlighting theme name
    property string fontFamily: "JetBrainsMono Nerd Font"
    property int fontSize: 13
    property int tabWidth: 4
    property bool wordWrap: false
    property var installedMonoFonts: ["JetBrainsMono Nerd Font", "JetBrainsMonoNL Nerd Font", "Adwaita Mono", "DejaVu Sans Mono", "Monospace"]

    // --- Syntax Highlighting Availability (set by SyntaxHighlighterBridge_UX Loader) ---
    property bool syntaxHighlightingAvailable: false
    property var availableSyntaxThemes: []
    property var availableSyntaxDefs: []

    // --- Status & Inline Prompts ---
    property string statusMessage: ""
    property bool statusIsError: false
    property int pendingGotoLine: 0
    property int pendingGotoSeq: 0
    property bool isSaving: false
    property bool _selfSaveGuard: false
    property bool _stateLoaded: false
    property int _nextTabId: 1
    property string _pendingSavePath: ""
    property string _pendingSaveContent: ""
    property int _pendingSaveTabId: -1
    property var _pendingArchiveCtx: null

    // --- Signals for Shell / FileManager / Overlay ---
    signal requestFileManagerCheckForToggle()
    signal returnToFileManagerRequested(string dirPath, string filePath)
    signal morphOpenRequested()
    signal morphCloseRequested()
    signal focusEditorRequested()
    signal promptPkexecSave(string filePath)
    signal promptArchiveSync(var tabObj)

    // =========================================================================
    // IPC HANDLER (target: "editor" — explicit types on all arguments & returns)
    // =========================================================================
    property IpcHandler ipc: IpcHandler {
        target: "editor"
        function toggle(): void { root.smartToggle(); }
        function open(path: string): void { root.openFile(path, 0); }
        function openAt(path: string, line: int): void { root.openFile(path, line); }
        function cycleSize(): void {
            if (!Theme.isSlotEnabled("CodeEditor")) return;
            root.cycleSizeMode();
        }
        function setMode(mode: string): void {
            if (!Theme.isSlotEnabled("CodeEditor")) return;
            root.setSizeMode(mode);
        }
        function close(): void { root.requestHide(); }
    }

    // =========================================================================
    // PATH & TEXT FILE HELPERS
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

    function shortenPath(p) {
        if (!p) return "Untitled";
        if (homeDir && p.startsWith(homeDir + "/")) return "~" + p.slice(homeDir.length);
        if (homeDir && p === homeDir) return "~";
        return p;
    }

    function baseName(p) {
        if (!p) return "Untitled";
        let idx = p.lastIndexOf("/");
        return idx >= 0 ? p.slice(idx + 1) : p;
    }

    function formatBytes(bytes) {
        let b = Number(bytes) || 0;
        if (b < 1024) return b + " B";
        if (b < 1048576) return (b / 1024).toFixed(1) + " KB";
        return (b / 1048576).toFixed(2) + " MB";
    }

    readonly property var _binaryExts: ({
        "png": 1, "jpg": 1, "jpeg": 1, "webp": 1, "gif": 1, "bmp": 1, "ico": 1, "tiff": 1, "avif": 1, "heic": 1,
        "mp4": 1, "mkv": 1, "webm": 1, "avi": 1, "mov": 1, "flv": 1, "wmv": 1, "m4v": 1,
        "mp3": 1, "flac": 1, "wav": 1, "ogg": 1, "opus": 1, "m4a": 1, "aac": 1, "wma": 1,
        "pdf": 1, "doc": 1, "docx": 1, "xls": 1, "xlsx": 1, "ppt": 1, "pptx": 1, "odt": 1,
        "zip": 1, "tar": 1, "gz": 1, "bz2": 1, "xz": 1, "zst": 1, "7z": 1, "rar": 1, "iso": 1, "img": 1,
        "so": 1, "o": 1, "a": 1, "bin": 1, "exe": 1, "dll": 1, "pyc": 1, "class": 1, "wasm": 1, "db": 1, "sqlite": 1, "ttf": 1, "otf": 1, "woff": 1, "woff2": 1
    })

    readonly property var _textExts: ({
        "qml": "QML", "js": "JavaScript", "mjs": "JavaScript", "cjs": "JavaScript", "ts": "TypeScript", "tsx": "TypeScript React (TSX)", "jsx": "JavaScript React (JSX)",
        "lua": "Lua", "py": "Python", "sh": "Bash", "bash": "Bash", "zsh": "Zsh", "fish": "Fish",
        "json": "JSON", "jsonc": "JSON", "toml": "TOML", "yaml": "YAML", "yml": "YAML", "ini": "INI Files", "conf": "INI Files", "cfg": "INI Files", "env": "Bash",
        "c": "C", "h": "C", "cpp": "C++", "cc": "C++", "cxx": "C++", "hpp": "C++", "rs": "Rust", "go": "Go", "java": "Java", "kt": "Kotlin", "cs": "C#",
        "css": "CSS", "scss": "SCSS", "less": "Less", "html": "HTML", "htm": "HTML", "xml": "XML", "svg": "XML",
        "md": "Markdown", "markdown": "Markdown", "txt": "Normal", "log": "Normal", "csv": "Normal", "sql": "SQL",
        "dockerfile": "Dockerfile", "makefile": "Makefile", "cmake": "CMake", "nix": "Nix", "vim": "Vim", "desktop": "Desktop", "service": "INI Files", "rules": "JavaScript", "kbd": "Lisp"
    })

    function isLikelyEditableFile(filePath, category) {
        if (!filePath) return false;
        let cat = String(category || "").toLowerCase();
        if (cat === "dir" || cat === "image" || cat === "video" || cat === "audio" || cat === "archive" || cat === "pdf") {
            return false;
        }
        if (cat === "code" || cat === "text") return true;
        let name = baseName(filePath).toLowerCase();
        if (name === "makefile" || name === "dockerfile" || name === "cmakelists.txt" ||
            name === "qmldir" || name === "license" || name === "readme" ||
            name === ".bashrc" || name === ".zshrc" || name === ".gitignore" || name === ".env") {
            return true;
        }
        let dot = name.lastIndexOf(".");
        if (dot > 0 && dot < name.length - 1) {
            let ext = name.slice(dot + 1);
            if (_binaryExts[ext]) return false;
            if (_textExts[ext]) return true;
        }
        return false;
    }

    function guessLanguageFromName(fileName) {
        let low = String(fileName || "").toLowerCase();
        if (low === "makefile") return "Makefile";
        if (low === "dockerfile") return "Dockerfile";
        if (low === "cmakelists.txt") return "CMake";
        if (low === "qmldir") return "INI Files";
        if (low === ".bashrc" || low === ".zshrc" || low === ".profile") return "Bash";
        let dot = low.lastIndexOf(".");
        if (dot > 0 && dot < low.length - 1) {
            let ext = low.slice(dot + 1);
            if (_textExts[ext]) return _textExts[ext];
        }
        return "Normal";
    }

    function commentPrefixForLang(lang) {
        let l = String(lang || "").toLowerCase();
        if (l.indexOf("lua") !== -1 || l.indexOf("sql") !== -1 || l.indexOf("haskell") !== -1) return { pre: "-- ", suf: "" };
        if (l.indexOf("python") !== -1 || l.indexOf("bash") !== -1 || l.indexOf("shell") !== -1 ||
            l.indexOf("zsh") !== -1 || l.indexOf("fish") !== -1 || l.indexOf("yaml") !== -1 ||
            l.indexOf("toml") !== -1 || l.indexOf("ini") !== -1 || l.indexOf("conf") !== -1 ||
            l.indexOf("cmake") !== -1 || l.indexOf("make") !== -1 || l.indexOf("docker") !== -1 ||
            l.indexOf("nix") !== -1 || l.indexOf("desktop") !== -1) return { pre: "# ", suf: "" };
        if (l.indexOf("html") !== -1 || l.indexOf("xml") !== -1 || l.indexOf("markdown") !== -1) return { pre: "<!-- ", suf: " -->" };
        if (l.indexOf("css") !== -1 && l.indexOf("scss") === -1) return { pre: "/* ", suf: " */" };
        return { pre: "// ", suf: "" };
    }

    // =========================================================================
    // STATUS NOTIFICATIONS
    // =========================================================================
    property Timer statusClearTimer: Timer {
        interval: 3200
        repeat: false
        onTriggered: {
            root.statusMessage = "";
            root.statusIsError = false;
        }
    }

    function setStatus(msg, isErr) {
        statusMessage = msg || "";
        statusIsError = !!isErr;
        if (msg) statusClearTimer.restart();
        else statusClearTimer.stop();
    }

    // =========================================================================
    // PERSISTENT STATE (~/.config/quickshell/config/editor_state.json)
    // =========================================================================
    property Timer saveStateTimer: Timer {
        interval: 180
        repeat: false
        onTriggered: root._writeStateNow()
    }

    function scheduleStateSave() {
        if (!_stateLoaded) return;
        saveStateTimer.restart();
    }

    function _writeStateNow() {
        let payload = JSON.stringify({
            stylePreset: stylePreset,
            syntaxTheme: syntaxTheme,
            fontFamily: fontFamily,
            fontSize: Math.round(fontSize),
            tabWidth: tabWidth,
            wordWrap: wordWrap,
            sizeMode: sizeMode,
            recentFiles: recentFiles.slice(0, 16)
        }, null, 2);
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && TMP=\"${1}.tmp.$$\" && printf '%s\n' \"$2\" > \"$TMP\" && mv -f \"$TMP\" \"$1\"",
            "sh", statePath, payload
        ]);
    }

    onStylePresetChanged: scheduleStateSave()
    onSyntaxThemeChanged: scheduleStateSave()
    onFontFamilyChanged: scheduleStateSave()
    onFontSizeChanged: scheduleStateSave()
    onTabWidthChanged: scheduleStateSave()
    onWordWrapChanged: scheduleStateSave()
    onSizeModeChanged: scheduleStateSave()

    property FileView stateFileView: FileView {
        path: root.statePath
        blockLoading: false
        onLoaded: {
            try {
                let d = JSON.parse((text() || "").trim() || "{}");
                if (typeof d.stylePreset === "string" && d.stylePreset !== "") root.stylePreset = d.stylePreset;
                if (typeof d.syntaxTheme === "string" && d.syntaxTheme !== "") root.syntaxTheme = d.syntaxTheme;
                if (typeof d.fontFamily === "string" && d.fontFamily !== "") root.fontFamily = d.fontFamily;
                if (typeof d.fontSize === "number") root.fontSize = Math.max(9, Math.min(28, Math.round(d.fontSize)));
                if (d.tabWidth === 2 || d.tabWidth === 4) root.tabWidth = d.tabWidth;
                if (typeof d.wordWrap === "boolean") root.wordWrap = d.wordWrap;
                if (d.sizeMode === "compact" || d.sizeMode === "expanded" || d.sizeMode === "max") root.sizeMode = d.sizeMode;
                if (Array.isArray(d.recentFiles)) root.recentFiles = d.recentFiles.slice(0, 16);
            } catch (e) {}
            root._stateLoaded = true;
        }
        onLoadFailed: {
            root._stateLoaded = true;
        }
    }

    function recordRecentFile(filePath) {
        if (!filePath) return;
        let next = [{ path: filePath, name: baseName(filePath), ts: Date.now() }];
        for (let i = 0; i < recentFiles.length; i++) {
            if (recentFiles[i] && recentFiles[i].path !== filePath) {
                next.push(recentFiles[i]);
            }
            if (next.length >= 16) break;
        }
        recentFiles = next;
        scheduleStateSave();
    }

    // --- Discover Installed Monospace Fonts ---
    property Process fontScanProc: Process {
        command: ["sh", "-c", "fc-list :spacing=100 family 2>/dev/null | sed 's/,.*//' | sort -u | head -n 24"]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = (text || "").trim().split("\n");
                let out = [];
                let seen = {};
                const preferred = ["JetBrainsMono Nerd Font", "JetBrainsMonoNL Nerd Font", "JetBrains Mono", "Fira Code", "Cascadia Code", "Adwaita Mono", "DejaVu Sans Mono", "Monospace"];
                for (let i = 0; i < lines.length; i++) {
                    let f = lines[i].trim();
                    if (f && !seen[f]) {
                        seen[f] = true;
                        out.push(f);
                    }
                }
                if (!seen["Monospace"]) out.push("Monospace");
                // Sort preferred fonts to the top
                out.sort((a, b) => {
                    let ia = preferred.indexOf(a);
                    let ib = preferred.indexOf(b);
                    if (ia !== -1 && ib !== -1) return ia - ib;
                    if (ia !== -1) return -1;
                    if (ib !== -1) return 1;
                    return a.localeCompare(b);
                });
                if (out.length > 0) root.installedMonoFonts = out;
            }
        }
    }

    // =========================================================================
    // WINDOW VISIBILITY, SIZE MODES & FILEMANAGER MORPH
    // =========================================================================
    function smartToggle() {
        if (visible) {
            requestHide();
            return;
        }
        if (!Theme.isSlotEnabled("CodeEditor")) {
            console.info("[StylePack] Slot disabled in active style: CodeEditor");
            return;
        }
        // Let shell.qml check if FileManager is currently open on an editable file
        requestFileManagerCheckForToggle();
    }

    function finishSmartToggleNoFm() {
        if (!Theme.isSlotEnabled("CodeEditor")) {
            console.info("[StylePack] Slot disabled in active style: CodeEditor");
            return;
        }
        openedFromFileManager = false;
        sourceRect = { x: 0, y: 0, width: 0, height: 0 };
        visible = true;
        morphOpenRequested();
        focusEditorRequested();
    }

    function openFromFileManager(filePath, rect, dirPath) {
        if (!Theme.isSlotEnabled("CodeEditor")) {
            console.info("[StylePack] Slot disabled in active style: CodeEditor");
            return;
        }
        openedFromFileManager = true;
        returnDir = dirPath || "";
        returnFilePath = normalizePath(filePath);
        sourceRect = rect || { x: 0, y: 0, width: 0, height: 0 };
        sizeMode = "expanded";
        visible = true;
        morphOpenRequested();
        openFile(filePath, 0);
    }

    function returnToFileManager() {
        if (!openedFromFileManager) {
            visible = false;
            return;
        }
        morphReversePending = true;
        morphCloseRequested();
    }

    function completeMorphClose() {
        let shouldReturn = morphReversePending && openedFromFileManager;
        let dir = returnDir;
        let file = returnFilePath;
        morphReversePending = false;
        openedFromFileManager = false;
        visible = false;
        if (shouldReturn) {
            returnToFileManagerRequested(dir, file);
        }
    }

    function requestHide() {
        if (openedFromFileManager) {
            returnToFileManager();
        } else {
            visible = false;
        }
    }

    function setSizeMode(mode) {
        if (mode === "compact" || mode === "expanded" || mode === "max") {
            sizeMode = mode;
        }
    }

    function cycleSizeMode() {
        if (sizeMode === "compact") sizeMode = "expanded";
        else if (sizeMode === "expanded") sizeMode = "max";
        else sizeMode = "compact";
    }

    function toggleMaxMode() {
        if (sizeMode === "max") sizeMode = "expanded";
        else sizeMode = "max";
    }

    // =========================================================================
    // BUFFER / TAB MANAGEMENT
    // =========================================================================
    function findTabByPath(absPath) {
        for (let i = 0; i < tabs.length; i++) {
            if (tabs[i].path === absPath) return i;
        }
        return -1;
    }

    function _replaceTabAt(idx, patch) {
        if (idx < 0 || idx >= tabs.length) return;
        let next = tabs.slice();
        next[idx] = Object.assign({}, next[idx], patch);
        tabs = next;
    }

    function switchTab(idx) {
        if (idx < 0 || idx >= tabs.length) return;
        activeTabIndex = idx;
        bufferVersion++;
        focusEditorRequested();
    }

    function nextTab() {
        if (tabs.length <= 1) return;
        switchTab((activeTabIndex + 1) % tabs.length);
    }

    function prevTab() {
        if (tabs.length <= 1) return;
        switchTab((activeTabIndex - 1 + tabs.length) % tabs.length);
    }

    function openScratchTab(initialText, label) {
        if (!Theme.isSlotEnabled("CodeEditor")) {
            console.info("[StylePack] Slot disabled in active style: CodeEditor");
            return;
        }
        let id = _nextTabId++;
        let tab = {
            id: id,
            path: "",
            name: label || ("scratch-" + id + ".txt"),
            content: initialText || "",
            savedContent: initialText || "",
            isDirty: (initialText || "").length > 0,
            isReadOnly: false,
            isScratch: true,
            language: "Normal",
            manualLanguage: "",
            cursorPos: 0,
            scrollY: 0,
            fileSize: (initialText || "").length,
            externalChanged: false,
            blockedReason: "",
            blockedMime: ""
        };
        let next = tabs.slice();
        next.push(tab);
        tabs = next;
        activeTabIndex = next.length - 1;
        visible = true;
        bufferVersion++;
        focusEditorRequested();
    }

    function updateActiveContent(newText) {
        if (activeTabIndex < 0 || activeTabIndex >= tabs.length) return;
        let t = tabs[activeTabIndex];
        if (t.content === newText) return;
        let dirty = newText !== t.savedContent;
        _replaceTabAt(activeTabIndex, {
            content: newText,
            isDirty: dirty,
            fileSize: newText.length
        });
    }

    function updateActiveCursorState(cursorPos, scrollY) {
        if (activeTabIndex < 0 || activeTabIndex >= tabs.length) return;
        let t = tabs[activeTabIndex];
        if (t.cursorPos === cursorPos && Math.abs((t.scrollY || 0) - scrollY) < 1) return;
        // Mutate cursor state cleanly without triggering full tab bar churn
        t.cursorPos = cursorPos;
        t.scrollY = scrollY;
    }

    function setActiveLanguage(langName) {
        if (activeTabIndex < 0 || activeTabIndex >= tabs.length) return;
        _replaceTabAt(activeTabIndex, {
            language: langName || "Normal",
            manualLanguage: langName || ""
        });
    }

    function closeTabForce(idx) {
        if (idx < 0 || idx >= tabs.length) return;
        let next = tabs.slice();
        next.splice(idx, 1);
        tabs = next;
        if (next.length === 0) {
            activeTabIndex = -1;
        } else if (activeTabIndex >= next.length) {
            activeTabIndex = next.length - 1;
        } else if (idx < activeTabIndex) {
            activeTabIndex = activeTabIndex - 1;
        }
        bufferVersion++;
    }

    function hasAnyDirtyTabs() {
        for (let i = 0; i < tabs.length; i++) {
            if (tabs[i].isDirty) return true;
        }
        return false;
    }

    // =========================================================================
    // SAFE FILE INSPECTION (Size <= 1.5 MB, Binary MIME Guard, Read-Only check)
    // =========================================================================
    property string _probeTargetPath: ""
    property int _probeTargetLine: 0

    function openArchiveEntry(tempPath, archivePath, innerPath, updatable, password) {
        let absTemp = normalizePath(tempPath);
        if (!absTemp) return;
        let ctx = {
            archivePath: normalizePath(archivePath),
            innerPath: String(innerPath || ""),
            updatable: !!updatable,
            password: String(password || "")
        };
        let existing = findTabByPath(absTemp);
        if (existing !== -1) {
            if (!Theme.isSlotEnabled("CodeEditor")) {
                console.info("[StylePack] Slot disabled in active style: CodeEditor");
                return;
            }
            _replaceTabAt(existing, { archiveContext: ctx });
            activeTabIndex = existing;
            visible = true;
            morphOpenRequested();
            bufferVersion++;
            focusEditorRequested();
            return;
        }
        _pendingArchiveCtx = ctx;
        openFile(absTemp, 0);
    }

    function updateArchiveFromTab(tabObj) {
        if (!tabObj || !tabObj.archiveContext || !tabObj.path) return;
        let ctx = tabObj.archiveContext;
        _archivePendingStdin = JSON.stringify({ password: ctx.password || "" });
        archiveSyncProc.command = [
            homeDir + "/.config/quickshell/scripts/studio_archive_helper",
            "--update-entry-stdin",
            ctx.archivePath,
            ctx.innerPath,
            tabObj.path
        ];
        archiveSyncProc.running = false;
        archiveSyncProc.running = true;
    }

    function saveArchiveCopyFromTab(tabObj) {
        if (!tabObj || !tabObj.archiveContext || !tabObj.path) return;
        let ctx = tabObj.archiveContext;
        _archivePendingStdin = "";
        archiveSyncProc.command = [
            homeDir + "/.config/quickshell/scripts/studio_archive_helper",
            "--save-copy",
            tabObj.path,
            ctx.archivePath,
            ctx.innerPath
        ];
        archiveSyncProc.running = false;
        archiveSyncProc.running = true;
    }

    property string _archivePendingStdin: ""
    property Process archiveSyncProc: Process {
        stdinEnabled: true
        onStarted: {
            if (root._archivePendingStdin !== "") {
                write(root._archivePendingStdin + "\n");
                root._archivePendingStdin = "";
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) root.setStatus(res.message || "Архив обновлён", false);
                    else root.setStatus(res.error || "Ошибка обновления архива", true);
                } catch (e) {
                    root.setStatus("Ошибка обновления архива", true);
                }
            }
        }
    }

    function openFile(rawPath, lineNum) {
        if (!Theme.isSlotEnabled("CodeEditor")) {
            console.info("[StylePack] Slot disabled in active style: CodeEditor");
            return;
        }
        let absPath = normalizePath(rawPath);
        if (!absPath) {
            visible = true;
            morphOpenRequested();
            return;
        }
        if (!visible) {
            visible = true;
            morphOpenRequested();
        }
        let existing = findTabByPath(absPath);
        if (existing !== -1) {
            activeTabIndex = existing;
            bufferVersion++;
            if (lineNum && lineNum > 0) {
                pendingGotoLine = lineNum;
                pendingGotoSeq++;
            }
            focusEditorRequested();
            return;
        }

        _probeTargetPath = absPath;
        _probeTargetLine = lineNum || 0;
        probeFileProc.command = [
            "python3", "-c",
            "import json, os, subprocess, sys\n" +
            "p = sys.argv[1]\n" +
            "exists = os.path.exists(p)\n" +
            "if not exists:\n" +
            "    parent = os.path.dirname(p) or '.'\n" +
            "    writable = os.access(parent, os.W_OK) if os.path.exists(parent) else True\n" +
            "    print(json.dumps({'exists': False, 'isDir': False, 'size': 0, 'binary': False, 'mime': 'text/plain', 'readOnly': not writable}))\n" +
            "    sys.exit(0)\n" +
            "if os.path.isdir(p):\n" +
            "    print(json.dumps({'exists': True, 'isDir': True, 'size': 0, 'binary': True, 'mime': 'inode/directory', 'readOnly': False}))\n" +
            "    sys.exit(0)\n" +
            "size = os.path.getsize(p)\n" +
            "writable = os.access(p, os.W_OK)\n" +
            "mime = ''\n" +
            "try:\n" +
            "    res = subprocess.run(['file', '--brief', '--mime-type', p], capture_output=True, text=True, timeout=1.2)\n" +
            "    if res.returncode == 0: mime = res.stdout.strip()\n" +
            "except Exception: pass\n" +
            "binary = False\n" +
            "if size > 0:\n" +
            "    try:\n" +
            "        with open(p, 'rb') as fh:\n" +
            "            chunk = fh.read(8192)\n" +
            "        if b'\\x00' in chunk: binary = True\n" +
            "    except Exception: pass\n" +
            "if mime and not binary:\n" +
            "    ok_mimes = ('text/', 'inode/x-empty', 'application/json', 'application/xml', 'application/javascript', 'application/x-shellscript', 'application/x-sh', 'application/toml', 'application/yaml', 'application/x-yaml', 'application/x-python', 'application/x-ruby', 'application/x-perl', 'application/x-php', 'application/x-desktop', 'application/sql')\n" +
            "    if not any(mime.startswith(m) for m in ok_mimes) and ('+xml' not in mime) and ('+json' not in mime):\n" +
            "        binary = True\n" +
            "print(json.dumps({'exists': True, 'isDir': False, 'size': size, 'binary': binary, 'mime': mime or 'application/octet-stream', 'readOnly': not writable}))",
            absPath
        ];
        probeFileProc.running = false;
        probeFileProc.running = true;
    }

    property Process probeFileProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                let absPath = root._probeTargetPath;
                let lineNum = root._probeTargetLine;
                if (!absPath) return;

                let info = { exists: false, isDir: false, size: 0, binary: false, mime: "text/plain", readOnly: false };
                try {
                    info = JSON.parse((text || "").trim() || "{}");
                } catch (e) {}

                if (info.isDir) {
                    root.setStatus("Нельзя открыть каталог как файл", true);
                    return;
                }

                let name = root.baseName(absPath);
                let lang = root.guessLanguageFromName(name);
                let blockedReason = "";
                if (info.size > root.maxFileBytes) {
                    blockedReason = "Файл слишком большой (" + root.formatBytes(info.size) + " > 1.5 MB)";
                } else if (info.binary) {
                    blockedReason = "Бинарный или медиа-файл (" + (info.mime || "binary") + ")";
                }

                let tabId = root._nextTabId++;
                let archCtx = root._pendingArchiveCtx;
                root._pendingArchiveCtx = null;
                let tab = {
                    id: tabId,
                    path: absPath,
                    name: name,
                    content: "",
                    savedContent: "",
                    isDirty: false,
                    isReadOnly: !!info.readOnly,
                    isScratch: false,
                    language: lang,
                    manualLanguage: "",
                    cursorPos: 0,
                    scrollY: 0,
                    fileSize: info.size || 0,
                    externalChanged: false,
                    blockedReason: blockedReason,
                    blockedMime: info.mime || "",
                    archiveContext: archCtx || null
                };

                let next = root.tabs.slice();
                next.push(tab);
                root.tabs = next;
                root.activeTabIndex = next.length - 1;
                root.recordRecentFile(absPath);

                if (blockedReason !== "") {
                    root.bufferVersion++;
                    root.setStatus(blockedReason, true);
                    return;
                }

                if (!info.exists) {
                    // New file path (e.g. `qedit new_script.sh`)
                    root.bufferVersion++;
                    root.setStatus("Новый файл: " + name, false);
                    root.focusEditorRequested();
                    return;
                }

                if (lineNum && lineNum > 0) {
                    root.pendingGotoLine = lineNum;
                }
                // Trigger activeFileView load once path binding has flushed
                Qt.callLater(() => {
                    if (root.activeTab && root.activeTab.path === absPath && root.activeTab.content === "") {
                        activeFileView.reload();
                    }
                });
            }
        }
    }

    // =========================================================================
    // ACTIVE BUFFER FileView (atomicWrites + watchChanges + self-save guard)
    // =========================================================================
    property Timer selfSaveGuardTimer: Timer {
        interval: 450
        repeat: false
        onTriggered: root._selfSaveGuard = false
    }

    property FileView activeFileView: FileView {
        path: root._activeFileViewPath
        atomicWrites: true
        watchChanges: true
        blockLoading: false

        onLoaded: {
            if (root._selfSaveGuard || root.isSaving) return;
            let loadedPath = path;
            let loadedText = text();
            Qt.callLater(() => {
                let idx = root.activeTabIndex;
                let t = (idx >= 0 && idx < root.tabs.length) ? root.tabs[idx] : null;
                if (!t || t.path !== loadedPath) return;
                if (t.isDirty) {
                    if (loadedText !== t.savedContent) {
                        root._replaceTabAt(idx, { externalChanged: true });
                    }
                    return;
                }
                root._replaceTabAt(idx, {
                    content: loadedText,
                    savedContent: loadedText,
                    isDirty: false,
                    fileSize: loadedText.length,
                    externalChanged: false
                });
                root.bufferVersion++;
                if (root.pendingGotoLine > 0) {
                    root.pendingGotoSeq++;
                }
                root.focusEditorRequested();
            });
        }

        onFileChanged: {
            if (root._selfSaveGuard || root.isSaving) return;
            let changedPath = path;
            Qt.callLater(() => {
                let idx = root.activeTabIndex;
                let t = (idx >= 0 && idx < root.tabs.length) ? root.tabs[idx] : null;
                if (!t || t.path !== changedPath) return;
                if (t.isDirty) {
                    root._replaceTabAt(idx, { externalChanged: true });
                } else {
                    activeFileView.reload();
                }
            });
        }

        onSaved: {
            root.isSaving = false;
            root.selfSaveGuardTimer.restart();
            let idx = root.findTabByPath(root._pendingSavePath);
            if (idx !== -1) {
                root._replaceTabAt(idx, {
                    savedContent: root._pendingSaveContent,
                    isDirty: false,
                    externalChanged: false,
                    fileSize: root._pendingSaveContent.length
                });
                if (root.tabs[idx] && root.tabs[idx].archiveContext) {
                    root.promptArchiveSync(root.tabs[idx]);
                }
            }
            root.setStatus("Saved · " + root.baseName(root._pendingSavePath), false);
        }

        onSaveFailed: (error) => {
            root.isSaving = false;
            root._selfSaveGuard = false;
            if (root.activeTab && root.activeTab.isReadOnly) {
                root.promptPkexecSave(root.activeTab.path);
            } else {
                root.setStatus("Ошибка сохранения: " + String(error || "permission denied"), true);
            }
        }
    }

    function reloadActiveFromDisk() {
        if (!activeTab || activeTab.isScratch || activeTab.blockedReason !== "") return;
        _replaceTabAt(activeTabIndex, { isDirty: false, externalChanged: false });
        activeFileView.reload();
        setStatus("Перезагружено с диска", false);
    }

    function keepLocalChanges() {
        if (activeTabIndex < 0) return;
        _replaceTabAt(activeTabIndex, { externalChanged: false });
    }

    function saveActiveTab() {
        if (!activeTab) return;
        if (activeTab.blockedReason !== "") return;
        if (activeTab.isScratch || !activeTab.path) {
            // Save scratch buffer to ~/.cache/devx-scratch-<ts>.txt
            let scratchPath = homeDir + "/.cache/devx-scratch-" + Date.now() + ".txt";
            _replaceTabAt(activeTabIndex, {
                path: scratchPath,
                name: baseName(scratchPath),
                isScratch: false
            });
            recordRecentFile(scratchPath);
        }
        let t = activeTab;
        if (t.isReadOnly) {
            promptPkexecSave(t.path);
            return;
        }
        isSaving = true;
        _selfSaveGuard = true;
        _pendingSavePath = t.path;
        _pendingSaveContent = t.content;
        _pendingSaveTabId = t.id;
        activeFileView.setText(t.content);
    }

    readonly property string _pkexecStagePath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/devx-editor-pkexec-stage.tmp"

    property FileView pkexecStageFile: FileView {
        path: ""
        blockLoading: false
        onSaved: {
            root.pkexecStageFile.path = "";
            root.pkexecSaveProc.command = [
                "pkexec", "cp", "--no-preserve=ownership,mode",
                root._pkexecStagePath, root._pendingSavePath
            ];
            root.pkexecSaveProc.running = false;
            root.pkexecSaveProc.running = true;
        }
        onSaveFailed: (err) => {
            root.pkexecStageFile.path = "";
            root.isSaving = false;
            root._selfSaveGuard = false;
            root.setStatus("Ошибка подготовки буфера pkexec (" + err + ")", true);
        }
    }

    function saveActiveWithPkexec() {
        if (!activeTab || !activeTab.path) return;
        let targetPath = activeTab.path;
        let contentStr = activeTab.content;
        isSaving = true;
        _selfSaveGuard = true;
        _pendingSavePath = targetPath;
        _pendingSaveContent = contentStr;
        pkexecStageFile.path = root._pkexecStagePath;
        pkexecStageFile.setText(contentStr);
    }

    property Process pkexecSaveProc: Process {
        onExited: (exitCode, exitStatus) => {
            Quickshell.execDetached(["rm", "-f", root._pkexecStagePath]);
            root.isSaving = false;
            root.selfSaveGuardTimer.restart();
            if (exitCode === 0) {
                let idx = root.findTabByPath(root._pendingSavePath);
                if (idx !== -1) {
                    root._replaceTabAt(idx, {
                        savedContent: root._pendingSaveContent,
                        isDirty: false,
                        externalChanged: false,
                        fileSize: root._pendingSaveContent.length
                    });
                }
                root.setStatus("Saved (root) · " + root.baseName(root._pendingSavePath), false);
            } else {
                root._selfSaveGuard = false;
                root.setStatus("Отменено или ошибка pkexec (код " + exitCode + ")", true);
            }
        }
    }

    // =========================================================================
    // EXTERNAL LAUNCHERS & CLIPBOARD ENTRY POINT
    // =========================================================================
    function openInVsCode(filePath) {
        let p = normalizePath(filePath || (activeTab ? activeTab.path : ""));
        if (!p) return;
        Quickshell.execDetached(["sh", "-c", "(command -v code >/dev/null 2>&1 && code \"$1\") || (command -v codium >/dev/null 2>&1 && codium \"$1\") || xdg-open \"$1\"", "sh", p]);
    }

    function openSystemDefault(filePath) {
        let p = normalizePath(filePath || (activeTab ? activeTab.path : ""));
        if (!p) return;
        Quickshell.execDetached(["xdg-open", p]);
    }

    function openFromClipboard() {
        clipOpenProc.running = false;
        clipOpenProc.running = true;
    }

    property Process clipOpenProc: Process {
        command: ["sh", "-c", "wl-paste --no-newline 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text || "";
                let trimmed = raw.trim();
                if (!trimmed) {
                    root.setStatus("Буфер обмена пуст", true);
                    return;
                }
                // Check if clipboard holds a single-line file path
                if (trimmed.indexOf("\n") === -1 && (trimmed.startsWith("/") || trimmed.startsWith("~/") || trimmed.startsWith("file://"))) {
                    let candidate = root.normalizePath(trimmed);
                    clipPathCheckProc.candidatePath = candidate;
                    clipPathCheckProc.rawFallback = raw;
                    clipPathCheckProc.command = ["sh", "-c", "[ -f \"$1\" ] && echo FILE || echo TEXT", "sh", candidate];
                    clipPathCheckProc.running = false;
                    clipPathCheckProc.running = true;
                } else {
                    root.openScratchTab(raw, "clipboard.txt");
                    root.setStatus("Открыт текст из буфера", false);
                }
            }
        }
    }

    property Process clipPathCheckProc: Process {
        property string candidatePath: ""
        property string rawFallback: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "FILE") {
                    root.openFile(clipPathCheckProc.candidatePath, 0);
                } else {
                    root.openScratchTab(clipPathCheckProc.rawFallback, "clipboard.txt");
                    root.setStatus("Открыт текст из буфера", false);
                }
            }
        }
    }

    Component.onCompleted: {
        stateFileView.reload();
        fontScanProc.running = true;
    }
}
