import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

PanelWindow {
    id: root

    property bool overlayVisible: false
    property bool busy: false
    property bool expanded: false
    property bool collapsed: false
    property var items: []
    property string statusMsg: ""
    property bool statusIsError: false
    property bool _loaded: false
    property bool _loadQueued: false
    property bool _openNotesAfterCopy: false
    property bool _savePending: false

    // Encrypted P2P (croc) state
    property bool crocActive: false
    property string crocDirection: ""   // "send" | "recv"
    property string crocCode: ""
    property int crocPct: 0
    property bool crocRecvOpen: false
    property string _pendingCrocStdin: ""

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/dropshelf_helper").toString().replace(/^file:\/\//, "")
    )
    readonly property string homeDir: Quickshell.env("HOME") || ""
    property var sty: Theme.resolveStyle("drop-shelf")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "drop-shelf") root.sty = Theme.resolveStyle("drop-shelf");
        }
    }
    readonly property bool animEnabled: !Theme.uiPerfMode && sty.allowAnims

    // Cached alpha & accent colors (per-component override via Theme.resolveStyle)
    readonly property color cCardBg: Qt.alpha(sty.card, sty.alpha)
    readonly property color cDropBg: Qt.alpha(sty.accent, sty.isDark ? 0.12 : 0.08)
    readonly property color cAccent10: Qt.alpha(sty.accent, 0.10)
    readonly property color cAccent16: Qt.alpha(sty.accent, 0.16)
    readonly property color cAccent18: Qt.alpha(sty.accent, 0.18)
    readonly property color cAccent22: Qt.alpha(sty.accent, 0.22)
    readonly property color cAccentLight: Qt.lighter(sty.accent, 1.08)
    readonly property color cInfo22: Qt.alpha(sty.info, 0.22)
    readonly property color cDanger16: Qt.alpha(sty.danger, sty.isDark ? 0.16 : 0.10)
    readonly property color cDanger20: Qt.alpha(sty.danger, 0.20)
    readonly property color cDangerBorder: Qt.alpha(sty.danger, 0.55)
    readonly property color cRowHoverBg: Qt.alpha(sty.accent, sty.isDark ? 0.10 : 0.06)

    // Cached radii
    readonly property int rad6: sty.rad(6)
    readonly property int rad7: sty.rad(7)
    readonly property int rad8: sty.rad(8)
    readonly property int rad9: sty.rad(9)
    readonly property int rad10: sty.rad(10)
    readonly property int rad12: sty.rad(12)
    readonly property int rad14: sty.rad(14)

    readonly property var kindGlyphMap: ({
        "dir": "󰉋",
        "image": "󰋩",
        "archive": "󰀼",
        "code": "󰈮",
        "url": "󰖟",
        "text": "󰈙"
    })

    // Single-pass stats aggregator (replaces 5 separate loops over items)
    readonly property var itemStats: {
        const filePaths = [];
        const textItems = [];
        const existingPaths = [];
        const existingTexts = [];
        let missingCount = 0;
        for (let i = 0; i < items.length; i++) {
            const it = items[i];
            if (!it) continue;
            if (it.missing) missingCount++;
            if (it.path) {
                existingPaths.push(it.path);
                if (!it.missing) filePaths.push(it.path);
            } else if (it.text) {
                existingTexts.push(it.text);
            }
            if (it.kind === "text" || it.kind === "url") {
                textItems.push(it);
            }
        }
        return {
            filePaths: filePaths,
            textItems: textItems,
            existingPaths: existingPaths,
            existingTexts: existingTexts,
            fileCount: filePaths.length,
            textCount: textItems.length,
            missingCount: missingCount
        };
    }

    readonly property int fileCount: itemStats.fileCount
    readonly property int textCount: itemStats.textCount
    readonly property int missingCount: itemStats.missingCount

    readonly property int maxPanelHeight: Math.round(Math.min(680, Math.max(320, (screen ? screen.height - 140 : 620))))
    readonly property int listPreferredHeight: Math.round(Math.min(480, Math.max(96, items.length * 54)))
    readonly property int targetWidth: Math.round(collapsed ? 40 : (expanded ? 420 : 320))
    readonly property int targetHeight: Math.round(collapsed ? 148 : Math.min(maxPanelHeight, Math.max(248, contentCol.implicitHeight + 28)))

    visible: overlayVisible
    color: "transparent"

    WlrLayershell.namespace: "devx-dropshelf"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: crocRecvOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        right: true
    }
    margins {
        right: collapsed ? 4 : 14
    }
    implicitWidth: targetWidth
    implicitHeight: targetHeight

    onOverlayVisibleChanged: {
        if (!overlayVisible) {
            flushPendingSave();
            flashTimer.stop();
            statusMsg = "";
            statusIsError = false;
        }
    }

    Timer {
        id: saveDebounceTimer
        interval: 180
        repeat: false
        onTriggered: root.flushPendingSave()
    }

    function ensureLoaded(): void {
        if (!_loaded && !_loadQueued) {
            _loadQueued = true;
            runHelper("load", "");
        }
    }

    function _buildSavePayload(): string {
        const clean = [];
        for (let i = 0; i < items.length; i++) {
            const it = items[i];
            if (!it) continue;
            clean.push({
                id: it.id,
                kind: it.kind,
                name: it.name || "",
                text: it.text || "",
                path: it.path || "",
                uri: it.uri || "",
                size: it.size || 0,
                missing: Boolean(it.missing)
            });
        }
        return JSON.stringify({
            version: 2,
            ui: { expanded: root.expanded },
            items: clean
        });
    }

    function saveState(): void {
        if (!_loaded) return;
        _savePending = true;
        saveDebounceTimer.restart();
    }

    function flushPendingSave(): void {
        saveDebounceTimer.stop();
        if (!_savePending || !_loaded) return;
        _savePending = false;
        runHelper("save-stdin", _buildSavePayload());
    }

    function open(): void {
        if (overlayVisible && !collapsed) {
            ensureLoaded();
            return;
        }
        collapsed = false;
        overlayVisible = true;
        ensureLoaded();
    }

    function close(): void {
        flushPendingSave();
        overlayVisible = false;
    }

    function toggle(): void {
        if (overlayVisible && collapsed) {
            collapsed = false;
        } else if (overlayVisible) {
            close();
        } else {
            open();
        }
    }

    function toggleExpanded(): void {
        expanded = !expanded;
        saveState();
    }

    function toggleCollapsed(): void {
        collapsed = !collapsed;
    }

    function addClipboard(): void {
        if (!overlayVisible) overlayVisible = true;
        if (collapsed) collapsed = false;
        ensureLoaded();
        runHelper("add-clipboard", "");
    }

    function addPath(path: string): void {
        if (typeof path !== "string" || path.trim() === "") return;
        if (!overlayVisible) overlayVisible = true;
        if (collapsed) collapsed = false;
        ensureLoaded();
        runHelper("inspect-stdin", JSON.stringify({
            paths: [path],
            existing_paths: itemStats.existingPaths,
            existing_texts: itemStats.existingTexts
        }));
    }

    function clearAll(): void {
        if (items.length === 0) return;
        items = [];
        saveState();
        flash("Полка очищена", false);
    }

    function removeItem(itemId: string): void {
        const before = items.length;
        const next = [];
        for (let i = 0; i < before; i++) {
            if (items[i] && items[i].id !== itemId) next.push(items[i]);
        }
        if (next.length !== before) {
            items = next;
            saveState();
        }
    }

    function removeMissing(): void {
        const before = items.length;
        const next = [];
        for (let i = 0; i < before; i++) {
            if (items[i] && !items[i].missing) next.push(items[i]);
        }
        const removed = before - next.length;
        if (removed > 0) {
            items = next;
            saveState();
            flash("Убрано пропавших: " + removed, false);
        }
    }

    function flash(msg: string, isErr: bool): void {
        statusMsg = msg || "";
        statusIsError = Boolean(isErr);
        flashTimer.restart();
    }

    function imageSourceFor(it: var): string {
        if (!it || it.kind !== "image" || it.missing) return "";
        if (it.uri) return it.uri;
        return "file://" + encodeURI(it.path || "").replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function formatBytes(bytes: real): string {
        const b = Number(bytes || 0);
        if (b < 1024) return b + " B";
        if (b < 1024 * 1024) return (b / 1024).toFixed(b < 10 * 1024 ? 1 : 0) + " KB";
        if (b < 1024 * 1024 * 1024) return (b / (1024 * 1024)).toFixed(1) + " MB";
        return (b / (1024 * 1024 * 1024)).toFixed(2) + " GB";
    }

    function shortParentDir(fullPath: string): string {
        if (!fullPath) return "";
        const idx = fullPath.lastIndexOf("/");
        let parent = idx > 0 ? fullPath.slice(0, idx) : "/";
        if (homeDir && parent === homeDir) return "~";
        if (homeDir && parent.indexOf(homeDir + "/") === 0) {
            parent = "~" + parent.slice(homeDir.length);
        }
        if (parent.length > 34) {
            const parts = parent.split("/");
            if (parts.length > 2) return "…/" + parts[parts.length - 2] + "/" + parts[parts.length - 1];
        }
        return parent;
    }

    function extractDomain(urlStr: string): string {
        if (!urlStr) return "";
        const s = String(urlStr);
        const sep = s.indexOf("://");
        if (sep === -1) return s.slice(0, 32);
        const start = sep + 3;
        let end = s.length;
        for (let i = start; i < s.length; i++) {
            const c = s.charCodeAt(i);
            // '/', ':', '?', '#'
            if (c === 47 || c === 58 || c === 63 || c === 35) {
                end = i;
                break;
            }
        }
        return end > start ? s.slice(start, end) : s.slice(0, 32);
    }

    function _countLinesFast(txt: string): int {
        if (txt.length === 0) return 0;
        let lines = 1;
        let idx = 0;
        while (true) {
            const nl = txt.indexOf("\n", idx);
            if (nl === -1) break;
            lines++;
            idx = nl + 1;
        }
        return lines;
    }

    function itemMetaText(it: var): string {
        if (!it) return "";
        if (it.missing) return "НЕ НАЙДЕН · " + shortParentDir(it.path || "");
        if (it.kind === "dir") return "ПАПКА · " + shortParentDir(it.path || "");
        if (it.kind === "url") return "URL · " + extractDomain(it.text || it.name || "");
        if (it.kind === "text") {
            const txt = String(it.text || "");
            return _countLinesFast(txt) + " стр. · " + txt.length + " симв.";
        }
        return formatBytes(it.size || 0) + " · " + shortParentDir(it.path || "");
    }

    function kindGlyph(kind: string): string {
        return kindGlyphMap[kind] || "󰈔";
    }

    function kindTint(kind: string, missing: bool): color {
        if (missing) return Theme.uiDanger;
        if (kind === "dir" || kind === "archive") return Theme.uiWarning;
        if (kind === "image" || kind === "url") return Theme.uiInfo;
        if (kind === "code") return Theme.uiAccent;
        if (kind === "text") return Theme.uiSuccess;
        return Theme.uiTextDim;
    }

    // Precompute delegate fields once when items change (0 per-frame parsing during scroll)
    function normalizeItem(it: var): var {
        if (!it) return it;
        const missing = Boolean(it.missing);
        const kind = String(it.kind || "file");
        const path = String(it.path || "");
        it._meta = itemMetaText(it);
        it._imgSrc = imageSourceFor(it);
        it._glyph = kindGlyph(kind);
        it._isImg = (kind === "image" && !missing);
        it._canEdit = (kind === "code" && !missing);
        it._canOpen = ((path !== "" || kind === "url") && !missing);
        return it;
    }

    function normalizeItems(arr: var): var {
        const out = [];
        if (!Array.isArray(arr)) return out;
        for (let i = 0; i < arr.length; i++) {
            if (arr[i]) out.push(normalizeItem(arr[i]));
        }
        return out;
    }

    function openItem(it: var): void {
        if (!it) return;
        if (it.missing) {
            flash("Файл не найден", true);
            return;
        }
        if (it.path) {
            Quickshell.execDetached(["xdg-open", String(it.path)]);
            flash("Открыто", false);
        } else if (it.kind === "url") {
            const u = String(it.text || it.name || "").trim();
            if (u.indexOf("http://") === 0 || u.indexOf("https://") === 0) {
                Quickshell.execDetached(["xdg-open", u]);
                flash("Открыто", false);
            } else {
                flash("Разрешены только ссылки http:// и https://", true);
            }
        } else {
            runHelper("copy-text-stdin", String(it.text || it.name || ""));
        }
    }

    function copySingleItem(it: var): void {
        if (!it) return;
        if (it.missing) {
            flash("Файл не найден", true);
            return;
        }
        if (it.path) {
            runHelper("copy-uris-stdin", JSON.stringify([it.path]));
        } else {
            runHelper("copy-text-stdin", String(it.text || it.name || ""));
        }
    }

    function buildMarkdownList(): string {
        const lines = [];
        for (let i = 0; i < items.length; i++) {
            const it = items[i];
            if (!it) continue;
            if (it.path) {
                const uri = it.uri || ("file://" + encodeURI(it.path));
                lines.push("- [" + (it.name || it.path) + "](" + uri + ")");
            } else if (it.kind === "url") {
                const u = String(it.text || it.name || "");
                lines.push("- [" + extractDomain(u) + "](" + u + ")");
            } else {
                const txt = String(it.text || it.name || "").trim();
                if (txt.indexOf("\n") !== -1) {
                    lines.push("- Сниппет:\n```text\n" + txt + "\n```");
                } else {
                    lines.push("- " + txt);
                }
            }
        }
        return lines.join("\n");
    }

    function sendToNotes(): void {
        const md = buildMarkdownList();
        if (!md) {
            flash("Нечего отправлять", true);
            return;
        }
        _openNotesAfterCopy = true;
        runHelper("copy-text-stdin", md);
    }

    // O(N + M) deduplicating merge using lookup maps
    function mergeIncomingItems(added: var, helperDuplicates: int): void {
        let dupCount = Number(helperDuplicates || 0);
        const current = items.slice();
        const pathMap = Object.create(null);
        const textMap = Object.create(null);
        for (let j = 0; j < current.length; j++) {
            const ex = current[j];
            if (!ex) continue;
            if (ex.path) pathMap[ex.path] = j;
            else if (ex.text) textMap[ex.text] = j;
        }

        let newlyAdded = 0;
        const promoted = [];
        const removedIdx = Object.create(null);
        const fresh = [];

        for (let i = 0; i < added.length; i++) {
            const inc = added[i];
            if (!inc) continue;
            let foundIdx = -1;
            if (inc.path && pathMap[inc.path] !== undefined) foundIdx = pathMap[inc.path];
            else if (!inc.path && inc.text && textMap[inc.text] !== undefined) foundIdx = textMap[inc.text];

            if (foundIdx !== -1 && !removedIdx[foundIdx]) {
                dupCount++;
                removedIdx[foundIdx] = true;
                promoted.push(current[foundIdx]);
            } else if (foundIdx === -1) {
                fresh.push(normalizeItem(inc));
                newlyAdded++;
            }
        }

        const remaining = [];
        for (let j = 0; j < current.length; j++) {
            if (!removedIdx[j]) remaining.push(current[j]);
        }

        items = promoted.concat(fresh, remaining);
        if (newlyAdded > 0 || promoted.length > 0) {
            saveState();
        }

        if (newlyAdded > 0 && dupCount > 0) {
            flash("Добавлено: " + newlyAdded + " (дубли: " + dupCount + ")", false);
        } else if (newlyAdded > 0) {
            flash("Добавлено: " + newlyAdded, false);
        } else if (dupCount > 0) {
            flash(dupCount === 1 ? "Уже на полке (поднято вверх)" : ("Уже на полке: " + dupCount), false);
        }
    }

    // Сериализованная очередь к C++20 хелперу (со схлопыванием save-stdin и защитой от зависаний)
    property var _queue: []
    property bool _inFlight: false
    property string _activeCmd: ""
    property string _activeStdin: ""
    property string _lastStdout: ""
    property string _lastStderr: ""
    property int _lastExitCode: 0
    property bool _stdoutDone: false
    property bool _procExited: false

    function runHelper(cmd: string, stdinData: string): void {
        if (cmd === "save-stdin") {
            // Coalesce pending save-stdin jobs in queue
            for (let i = _queue.length - 1; i >= 0; i--) {
                if (_queue[i].cmd === "save-stdin") {
                    _queue[i].stdinData = stdinData || "";
                    busy = true;
                    _pumpQueue();
                    return;
                }
            }
        }
        _queue.push({ cmd: cmd, stdinData: stdinData || "" });
        busy = true;
        _pumpQueue();
    }

    function _pumpQueue(): void {
        if (helperProc.running || _inFlight || _queue.length === 0) return;
        const job = _queue.shift();
        _inFlight = true;
        busy = true;
        _activeCmd = job.cmd;
        _activeStdin = job.stdinData;
        _lastStdout = "";
        _lastStderr = "";
        _lastExitCode = 0;
        _stdoutDone = false;
        _procExited = false;
        helperProc.stdinEnabled = true;
        helperProc.command = [helperPath, job.cmd];
        helperProc.running = true;
    }

    function _tryFinishJob(): void {
        if (!_inFlight || !_stdoutDone || !_procExited) return;
        const cmd = _activeCmd;
        const out = _lastStdout.trim();
        const err = _lastStderr.trim();
        const code = _lastExitCode;
        _lastStdout = "";
        _lastStderr = "";
        _inFlight = false;
        _activeCmd = "";
        _activeStdin = "";

        let parsed = null;
        try { parsed = JSON.parse(out || "{}"); } catch (e) {}

        if (parsed && parsed.ok) {
            if (cmd === "load") {
                root._loaded = true;
                root._loadQueued = false;
                root.items = root.normalizeItems(parsed.items || []);
                if (parsed.ui && typeof parsed.ui.expanded === "boolean") {
                    root.expanded = parsed.ui.expanded;
                }
            } else if (cmd === "add-clipboard" || cmd === "inspect-stdin") {
                root.mergeIncomingItems(parsed.items || [], parsed.duplicates || 0);
            } else if (cmd === "copy-uris-stdin") {
                root.flash("Скопировано файлов: " + parsed.count, false);
            } else if (cmd === "copy-text-stdin") {
                if (root._openNotesAfterCopy) {
                    root._openNotesAfterCopy = false;
                    root.flash("Markdown скопирован — открываю заметки", false);
                    StudentService.requestedTab = 1;
                    StudentService.open();
                } else {
                    root.flash("Скопировано в буфер", false);
                }
            } else if (cmd === "pack-zip-stdin" && parsed.path) {
                root.flash("Архив создан", false);
                StudioRouter.openWith("archive", parsed.path);
            } else if (cmd === "open-item-stdin") {
                root.flash("Открыто", false);
            }
        } else {
            if (cmd === "load") root._loadQueued = false;
            if (cmd === "copy-text-stdin") root._openNotesAfterCopy = false;
            if (parsed && parsed.error) {
                root.flash(parsed.error, true);
            } else if (code !== 0) {
                root.flash(err ? err.split("\n")[0] : ("Ошибка helper (" + code + ")"), true);
            }
        }

        _pumpQueue();
        busy = (_inFlight || _queue.length > 0 || crocActive);
    }

    function startCrocSend(): void {
        const paths = root.itemStats.filePaths;
        if (paths.length === 0) {
            flash("Нет файлов для P2P отправки", true);
            return;
        }
        cancelCroc();
        crocDirection = "send";
        crocCode = "";
        crocPct = 0;
        crocActive = true;
        busy = true;
        _pendingCrocStdin = JSON.stringify({ paths: paths, cancelOnStdinEof: true }) + "\n";
        crocProc.command = [helperPath, "--croc-send-stdin"];
        crocProc.stdinEnabled = true;
        crocProc.running = true;
        flash("Запуск croc P2P…", false);
    }

    function startCrocRecv(codeStr: string): void {
        const clean = String(codeStr || "").trim();
        if (clean === "") {
            flash("Введите код croc", true);
            return;
        }
        cancelCroc();
        crocDirection = "recv";
        crocCode = "";
        crocPct = 0;
        crocActive = true;
        crocRecvOpen = false;
        busy = true;
        _pendingCrocStdin = JSON.stringify({
            code: clean,
            outDir: homeDir + "/Downloads/DropShelf",
            cancelOnStdinEof: true
        }) + "\n";
        crocProc.command = [helperPath, "--croc-recv-stdin"];
        crocProc.stdinEnabled = true;
        crocProc.running = true;
        flash("Приём файлов по croc…", false);
    }

    function cancelCroc(): void {
        if (crocProc.running) {
            crocProc.stdinEnabled = false;
            crocProc.running = false;
        }
        crocActive = false;
        crocDirection = "";
        crocCode = "";
        crocPct = 0;
        busy = (_inFlight || _queue.length > 0);
    }

    Process {
        id: crocProc
        stdinEnabled: true
        onStarted: {
            if (root._pendingCrocStdin.length > 0) {
                write(root._pendingCrocStdin);
                root._pendingCrocStdin = "";
            }
        }
        stdout: SplitParser {
            onRead: (line) => {
                const raw = (line || "").trim();
                if (!raw) return;
                try {
                    const ev = JSON.parse(raw);
                    if (ev.type === "code" && ev.code) {
                        root.crocCode = String(ev.code);
                        root.flash("P2P код готов — отправьте другу", false);
                    } else if (ev.type === "progress") {
                        root.crocPct = Math.max(0, Math.min(100, Number(ev.pct) || 0));
                    } else if (ev.type === "done") {
                        const wasRecv = (root.crocDirection === "recv");
                        root.crocActive = false;
                        root.crocDirection = "";
                        root.busy = (root._inFlight || root._queue.length > 0);
                        if (ev.ok) {
                            root.crocPct = 100;
                            if (wasRecv && Array.isArray(ev.files) && ev.files.length > 0) {
                                root.runHelper("inspect-stdin", JSON.stringify({ paths: ev.files }));
                                root.flash("Принято по P2P: " + ev.files.length, false);
                            } else {
                                root.flash(wasRecv ? "P2P приём завершён" : "P2P отправка завершена", false);
                            }
                            root.crocCode = "";
                        } else if (!ev.cancelled) {
                            root.flash(String(ev.error || "Ошибка croc"), true);
                        }
                    }
                } catch (e) {}
            }
        }
        onExited: (exitCode) => {
            if (root.crocActive) {
                root.crocActive = false;
                root.crocDirection = "";
                root.busy = (root._inFlight || root._queue.length > 0);
                if (exitCode !== 0 && root.statusMsg === "") {
                    root.flash("Ошибка P2P процесса (код " + exitCode + ")", true);
                }
            }
        }
        onRunningChanged: {
            if (!running && root.crocActive) {
                root.crocActive = false;
                root.crocDirection = "";
                root.busy = (root._inFlight || root._queue.length > 0);
            }
        }
    }

    Process {
        id: helperProc
        stdinEnabled: true
        onStarted: {
            if (root._activeStdin.length > 0) write(root._activeStdin);
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root._lastStdout = this.text;
                root._stdoutDone = true;
                Qt.callLater(root._tryFinishJob);
            }
        }
        stderr: StdioCollector {
            onStreamFinished: root._lastStderr = this.text
        }
        onExited: (exitCode) => {
            root._lastExitCode = exitCode;
            root._procExited = true;
            stdinEnabled = true;
            Qt.callLater(root._tryFinishJob);
        }
        onRunningChanged: {
            // Guard against launch failures that don't emit exited/streamFinished
            if (!running && root._inFlight && !root._procExited) {
                root._lastExitCode = 127;
                root._stdoutDone = true;
                root._procExited = true;
                stdinEnabled = true;
                Qt.callLater(root._tryFinishJob);
            }
        }
    }

    Timer {
        id: flashTimer
        interval: 2400
        onTriggered: {
            root.statusMsg = "";
            root.statusIsError = false;
        }
    }

    Component.onDestruction: {
        cancelCroc();
        saveDebounceTimer.stop();
        flashTimer.stop();
        helperProc.running = false;
    }

    component RowIconBtn: Rectangle {
        id: rib
        property string glyph: ""
        property int glyphPx: 12
        property color baseColor: Theme.uiTextDim
        property color hoverTextColor: Theme.uiAccent
        property color hoverBg: root.cAccent22
        signal triggered()

        implicitWidth: 24
        implicitHeight: 24
        radius: root.rad6
        color: ribArea.containsMouse ? hoverBg : "transparent"

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: rib.glyph
            textFormat: Text.PlainText
            color: ribArea.containsMouse ? rib.hoverTextColor : rib.baseColor
            font.family: Theme.uiFontMono
            font.pixelSize: rib.glyphPx
        }
        MouseArea {
            id: ribArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                mouse.accepted = true;
                rib.triggered();
            }
        }
    }

    component BatchBtn: Rectangle {
        id: bb
        property string label: ""
        property bool enabledBtn: true
        signal triggered()

        Layout.fillWidth: true
        Layout.preferredHeight: 28
        radius: root.rad8
        color: (bbArea.containsMouse && enabledBtn) ? root.cAccent16 : Theme.uiElevated
        border.width: 1
        border.color: (bbArea.containsMouse && enabledBtn) ? Theme.uiBorderActive : Theme.uiBorder
        opacity: enabledBtn ? 1.0 : 0.45

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: bb.label
            textFormat: Text.PlainText
            color: Theme.uiText
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
        }
        MouseArea {
            id: bbArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: bb.enabledBtn
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: bb.triggered()
        }
    }

    // Глобальная DropArea (активна только когда полка видима; работает и на «ушке», и на карточке)
    DropArea {
        id: dropArea
        anchors.fill: parent
        enabled: root.overlayVisible
        z: 10
        onDropped: (drop) => {
            const paths = [];
            if (drop.hasUrls) {
                for (let i = 0; i < drop.urls.length; i++) {
                    const u = String(drop.urls[i]);
                    if (u.indexOf("file://") === 0) {
                        try {
                            paths.push(decodeURIComponent(u.replace(/^file:\/\/(localhost)?/, "")));
                        } catch (e) {
                            paths.push(u.replace(/^file:\/\/(localhost)?/, ""));
                        }
                    }
                }
            }
            const txt = (!paths.length && drop.hasText) ? String(drop.text || "") : "";
            if (paths.length > 0 || txt.trim().length > 0) {
                root.ensureLoaded();
                root.runHelper("inspect-stdin", JSON.stringify({
                    paths: paths,
                    text: txt,
                    existing_paths: root.itemStats.existingPaths,
                    existing_texts: root.itemStats.existingTexts
                }));
                drop.acceptProposedAction();
            }
        }
    }

    // --- Свёрнутое состояние: вертикальное «ушко» у правого края (ленивый Loader) ---
    Loader {
        anchors.fill: parent
        active: root.overlayVisible && root.collapsed
        visible: active
        sourceComponent: Component {
            Rectangle {
                id: edgeTab
                radius: root.rad12
                color: root.cCardBg
                border.width: dropArea.containsDrag ? 2 : 1
                border.color: dropArea.containsDrag ? root.sty.accent : (edgeHover.containsMouse ? root.sty.borderActive : root.sty.border)

                Behavior on border.color {
                    enabled: root.animEnabled
                    ColorAnimation { duration: root.sty.dur(140) }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 6

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "◂"
                        textFormat: Text.PlainText
                        color: edgeHover.containsMouse || dropArea.containsDrag ? root.sty.accent : root.sty.textDim
                        font.family: root.sty.fontMono
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Text {
                            anchors.centerIn: parent
                            rotation: -90
                            antialiasing: true
                            text: "SHELF · " + root.items.length
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: dropArea.containsDrag ? root.sty.accent : root.sty.text
                            font.family: root.sty.fontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 6
                        Layout.preferredHeight: 6
                        radius: 3
                        color: root.missingCount > 0 ? root.sty.danger : (root.items.length > 0 ? root.sty.accent : root.sty.textDim)
                    }
                }

                MouseArea {
                    id: edgeHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleCollapsed()
                }
            }
        }
    }

    // --- Развёрнутая карточка полки ---
    Rectangle {
        id: card
        anchors.fill: parent
        visible: !root.collapsed
        radius: root.rad14
        color: root.cCardBg
        border.width: dropArea.containsDrag ? 2 : 1
        border.color: dropArea.containsDrag ? root.sty.accent : root.sty.border

        Behavior on border.color {
            enabled: root.animEnabled
            ColorAnimation { duration: root.sty.dur(140) }
        }

        // Ленивый MangaEditChrome_UI (только когда полка открыта, развёрнута и включён Manga-режим)
        Loader {
            anchors.fill: parent
            active: root.overlayVisible && !root.collapsed && root.sty.isManga
            asynchronous: true
            sourceComponent: Component {
                MangaEditChrome_UI {
                    accent: root.sty.accent
                    radius: card.radius
                    isDark: root.sty.isDark
                    perfMode: Theme.uiPerfMode
                    fxEnabled: root.sty.allowAnims && !Theme.uiPerfMode
                    durMul: root.sty.durMul
                    tagText: "SHELF // " + root.items.length
                }
            }
        }

        // Подсветка drop-зоны при наведении перетаскивания
        Rectangle {
            anchors.fill: parent
            radius: card.radius
            color: root.cDropBg
            visible: dropArea.containsDrag
            z: 5
        }

        ColumnLayout {
            id: contentCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 14
            }
            spacing: 10

            // Шапка
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                WindowControls_UI {
                    windowClass: "devx-dropshelf"
                    styleModuleId: "drop-shelf"
                    styleModuleTitle: "Drop Shelf"
                    onCloseRequested: root.close()
                }

                Text {
                    text: "DROP SHELF"
                    textFormat: Text.PlainText
                    color: root.sty.text
                    font.family: root.sty.fontMono
                    font.pixelSize: 12
                    font.bold: true
                    Layout.fillWidth: true
                }

                // Счётчик
                Rectangle {
                    implicitWidth: Math.round(countTxt.implicitWidth + 12)
                    implicitHeight: 20
                    radius: root.rad6
                    color: Theme.uiElevated
                    border.width: 1
                    border.color: Theme.uiBorderSubtle
                    Text {
                        id: countTxt
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.items.length + " шт."
                        textFormat: Text.PlainText
                        color: Theme.uiTextDim
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                    }
                }

                // Кнопка Compact / Expanded
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 24
                    radius: root.rad6
                    color: sizeBtnArea.containsMouse ? root.cAccent18 : Theme.uiElevated
                    border.width: 1
                    border.color: sizeBtnArea.containsMouse ? Theme.uiBorderActive : Theme.uiBorderSubtle
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.expanded ? "⇥" : "⇤"
                        textFormat: Text.PlainText
                        color: sizeBtnArea.containsMouse ? Theme.uiAccent : Theme.uiText
                        font.family: Theme.uiFontMono
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: sizeBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleExpanded()
                    }
                }

                // Кнопка свернуть в край экрана («ушко»)
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 24
                    radius: root.rad6
                    color: collapseBtnArea.containsMouse ? root.cAccent18 : Theme.uiElevated
                    border.width: 1
                    border.color: collapseBtnArea.containsMouse ? Theme.uiBorderActive : Theme.uiBorderSubtle
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "▸"
                        textFormat: Text.PlainText
                        color: collapseBtnArea.containsMouse ? Theme.uiAccent : Theme.uiText
                        font.family: Theme.uiFontMono
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: collapseBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleCollapsed()
                    }
                }
            }

            // Панель добавления / очистки
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: root.rad8
                    color: clipBtnArea.containsMouse ? root.cAccent16 : Theme.uiElevated
                    border.width: 1
                    border.color: clipBtnArea.containsMouse ? Theme.uiBorderActive : Theme.uiBorder
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.busy ? "Обработка..." : "+ Из буфера"
                        textFormat: Text.PlainText
                        color: clipBtnArea.containsMouse ? Theme.uiAccent : Theme.uiText
                        font.family: Theme.uiFontMono
                        font.pixelSize: 11
                        font.bold: true
                    }
                    MouseArea {
                        id: clipBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.addClipboard()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 74
                    Layout.preferredHeight: 30
                    radius: root.rad8
                    color: clearBtnArea.containsMouse ? root.cDanger16 : Theme.uiElevated
                    border.width: 1
                    border.color: clearBtnArea.containsMouse ? Theme.uiDanger : Theme.uiBorder
                    visible: root.items.length > 0
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "Очистить"
                        textFormat: Text.PlainText
                        color: Theme.uiDanger
                        font.family: Theme.uiFontMono
                        font.pixelSize: 11
                    }
                    MouseArea {
                        id: clearBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.clearAll()
                    }
                }
            }

            // Баннер пропавших файлов (ленивый Loader)
            Loader {
                active: root.missingCount > 0
                visible: active
                Layout.fillWidth: true
                Layout.preferredHeight: active ? 28 : 0
                sourceComponent: Component {
                    Rectangle {
                        radius: root.rad8
                        color: root.cDanger16
                        border.width: 1
                        border.color: root.cDangerBorder

                        RowLayout {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                text: "Пропавшие файлы: " + root.missingCount
                                textFormat: Text.PlainText
                                color: Theme.uiDanger
                                font.family: Theme.uiFontMono
                                font.pixelSize: 10
                                font.bold: true
                            }
                            Text {
                                text: "Убрать пропавшие"
                                textFormat: Text.PlainText
                                color: Theme.uiDanger
                                font.family: Theme.uiFontMono
                                font.pixelSize: 10
                                font.underline: true
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.removeMissing()
                        }
                    }
                }
            }

            // Список элементов
            ListView {
                id: shelfList
                Layout.fillWidth: true
                Layout.preferredHeight: root.listPreferredHeight
                clip: true
                reuseItems: true
                cacheBuffer: 240
                pixelAligned: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height
                flickDeceleration: 3000
                spacing: 6
                model: root.items

                // Пустое состояние / подсказка D&D (ленивый Loader)
                Loader {
                    anchors.fill: parent
                    active: root.items.length === 0
                    visible: active
                    sourceComponent: Component {
                        Rectangle {
                            radius: root.rad10
                            color: dropArea.containsDrag ? root.cAccent10 : Theme.uiTrackBg
                            border.width: 1
                            border.color: dropArea.containsDrag ? Theme.uiAccent : Theme.uiBorderSubtle

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: dropArea.containsDrag ? "󰜮" : "󰏗"
                                    textFormat: Text.PlainText
                                    color: dropArea.containsDrag ? Theme.uiAccent : Theme.uiTextDim
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 20
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: dropArea.containsDrag
                                          ? "Отпусти, чтобы положить"
                                          : "Перетащи файлы сюда\nили нажми «+ Из буфера»"
                                    textFormat: Text.PlainText
                                    horizontalAlignment: Text.AlignHCenter
                                    color: dropArea.containsDrag ? Theme.uiAccent : Theme.uiTextDim
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 11
                                }
                            }
                        }
                    }
                }

                delegate: Rectangle {
                    id: itemCard
                    required property var modelData
                    readonly property bool isMissing: Boolean(modelData.missing)
                    readonly property bool isImg: Boolean(modelData._isImg)
                    readonly property color tintCol: root.kindTint(String(modelData.kind || "file"), isMissing)
                    readonly property color tintBg: Qt.alpha(tintCol, Theme.uiIsDark ? 0.16 : 0.12)
                    readonly property color tintBorder: Qt.alpha(tintCol, 0.35)

                    width: ListView.view ? ListView.view.width : 0
                    height: 48
                    radius: root.rad9
                    color: rowHover.containsMouse ? root.cRowHoverBg : Theme.uiElevated
                    border.width: 1
                    border.color: isMissing
                                  ? Theme.uiDanger
                                  : (rowHover.containsMouse ? Theme.uiBorderActive : Theme.uiBorderSubtle)

                    Behavior on color {
                        enabled: root.animEnabled
                        ColorAnimation { duration: Theme.uiDur(110) }
                    }

                    // Клик по телу карточки открывает файл/папку/URL (или копирует текст)
                    MouseArea {
                        id: rowHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openItem(itemCard.modelData)
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 6 }
                        spacing: 8

                        // Превью изображения (ленивый Loader) или иконка типа
                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: root.rad7
                            color: itemCard.tintBg
                            border.width: 1
                            border.color: itemCard.tintBorder
                            clip: itemCard.isImg

                            Loader {
                                id: thumbLoader
                                anchors.fill: parent
                                active: itemCard.isImg
                                sourceComponent: Component {
                                    Image {
                                        source: itemCard.modelData._imgSrc || ""
                                        sourceSize: Qt.size(32, 32)
                                        asynchronous: true
                                        cache: true
                                        fillMode: Image.PreserveAspectCrop
                                    }
                                }
                            }

                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                visible: !itemCard.isImg || thumbLoader.status !== Loader.Ready
                                text: itemCard.modelData._glyph || "󰈔"
                                textFormat: Text.PlainText
                                color: itemCard.tintCol
                                font.family: Theme.uiFontMono
                                font.pixelSize: 15
                            }
                        }

                        // Название и предвычисленные метаданные
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: itemCard.modelData.name || ""
                                textFormat: Text.PlainText
                                elide: itemCard.modelData.path ? Text.ElideMiddle : Text.ElideRight
                                color: itemCard.isMissing ? Theme.uiDanger : Theme.uiText
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                                font.bold: true
                                font.strikeout: itemCard.isMissing
                            }

                            Text {
                                Layout.fillWidth: true
                                text: itemCard.modelData._meta || ""
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: itemCard.isMissing ? Theme.uiDanger : Theme.uiTextDim
                                font.family: Theme.uiFontMono
                                font.pixelSize: 9
                            }
                        }

                        // Действия на элементе
                        RowLayout {
                            spacing: 3

                            RowIconBtn {
                                visible: Boolean(itemCard.modelData._canEdit)
                                glyph: "✎"
                                baseColor: Theme.uiAccent
                                hoverTextColor: Theme.uiAccent
                                hoverBg: root.cAccent22
                                onTriggered: EditorService.openFile(itemCard.modelData.path, 0)
                            }

                            RowIconBtn {
                                visible: Boolean(itemCard.modelData._canOpen)
                                glyph: "↗"
                                baseColor: Theme.uiTextDim
                                hoverTextColor: Theme.uiInfo
                                hoverBg: root.cInfo22
                                onTriggered: root.openItem(itemCard.modelData)
                            }

                            RowIconBtn {
                                visible: !itemCard.isMissing
                                glyph: "⧉"
                                baseColor: Theme.uiTextDim
                                hoverTextColor: Theme.uiAccent
                                hoverBg: root.cAccent22
                                onTriggered: root.copySingleItem(itemCard.modelData)
                            }

                            RowIconBtn {
                                glyph: "×"
                                glyphPx: 14
                                baseColor: Theme.uiTextDim
                                hoverTextColor: Theme.uiDanger
                                hoverBg: root.cDanger20
                                onTriggered: root.removeItem(itemCard.modelData.id)
                            }
                        }
                    }
                }
            }

            // Пакетные действия (2 аккуратных ряда)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: root.items.length > 0

                // Ряд 1: Копировать файлы / Копировать текст
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        visible: root.fileCount > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 29
                        radius: root.rad8
                        color: copyFilesArea.containsMouse ? root.cAccentLight : Theme.uiAccent
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "Копировать файлы (" + root.fileCount + ")"
                            textFormat: Text.PlainText
                            color: Theme.uiOnAccent
                            font.family: Theme.uiFontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                        MouseArea {
                            id: copyFilesArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const paths = root.itemStats.filePaths;
                                if (paths.length > 0) root.runHelper("copy-uris-stdin", JSON.stringify(paths));
                            }
                        }
                    }

                    Rectangle {
                        visible: root.textCount > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 29
                        radius: root.rad8
                        color: root.fileCount === 0
                               ? (copyTextArea.containsMouse ? root.cAccentLight : Theme.uiAccent)
                               : (copyTextArea.containsMouse ? root.cAccent16 : Theme.uiElevated)
                        border.width: root.fileCount === 0 ? 0 : 1
                        border.color: copyTextArea.containsMouse ? Theme.uiBorderActive : Theme.uiBorder
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "Копировать текст (" + root.textCount + ")"
                            textFormat: Text.PlainText
                            color: root.fileCount === 0 ? Theme.uiOnAccent : Theme.uiText
                            font.family: Theme.uiFontMono
                            font.pixelSize: 10
                            font.bold: root.fileCount === 0
                        }
                        MouseArea {
                            id: copyTextArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const tItems = root.itemStats.textItems;
                                const parts = [];
                                for (let i = 0; i < tItems.length; i++) {
                                    parts.push(tItems[i].text || tItems[i].name || "");
                                }
                                const joined = parts.join("\n");
                                if (joined) root.runHelper("copy-text-stdin", joined);
                            }
                        }
                    }
                }

                // Ряд 2: ZIP / Bridge / В заметки
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    BatchBtn {
                        label: "ZIP"
                        enabledBtn: root.fileCount > 0
                        onTriggered: {
                            const paths = root.itemStats.filePaths;
                            if (paths.length > 0) root.runHelper("pack-zip-stdin", JSON.stringify(paths));
                        }
                    }

                    BatchBtn {
                        label: "Bridge"
                        onTriggered: {
                            const paths = root.itemStats.filePaths;
                            if (paths.length > 0) root.runHelper("copy-uris-stdin", JSON.stringify(paths));
                            Quickshell.execDetached(["quickshell", "ipc", "call", "devicebridge", "open"]);
                        }
                    }

                    BatchBtn {
                        label: "В заметки"
                        onTriggered: root.sendToNotes()
                    }
                }
            }

            // P2P Croc панель (отправка + приём по коду, доступна даже на пустой полке)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    BatchBtn {
                        label: root.crocActive && root.crocDirection === "send" ? "Отменить P2P" : "P2P Send (croc)"
                        enabledBtn: root.crocActive || root.fileCount > 0
                        onTriggered: {
                            if (root.crocActive) root.cancelCroc();
                            else root.startCrocSend();
                        }
                    }

                    BatchBtn {
                        label: root.crocRecvOpen ? "Скрыть код" : "Receive by code"
                        enabledBtn: !root.crocActive
                        onTriggered: root.crocRecvOpen = !root.crocRecvOpen
                    }
                }

                // Активный код отправки + прогресс
                Rectangle {
                    visible: root.crocActive
                    Layout.fillWidth: true
                    Layout.preferredHeight: crocCol.implicitHeight + 14
                    radius: root.rad9
                    color: root.cAccent10
                    border.width: 1
                    border.color: Theme.uiAccent

                    ColumnLayout {
                        id: crocCol
                        anchors.fill: parent
                        anchors.margins: 7
                        spacing: 5

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: root.crocCode !== ""
                                      ? root.crocCode
                                      : (root.crocDirection === "recv" ? "Подключение к отправителю…" : "Генерация P2P кода…")
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                color: Theme.uiAccent
                                font.family: Theme.uiFontMono
                                font.pixelSize: root.crocCode !== "" ? 13 : 10
                                font.bold: true
                            }

                            Rectangle {
                                visible: root.crocCode !== ""
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: Math.ceil(cpCodeTxt.implicitWidth) + 12
                                radius: root.rad6
                                color: Theme.uiAccent
                                Text {
                                    id: cpCodeTxt
                                    anchors.centerIn: parent
                                    text: "Copy"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    color: Theme.uiOnAccent
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Quickshell.execDetached(["wl-copy", "--", root.crocCode]);
                                        root.flash("Код скопирован: " + root.crocCode, false);
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: 22
                                radius: root.rad6
                                color: root.cDanger16
                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    color: Theme.uiDanger
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.cancelCroc()
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 5
                            radius: 2.5
                            color: Theme.uiElevated
                            clip: true
                            Rectangle {
                                height: parent.height
                                width: Math.round(parent.width * (root.crocPct / 100.0))
                                radius: 2.5
                                color: Theme.uiAccent
                            }
                        }
                    }
                }

                // Мини-поле Receive by code
                RowLayout {
                    visible: root.crocRecvOpen && !root.crocActive
                    Layout.fillWidth: true
                    spacing: 6

                    TextField {
                        id: crocCodeInput
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        placeholderText: "croc code (e.g. 1234-word-word)"
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                        color: Theme.uiText
                        placeholderTextColor: Theme.uiTextDim
                        selectByMouse: true
                        clip: true
                        background: Rectangle {
                            radius: root.rad7
                            color: Theme.uiElevated
                            border.width: 1
                            border.color: crocCodeInput.activeFocus ? Theme.uiAccent : Theme.uiBorder
                        }
                        onAccepted: {
                            const c = text;
                            text = "";
                            root.startCrocRecv(c);
                        }
                        Keys.onEscapePressed: root.crocRecvOpen = false
                    }

                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 58
                        radius: root.rad7
                        color: Theme.uiAccent
                        Text {
                            anchors.centerIn: parent
                            text: "Recv"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: Theme.uiOnAccent
                            font.family: Theme.uiFontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const c = crocCodeInput.text;
                                crocCodeInput.text = "";
                                root.startCrocRecv(c);
                            }
                        }
                    }
                }
            }

            // Тост-статус
            Text {
                visible: root.statusMsg.length > 0
                Layout.fillWidth: true
                text: root.statusMsg
                textFormat: Text.PlainText
                color: root.statusIsError ? Theme.uiDanger : Theme.uiAccent
                font.family: Theme.uiFontMono
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
    }
}
