pragma ComponentBehavior: Bound
// =========================================================================
// [Studio] ARCHIVE STUDIO — Visual Archive Manager & Creator
// - Supports .zip, .tar.*, .tar.zst, .7z, .rar (native C++20 studio_archive_helper)
// - Folder tree navigation with breadcrumbs, search, sort & compression ratio
// - Inline password prompt (in-memory only, NEVER persisted to disk)
// - Checkbox selective extraction: «Сюда», «В новую папку», «Выбрать папку»
// - Double-click text/code entry -> extract to temp & edit in CodeEditor
//   with «ВНУТРИ АРХИВА» badge + update-in-archive / save-copy-beside flow
// - Create/Pack mode (+ StudioDock multi-drop): format, level 0..9, optional
//   password, live progress bar + Dynamic Island completion toast
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: arRoot
    anchors.fill: parent

    readonly property string archiveHelper: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_archive_helper"
    readonly property string activePath: StudioRouter.activePath

    // --- Mode: "browse" | "pack" ---
    property string viewMode: (StudioRouter.activePayload && StudioRouter.activePayload.mode === "pack") || activePath === "" ? "pack" : "browse"

    // --- Browse Archive State ---
    property string archiveFormat: ""
    property bool archiveUpdatable: false
    property int totalFiles: 0
    property int totalSize: 0
    property int packedSize: 0
    property int ratioPct: 0
    property bool encrypted: false
    readonly property string secretHelperBin: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/secret_helper").toString().replace(/^file:\/\//, "")
    )
    property string _pendingKeyringPwd: ""
    property string keyringHint: ""

    function archiveKeyringKey(): string {
        const p = String(arRoot.archivePath || "");
        const idx = p.lastIndexOf("/");
        const base = idx >= 0 ? p.slice(idx + 1) : p;
        return "archive:" + (base || "default");
    }

    function fetchArchivePwdFromKeyring(): void {
        if (!arRoot.archivePath || kpGetProc.running) return;
        keyringHint = "Поиск в KeePassXC…";
        kpGetProc.command = [arRoot.secretHelperBin, "--get", "devx-archive", arRoot.archiveKeyringKey()];
        kpGetProc.running = true;
    }

    function saveArchivePwdToKeyring(pwd: string): void {
        if (!arRoot.archivePath || !pwd || kpSetProc.running) return;
        _pendingKeyringPwd = pwd + "\n";
        keyringHint = "Сохранение в KeePassXC…";
        kpSetProc.command = [arRoot.secretHelperBin, "--set-stdin", "devx-archive", arRoot.archiveKeyringKey()];
        kpSetProc.stdinEnabled = true;
        kpSetProc.running = true;
    }

    Process {
        id: kpGetProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw || raw.startsWith("{")) {
                    arRoot.keyringHint = "Откройте KeePassXC (или запись не найдена)";
                    return;
                }
                arRoot.sessionPassword = raw;
                arRoot.keyringHint = "Пароль получен из KeePassXC";
                arRoot.needsPassword = false;
                arRoot.loadArchiveList();
            }
        }
    }

    Process {
        id: kpSetProc
        stdinEnabled: true
        onStarted: {
            if (arRoot._pendingKeyringPwd !== "") {
                write(arRoot._pendingKeyringPwd);
                arRoot._pendingKeyringPwd = "";
            }
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse((text || "").trim() || "{}");
                    arRoot.keyringHint = r.ok ? "Сохранено в KeePassXC" : "Разблокируйте KeePassXC";
                } catch (e) {
                    arRoot.keyringHint = "Ошибка KeePassXC";
                }
            }
        }
    }

    property bool needsPassword: false
    property string sessionPassword: "" // in-memory ONLY, cleared on close/switch

    property var allEntries: []
    property string currentDir: "" // "" = root, e.g. "src/utils"
    property string searchQuery: ""
    property string _pendingSearch: ""
    property string sortBy: "name" // "name" | "size" | "ratio"
    property var checkedPaths: []
    property bool loading: false
    property bool customDestOpen: false
    property string customDestPath: Quickshell.env("HOME") + "/Downloads"
    property bool addEntryOpen: false
    property int selectedRowIdx: -1
    property bool browseDropActive: false

    // --- Quick Look Modal State ---
    property bool quickLookOpen: false
    property string quickLookKind: ""      // "text" | "image" | "binary"
    property string quickLookName: ""
    property string quickLookInnerPath: ""
    property string quickLookTempPath: ""
    property string quickLookText: ""
    property int quickLookSize: 0
    property bool quickLookTruncated: false

    // --- Pack / Create Archive State ---
    property var packFiles: []
    property string packFormat: "zip" // "zip" | "tar.gz" | "tar.xz" | "tar.zst" | "7z"
    property int packLevel: 6
    property string packPassword: "" // in-memory ONLY
    property string packOutputPath: Quickshell.env("HOME") + "/Downloads/archive.zip"
    property bool packing: false
    property int packPct: 0
    property string packCurFile: ""

    property string statusMsg: ""
    property bool statusIsErr: false

    // Synthesize visible items inside currentDir (or flat filtered results when searching)
    readonly property var visibleItems: {
        let q = searchQuery.trim().toLowerCase();
        let out = [];
        let dirMap = {};

        if (q !== "") {
            for (let i = 0; i < allEntries.length; i++) {
                let e = allEntries[i];
                if ((e.path || "").toLowerCase().indexOf(q) !== -1) {
                    out.push(e);
                }
            }
        } else {
            let prefix = currentDir === "" ? "" : (currentDir + "/");
            for (let i = 0; i < allEntries.length; i++) {
                let e = allEntries[i];
                let p = e.path || "";
                if (prefix !== "" && !p.startsWith(prefix)) continue;
                let rest = prefix !== "" ? p.slice(prefix.length) : p;
                if (!rest) continue;
                let slash = rest.indexOf("/");
                if (slash === -1) {
                    if (e.isDir) {
                        if (!dirMap[p]) {
                            dirMap[p] = { path: p, name: rest, isDir: true, size: 0, packedSize: 0, mtime: e.mtime || "", encrypted: !!e.encrypted };
                        }
                    } else {
                        out.push(e);
                    }
                } else {
                    let subName = rest.slice(0, slash);
                    let subPath = prefix + subName;
                    if (!dirMap[subPath]) {
                        dirMap[subPath] = { path: subPath, name: subName, isDir: true, size: 0, packedSize: 0, mtime: "", encrypted: !!e.encrypted };
                    }
                    dirMap[subPath].size += (e.size || 0);
                    dirMap[subPath].packedSize += (e.packedSize || 0);
                }
            }
            for (let k in dirMap) out.push(dirMap[k]);
        }

        out.sort((a, b) => {
            if (a.isDir !== b.isDir) return a.isDir ? -1 : 1;
            if (sortBy === "size") return (b.size || 0) - (a.size || 0);
            if (sortBy === "ratio") {
                let ra = a.size > 0 ? (1 - a.packedSize / a.size) : 0;
                let rb = b.size > 0 ? (1 - b.packedSize / b.size) : 0;
                return rb - ra;
            }
            return (a.name || "").localeCompare(b.name || "");
        });
        return out;
    }

    readonly property var breadcrumbs: {
        let arr = [{ label: "Корень", dir: "" }];
        if (currentDir !== "") {
            let parts = currentDir.split("/");
            let acc = "";
            for (let i = 0; i < parts.length; i++) {
                if (!parts[i]) continue;
                acc = acc === "" ? parts[i] : (acc + "/" + parts[i]);
                arr.push({ label: parts[i], dir: acc });
            }
        }
        return arr;
    }

    function fmtSize(n) {
        let v = Number(n) || 0;
        if (v < 1024) return v + " B";
        if (v < 1048576) return (v / 1024).toFixed(1) + " KB";
        if (v < 1073741824) return (v / 1048576).toFixed(2) + " MB";
        return (v / 1073741824).toFixed(2) + " GB";
    }

    function showStatus(msg, isErr) {
        statusMsg = msg || "";
        statusIsErr = !!isErr;
        if (msg) statusClearTimer.restart();
    }

    Timer {
        id: statusClearTimer
        interval: 4200
        repeat: false
        onTriggered: { arRoot.statusMsg = ""; arRoot.statusIsErr = false; }
    }

    Timer {
        id: searchDebounce
        interval: 80
        repeat: false
        onTriggered: arRoot.searchQuery = arRoot._pendingSearch
    }

    function initFromRouter() {
        sessionPassword = "";
        packPassword = "";
        checkedPaths = [];
        currentDir = "";
        searchQuery = "";
        needsPassword = false;
        selectedRowIdx = -1;
        addEntryOpen = false;
        quickLookOpen = false;
        let payload = StudioRouter.activePayload || {};
        if (payload.mode === "pack" && Array.isArray(payload.files) && payload.files.length > 0) {
            viewMode = "pack";
            packFiles = payload.files.slice();
            let first = packFiles[0];
            let slash = first.lastIndexOf("/");
            let parentDir = slash > 0 ? first.slice(0, slash) : (Quickshell.env("HOME") + "/Downloads");
            let base = slash >= 0 ? first.slice(slash + 1) : "archive";
            packOutputPath = parentDir + "/" + base + "." + packFormat;
        } else if (activePath !== "") {
            viewMode = "browse";
            loadArchiveList();
        } else {
            viewMode = "pack";
        }
    }

    onActivePathChanged: initFromRouter()
    Component.onCompleted: initFromRouter()
    Component.onDestruction: {
        statusClearTimer.stop();
        searchDebounce.stop();
        sessionPassword = "";
        packPassword = "";
    }

    function isChecked(p) {
        return checkedPaths.indexOf(p) !== -1;
    }

    function toggleCheck(p) {
        let next = checkedPaths.slice();
        let idx = next.indexOf(p);
        if (idx === -1) next.push(p);
        else next.splice(idx, 1);
        checkedPaths = next;
    }

    function selectAllVisible() {
        let next = [];
        for (let i = 0; i < visibleItems.length; i++) next.push(visibleItems[i].path);
        checkedPaths = next;
    }

    function updatePackOutputExt(newFmt) {
        packFormat = newFmt;
        let p = packOutputPath || (Quickshell.env("HOME") + "/Downloads/archive");
        p = p.replace(/\.(tar\.gz|tar\.xz|tar\.zst|zip|7z)$/i, "");
        packOutputPath = p + "." + newFmt;
    }

    function addPackFile(rawPath) {
        let p = StudioRouter.normalizePath(rawPath);
        if (!p) return;
        if (packFiles.indexOf(p) !== -1) return;
        let next = packFiles.slice();
        next.push(p);
        packFiles = next;
    }

    // --- Backend Async Calls (native C++20) ---
    function loadArchiveList() {
        if (!activePath) return;
        loading = true;
        listProc.pendingStdin = JSON.stringify({ password: sessionPassword });
        listProc.command = [archiveHelper, "--list-stdin", activePath];
        listProc.running = false;
        listProc.running = true;
    }

    function extractSelected(mode, customDest) {
        if (!activePath) return;
        loading = true;
        const opts = {
            mode: mode,
            entries: checkedPaths.length > 0 ? checkedPaths : null,
            password: sessionPassword
        };
        extractProc.pendingStdin = JSON.stringify(opts);
        extractProc.command = [archiveHelper, "--extract-stdin", activePath, customDest || ""];
        extractProc.running = false;
        extractProc.running = true;
    }

    function openEntryInCodeEditor(entry) {
        if (!entry || entry.isDir || !activePath) return;
        loading = true;
        tempExtProc.pendingStdin = JSON.stringify({ password: sessionPassword });
        tempExtProc.command = [archiveHelper, "--extract-temp-stdin", activePath, entry.path];
        tempExtProc.running = false;
        tempExtProc.running = true;
    }

    function addEntriesToArchive(filePaths) {
        if (!activePath || !archiveUpdatable) {
            showStatus("Добавление поддерживается только для открытых .zip / .7z (RW)", true);
            return;
        }
        const cleaned = [];
        for (let i = 0; i < (filePaths || []).length; i++) {
            const p = StudioRouter.normalizePath(filePaths[i]);
            if (p && p !== activePath) cleaned.push(p);
        }
        if (cleaned.length === 0) return;
        loading = true;
        addEntryProc.pendingStdin = JSON.stringify({
            files: cleaned,
            dir: currentDir,
            password: sessionPassword
        });
        addEntryProc.command = [archiveHelper, "--add-entries-stdin", activePath];
        addEntryProc.running = false;
        addEntryProc.running = true;
    }

    function openQuickLook(entry) {
        if (!entry || entry.isDir || !activePath) return;
        loading = true;
        previewProc.pendingStdin = JSON.stringify({ password: sessionPassword });
        previewProc.command = [archiveHelper, "--preview-stdin", activePath, entry.path];
        previewProc.running = false;
        previewProc.running = true;
    }

    Connections {
        target: StudioRouter
        function onDropFilesIntoArchiveRequested(filePaths) {
            if (StudioRouter.activeStudioId !== "ArchiveStudio") return;
            if (arRoot.viewMode === "browse" && arRoot.archiveUpdatable) {
                arRoot.addEntriesToArchive(filePaths);
            } else {
                arRoot.viewMode = "pack";
                for (let i = 0; i < (filePaths || []).length; i++) arRoot.addPackFile(filePaths[i]);
            }
        }
    }

    Keys.onPressed: (ev) => {
        if (ev.key === Qt.Key_Escape && arRoot.quickLookOpen) {
            arRoot.quickLookOpen = false;
            ev.accepted = true;
        } else if (ev.key === Qt.Key_Space && arRoot.viewMode === "browse") {
            if (arRoot.quickLookOpen) {
                arRoot.quickLookOpen = false;
                ev.accepted = true;
            } else if (arRoot.selectedRowIdx >= 0 && arRoot.selectedRowIdx < arRoot.visibleItems.length) {
                const it = arRoot.visibleItems[arRoot.selectedRowIdx];
                if (it && !it.isDir) {
                    arRoot.openQuickLook(it);
                    ev.accepted = true;
                }
            }
        }
    }

    function startPackArchive() {
        if (packFiles.length === 0 || !packOutputPath.trim()) {
            showStatus("Добавьте файлы и укажите имя архива", true);
            return;
        }
        packing = true;
        packPct = 5;
        packCurFile = "Подготовка...";
        const opts = {
            files: packFiles,
            format: packFormat,
            level: packLevel,
            password: (packFormat === "7z" || packFormat === "zip") ? packPassword : ""
        };
        packProc.pendingStdin = JSON.stringify(opts);
        packProc.command = [archiveHelper, "--pack-stdin", packOutputPath.trim()];
        packProc.running = false;
        packProc.running = true;
    }

    Process {
        id: listProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: {
            if (pendingStdin !== "") {
                write(pendingStdin + "\n");
                pendingStdin = "";
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                arRoot.loading = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        if (res.needsPassword) {
                            arRoot.needsPassword = true;
                            arRoot.showStatus(res.error || "Введите пароль архива", true);
                        } else {
                            arRoot.showStatus(res.error || "Ошибка чтения архива", true);
                        }
                        return;
                    }
                    arRoot.needsPassword = false;
                    arRoot.archiveFormat = res.format || "";
                    arRoot.archiveUpdatable = !!res.updatable;
                    arRoot.totalFiles = res.totalFiles || 0;
                    arRoot.totalSize = res.totalSize || 0;
                    arRoot.packedSize = res.packedSize || 0;
                    arRoot.ratioPct = res.ratioPct || 0;
                    arRoot.encrypted = !!res.encrypted;
                    arRoot.allEntries = res.entries || [];
                } catch (e) {
                    arRoot.showStatus("Ошибка разбора списка архива", true);
                }
            }
        }
    }

    Process {
        id: extractProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: {
            if (pendingStdin !== "") {
                write(pendingStdin + "\n");
                pendingStdin = "";
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                arRoot.loading = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        if (res.needsPassword) arRoot.needsPassword = true;
                        arRoot.showStatus(res.error || "Ошибка распаковки", true);
                        SystemState.showHwOsd("\uf1c6", "ArchiveStudio", res.error || "Ошибка распаковки", true);
                        return;
                    }
                    let msg = "Извлечено " + (res.count || 0) + " элементов → " + StudioRouter.shortenPath(res.dest || "");
                    arRoot.showStatus(msg, false);
                    SystemState.showHwOsd("\uf1c6", "ArchiveStudio", msg, false);
                    arRoot.customDestOpen = false;
                } catch (e) {
                    arRoot.showStatus("Ошибка обработки ответа распаковки", true);
                }
            }
        }
    }

    Process {
        id: tempExtProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: {
            if (pendingStdin !== "") {
                write(pendingStdin + "\n");
                pendingStdin = "";
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                arRoot.loading = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        if (res.needsPassword) arRoot.needsPassword = true;
                        arRoot.showStatus(res.error || "Не удалось открыть файл из архива", true);
                        return;
                    }
                    // Push ArchiveStudio to StudioRouter.navStack so Esc in CodeEditor returns cleanly
                    let stack = StudioRouter.navStack.slice();
                    stack.push({
                        sourceType: "studio",
                        sourceId: "ArchiveStudio",
                        path: StudioRouter.activePath,
                        returnDir: "",
                        returnFilePath: "",
                        sourceRect: StudioRouter.sourceRect
                    });
                    StudioRouter.navStack = stack;
                    StudioRouter.visible = false;
                    EditorService.openArchiveEntry(
                        res.tempPath,
                        res.archivePath,
                        res.innerPath,
                        !!res.updatable,
                        arRoot.sessionPassword
                    );
                } catch (e) {
                    arRoot.showStatus("Ошибка открытия файла из архива", true);
                }
            }
        }
    }

    Process {
        id: addEntryProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: {
            if (pendingStdin !== "") {
                write(pendingStdin + "\n");
                pendingStdin = "";
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                arRoot.loading = false;
                try {
                    const res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        if (res.needsPassword) arRoot.needsPassword = true;
                        arRoot.showStatus(res.error || "Ошибка добавления в архив", true);
                        return;
                    }
                    arRoot.addEntryOpen = false;
                    arRoot.showStatus(res.message || "Файлы добавлены в архив", false);
                    arRoot.loadArchiveList();
                } catch (e) {
                    arRoot.showStatus("Ошибка обработки ответа добавления", true);
                }
            }
        }
    }

    Process {
        id: previewProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: {
            if (pendingStdin !== "") {
                write(pendingStdin + "\n");
                pendingStdin = "";
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                arRoot.loading = false;
                try {
                    const res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        if (res.needsPassword) arRoot.needsPassword = true;
                        arRoot.showStatus(res.error || "Не удалось открыть предпросмотр", true);
                        return;
                    }
                    arRoot.quickLookKind = res.kind || "binary";
                    arRoot.quickLookName = res.name || "";
                    arRoot.quickLookInnerPath = res.innerPath || "";
                    arRoot.quickLookTempPath = res.path || "";
                    arRoot.quickLookText = res.text || "";
                    arRoot.quickLookSize = res.size || 0;
                    arRoot.quickLookTruncated = !!res.truncated;
                    arRoot.quickLookOpen = true;
                } catch (e) {
                    arRoot.showStatus("Ошибка разбора предпросмотра", true);
                }
            }
        }
    }

    Process {
        id: packProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: {
            if (pendingStdin !== "") {
                write(pendingStdin + "\n");
                pendingStdin = "";
            }
        }
        stdout: SplitParser {
            onRead: (line) => {
                let s = String(line || "").trim();
                if (!s) return;
                try {
                    let msg = JSON.parse(s);
                    if (msg.type === "progress") {
                        arRoot.packPct = msg.pct || 0;
                        arRoot.packCurFile = msg.file || "";
                    } else if (msg.type === "done") {
                        arRoot.packing = false;
                        arRoot.packPassword = ""; // wipe password immediately
                        if (msg.ok) {
                            arRoot.packPct = 100;
                            let info = "Упаковано: " + StudioRouter.baseName(msg.path) + " (" + arRoot.fmtSize(msg.size) + ")";
                            arRoot.showStatus(info, false);
                            SystemState.showHwOsd("\uf1c6", "ArchiveStudio", info, false);
                            StudioRouter.activePath = msg.path;
                            StudioRouter.recordRecent("ArchiveStudio", msg.path);
                            arRoot.viewMode = "browse";
                            arRoot.loadArchiveList();
                        } else {
                            arRoot.showStatus(msg.error || "Ошибка упаковки", true);
                            SystemState.showHwOsd("\uf1c6", "ArchiveStudio", msg.error || "Ошибка упаковки", true);
                        }
                    }
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // MAIN UI LAYOUT
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Top Mode & Telemetry Strip
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            color: Qt.alpha(Theme.uiCard, 0.65)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                StudioSegmentedBar_UX {
                    trackHeight: 28
                    fontSize: 10
                    items: arRoot.activePath !== ""
                           ? [{ value: "browse", label: "Обзор архива" }, { value: "pack", label: "+ Создать архив" }]
                           : [{ value: "pack", label: "+ Создать архив" }]
                    currentValue: arRoot.viewMode
                    onSelected: (v) => arRoot.viewMode = v
                }

                // Telemetry badges in browse mode
                Row {
                    visible: arRoot.viewMode === "browse" && arRoot.archiveFormat !== ""
                    spacing: 6
                    Layout.alignment: Qt.AlignVCenter

                    Rectangle {
                        height: 22; width: fmtTag.implicitWidth + 12; radius: Theme.uiRad(5)
                        color: Qt.alpha(Theme.uiAccent, 0.16); border.width: 1; border.color: Qt.alpha(Theme.uiAccent, 0.5)
                        Text { id: fmtTag; anchors.centerIn: parent; text: arRoot.archiveFormat + (arRoot.archiveUpdatable ? " · RW" : " · RO"); textFormat: Text.PlainText; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: arRoot.totalFiles + " файлов · " + arRoot.fmtSize(arRoot.packedSize) + " / " + arRoot.fmtSize(arRoot.totalSize) + " (−" + arRoot.ratioPct + "%)"
                        textFormat: Text.PlainText
                        color: Theme.uiTextDim
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                    }
                }

                Item { Layout.fillWidth: true }

                StudioButton_UX {
                    implicitHeight: 26; fontSize: 10
                    visible: arRoot.viewMode === "browse" && arRoot.archiveUpdatable
                    active: arRoot.addEntryOpen
                    label: "+ Добавить файлы"
                    onTriggered: arRoot.addEntryOpen = !arRoot.addEntryOpen
                }

                StudioButton_UX {
                    implicitHeight: 26; fontSize: 10
                    visible: arRoot.viewMode === "browse" && (arRoot.encrypted || arRoot.needsPassword)
                    label: arRoot.sessionPassword !== "" ? "\uf09c Пароль задан" : "\uf023 Пароль"
                    mono: true
                    onTriggered: arRoot.needsPassword = !arRoot.needsPassword
                }
            }
        }

        // Lazy Inline Password Prompt Bar (in-memory only)
        Loader {
            active: arRoot.viewMode === "browse" && arRoot.needsPassword
            visible: active
            Layout.fillWidth: true
            Layout.preferredHeight: active ? 40 : 0
            sourceComponent: Rectangle {
                color: Qt.alpha(Theme.uiWarning, Theme.uiIsDark ? 0.16 : 0.12)
                Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Qt.alpha(Theme.uiWarning, 0.5) }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 12
                    spacing: 8
                    Text {
                        text: "\uf023 Пароль архива (не сохраняется):"
                        textFormat: Text.PlainText
                        color: Theme.uiWarning
                        font.family: Theme.uiFontDisplay; font.pixelSize: 11; font.bold: true
                    }
                    Rectangle {
                        Layout.preferredWidth: 220; Layout.preferredHeight: 26
                        radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiBg, 0.85)
                        border.width: 1; border.color: Theme.uiWarning
                        TextInput {
                            id: pwdIn
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            echoMode: TextInput.Password
                            selectByMouse: true
                            clip: true
                            color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 11
                            onAccepted: {
                                arRoot.sessionPassword = text;
                                arRoot.needsPassword = false;
                                arRoot.loadArchiveList();
                            }
                        }
                    }
                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        label: "Открыть"
                        primary: true
                        onTriggered: {
                            arRoot.sessionPassword = pwdIn.text;
                            arRoot.needsPassword = false;
                            arRoot.loadArchiveList();
                        }
                    }
                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        label: "\uf084 Из KeePassXC"
                        mono: true
                        onTriggered: arRoot.fetchArchivePwdFromKeyring()
                    }
                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        label: "\uf0c7 В KeePassXC"
                        mono: true
                        enabled: pwdIn.text.length > 0
                        onTriggered: arRoot.saveArchivePwdToKeyring(pwdIn.text)
                    }
                    Text {
                        visible: arRoot.keyringHint !== ""
                        text: arRoot.keyringHint
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: Theme.uiTextDim
                        font.family: Theme.uiFontMono; font.pixelSize: 9
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Item { visible: arRoot.keyringHint === ""; Layout.fillWidth: true }
                }
            }
        }

        // =====================================================================
        // LAZY MODE A: BROWSE & SELECTIVE EXTRACT
        // =====================================================================
        Loader {
            active: arRoot.viewMode === "browse"
            visible: active
            Layout.fillWidth: true
            Layout.fillHeight: true
            sourceComponent: ColumnLayout {
                spacing: 0

                // Breadcrumbs + Search + Sort Bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    color: Qt.alpha(Theme.uiBg, 0.45)
                    Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12; anchors.rightMargin: 12
                        spacing: 6

                        Row {
                            spacing: 4
                            Layout.fillWidth: true
                            clip: true
                            Repeater {
                                model: arRoot.breadcrumbs
                                delegate: Row {
                                    id: bcItem
                                    required property var modelData
                                    required property int index
                                    spacing: 4
                                    Text {
                                        visible: bcItem.index > 0
                                        text: "/"
                                        textFormat: Text.PlainText
                                        color: Theme.uiTextDim
                                        font.family: Theme.uiFontMono; font.pixelSize: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Rectangle {
                                        height: 22; width: bcTxt.implicitWidth + 12; radius: Theme.uiRad(5)
                                        color: bcM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.16) : "transparent"
                                        Text {
                                            id: bcTxt
                                            anchors.centerIn: parent
                                            text: bcItem.modelData.label
                                            textFormat: Text.PlainText
                                            color: bcItem.index === arRoot.breadcrumbs.length - 1 ? Theme.uiAccent : Theme.uiText
                                            font.family: Theme.uiFontMono; font.pixelSize: 10
                                            font.bold: bcItem.index === arRoot.breadcrumbs.length - 1
                                        }
                                        MouseArea {
                                            id: bcM
                                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: arRoot.currentDir = bcItem.modelData.dir
                                        }
                                    }
                                }
                            }
                        }

                        // Search inside archive (80ms debounced)
                        Rectangle {
                            Layout.preferredWidth: 190; Layout.preferredHeight: 26
                            radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiCard, 0.85)
                            border.width: 1; border.color: arSearchIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                            TextInput {
                                id: arSearchIn
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                selectByMouse: true
                                clip: true
                                color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                onTextEdited: {
                                    arRoot._pendingSearch = text;
                                    searchDebounce.restart();
                                }
                                Text { visible: arSearchIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "\uf002 Поиск в архиве..."; textFormat: Text.PlainText; color: Theme.uiTextDim; opacity: 0.6; font.family: Theme.uiFontMono; font.pixelSize: 10 }
                            }
                        }

                        StudioButton_UX {
                            implicitHeight: 26; fontSize: 10
                            label: "Сорт: " + (arRoot.sortBy === "name" ? "Имя" : (arRoot.sortBy === "size" ? "Размер" : "Сжатие"))
                            onTriggered: {
                                if (arRoot.sortBy === "name") arRoot.sortBy = "size";
                                else if (arRoot.sortBy === "size") arRoot.sortBy = "ratio";
                                else arRoot.sortBy = "name";
                            }
                        }
                    }
                }

                // Lazy Inline Add-Files-To-Open-Archive Bar (.zip / .7z)
                Loader {
                    active: arRoot.addEntryOpen && arRoot.archiveUpdatable
                    visible: active
                    Layout.fillWidth: true
                    Layout.preferredHeight: active ? 38 : 0
                    sourceComponent: Rectangle {
                        color: Qt.alpha(Theme.uiAccent, 0.12)
                        Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiAccent }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12; anchors.rightMargin: 12
                            spacing: 6
                            Text {
                                text: "Добавить в " + (arRoot.currentDir !== "" ? (arRoot.currentDir + "/") : "корень") + ":"
                                textFormat: Text.PlainText
                                color: Theme.uiAccent
                                font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 24
                                radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiBg, 0.9)
                                border.width: 1; border.color: Theme.uiAccent
                                TextInput {
                                    id: addToZipIn
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    verticalAlignment: Text.AlignVCenter
                                    color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                    selectByMouse: true; clip: true
                                    Component.onCompleted: forceActiveFocus()
                                    onAccepted: {
                                        if (text.trim() !== "") {
                                            arRoot.addEntriesToArchive([text.trim()]);
                                            text = "";
                                        }
                                    }
                                    Text {
                                        visible: addToZipIn.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Путь к файлу/папке (или перетащите файлы прямо в список)…"
                                        textFormat: Text.PlainText
                                        color: Theme.uiTextDim; opacity: 0.6; font.family: Theme.uiFontMono; font.pixelSize: 10
                                    }
                                }
                            }
                            StudioButton_UX {
                                implicitHeight: 24; fontSize: 10; primary: true; label: "Добавить"
                                onTriggered: {
                                    if (addToZipIn.text.trim() !== "") {
                                        arRoot.addEntriesToArchive([addToZipIn.text.trim()]);
                                        addToZipIn.text = "";
                                    }
                                }
                            }
                            StudioButton_UX { implicitHeight: 24; hPad: 8; fontSize: 10; label: "×"; onTriggered: arRoot.addEntryOpen = false }
                        }
                    }
                }

                // Tree Entries ListView (with DropArea for .zip/.7z + Quick Look button)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        anchors.fill: parent
                        clip: true
                        reuseItems: true
                        pixelAligned: true
                        model: arRoot.visibleItems
                        cacheBuffer: 240
                        boundsBehavior: Flickable.StopAtBounds

                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: entRow
                            required property var modelData
                            required property int index
                            readonly property bool checked: arRoot.isChecked(modelData.path)
                            readonly property bool isSelRow: index === arRoot.selectedRowIdx
                            readonly property int itemRatio: (modelData.size > 0 && modelData.packedSize > 0)
                                                             ? Math.max(0, Math.min(99, Math.round((1 - modelData.packedSize / modelData.size) * 100)))
                                                             : 0

                            width: ListView.view ? ListView.view.width : 600
                            height: 32
                            color: checked
                                   ? Qt.alpha(Theme.uiAccent, 0.16)
                                   : (isSelRow
                                      ? Qt.alpha(Theme.uiAccent, 0.11)
                                      : (entM.containsMouse ? Qt.alpha(Theme.uiText, 0.05) : (index % 2 === 0 ? "transparent" : Qt.alpha(Theme.uiText, 0.02))))

                            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Qt.alpha(Theme.uiBorder, 0.45) }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12; anchors.rightMargin: 12
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                    radius: 4
                                    color: entRow.checked ? Theme.uiAccent : "transparent"
                                    border.width: 1.5
                                    border.color: entRow.checked ? Theme.uiAccent : Theme.uiBorder
                                    Text {
                                        visible: entRow.checked
                                        anchors.centerIn: parent
                                        text: "✓"
                                        textFormat: Text.PlainText
                                        color: Theme.uiOnAccent
                                        font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: arRoot.toggleCheck(entRow.modelData.path)
                                    }
                                }

                                Text {
                                    text: entRow.modelData.isDir ? "\uf07b" : (entRow.modelData.encrypted ? "\uf023" : "\uf15c")
                                    textFormat: Text.PlainText
                                    color: entRow.modelData.isDir ? Theme.uiAccent : (entRow.modelData.encrypted ? Theme.uiWarning : Theme.uiTextDim)
                                    font.family: Theme.uiFontMono; font.pixelSize: 12
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: arRoot.searchQuery.trim() !== "" ? entRow.modelData.path : entRow.modelData.name
                                    textFormat: Text.PlainText
                                    color: Theme.uiText
                                    font.family: Theme.uiFontMono; font.pixelSize: 11
                                    font.bold: entRow.modelData.isDir
                                    elide: Text.ElideRight
                                }

                                // Quick Look Eye Button
                                Rectangle {
                                    visible: !entRow.modelData.isDir
                                    Layout.preferredWidth: 24; Layout.preferredHeight: 22
                                    radius: Theme.uiRad(5)
                                    color: qlEyeM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.22) : "transparent"
                                    z: 5
                                    Text {
                                        anchors.centerIn: parent
                                        text: "\uf06e"
                                        textFormat: Text.PlainText
                                        color: qlEyeM.containsMouse ? Theme.uiAccent : Theme.uiTextDim
                                        font.family: Theme.uiFontMono; font.pixelSize: 11
                                    }
                                    MouseArea {
                                        id: qlEyeM
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            arRoot.selectedRowIdx = entRow.index;
                                            arRoot.openQuickLook(entRow.modelData);
                                        }
                                    }
                                }

                                Text {
                                    visible: entRow.itemRatio > 0
                                    text: "−" + entRow.itemRatio + "%"
                                    textFormat: Text.PlainText
                                    color: Theme.uiSuccess
                                    font.family: Theme.uiFontMono; font.pixelSize: 10
                                }

                                Text {
                                    Layout.preferredWidth: 74
                                    horizontalAlignment: Text.AlignRight
                                    text: entRow.modelData.size > 0 ? arRoot.fmtSize(entRow.modelData.size) : (entRow.modelData.isDir ? "DIR" : "0 B")
                                    textFormat: Text.PlainText
                                    color: Theme.uiTextDim
                                    font.family: Theme.uiFontMono; font.pixelSize: 10
                                }
                            }

                            MouseArea {
                                id: entM
                                anchors.fill: parent
                                anchors.leftMargin: 34
                                anchors.rightMargin: entRow.modelData.isDir ? 0 : 124
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    arRoot.forceActiveFocus();
                                    arRoot.selectedRowIdx = entRow.index;
                                }
                                onDoubleClicked: {
                                    if (entRow.modelData.isDir) {
                                        arRoot.currentDir = entRow.modelData.path;
                                        arRoot.searchQuery = "";
                                        arRoot.selectedRowIdx = -1;
                                    } else {
                                        arRoot.openEntryInCodeEditor(entRow.modelData);
                                    }
                                }
                            }
                        }
                    }

                    DropArea {
                        anchors.fill: parent
                        enabled: arRoot.archiveUpdatable
                        onEntered: (drag) => { if (drag.hasUrls) { arRoot.browseDropActive = true; drag.accept(); } }
                        onExited: arRoot.browseDropActive = false
                        onDropped: (drop) => {
                            arRoot.browseDropActive = false;
                            if (!drop.hasUrls) return;
                            const arr = [];
                            for (let i = 0; i < drop.urls.length; i++) arr.push(String(drop.urls[i]));
                            arRoot.addEntriesToArchive(arr);
                        }
                    }

                    Rectangle {
                        visible: arRoot.browseDropActive
                        anchors.fill: parent
                        color: Qt.alpha(Theme.uiAccent, 0.14)
                        border.width: 2; border.color: Theme.uiAccent
                        Text {
                            anchors.centerIn: parent
                            text: "+ Отпустите файлы, чтобы добавить в " + StudioRouter.baseName(arRoot.activePath)
                            textFormat: Text.PlainText
                            color: Theme.uiAccent
                            font.family: Theme.uiFontDisplay; font.pixelSize: 13; font.bold: true
                        }
                    }
                }

                // Lazy Inline Custom Folder Picker Bar
                Loader {
                    active: arRoot.customDestOpen
                    visible: active
                    Layout.fillWidth: true
                    Layout.preferredHeight: active ? 42 : 0
                    sourceComponent: Rectangle {
                        color: Qt.alpha(Theme.uiAccent, 0.12)
                        Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 1; color: Theme.uiAccent }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12; anchors.rightMargin: 12
                            spacing: 6
                            Text { text: "Папка:"; textFormat: Text.PlainText; color: Theme.uiAccent; font.family: Theme.uiFontDisplay; font.pixelSize: 11; font.bold: true }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 26
                                radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiBg, 0.85)
                                border.width: 1; border.color: Theme.uiAccent
                                TextInput {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    verticalAlignment: Text.AlignVCenter
                                    text: arRoot.customDestPath
                                    selectByMouse: true
                                    clip: true
                                    onTextEdited: arRoot.customDestPath = text
                                    color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                }
                            }
                            StudioButton_UX { implicitHeight: 26; fontSize: 10; label: "Downloads"; onTriggered: arRoot.customDestPath = Quickshell.env("HOME") + "/Downloads" }
                            StudioButton_UX { implicitHeight: 26; fontSize: 10; label: "Desktop"; onTriggered: arRoot.customDestPath = Quickshell.env("HOME") + "/Desktop" }
                            StudioButton_UX { implicitHeight: 26; fontSize: 10; label: "Извлечь"; primary: true; onTriggered: arRoot.extractSelected("custom", arRoot.customDestPath) }
                            StudioButton_UX { implicitHeight: 26; hPad: 8; fontSize: 10; label: "×"; onTriggered: arRoot.customDestOpen = false }
                        }
                    }
                }

                // Bottom Extraction Action Bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    color: Qt.alpha(Theme.uiCard, 0.88)
                    Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 1; color: Theme.uiBorder }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12; anchors.rightMargin: 12
                        spacing: 6

                        StudioButton_UX { implicitHeight: 26; fontSize: 10; label: "Выбрать все"; onTriggered: arRoot.selectAllVisible() }
                        StudioButton_UX { implicitHeight: 26; fontSize: 10; visible: arRoot.checkedPaths.length > 0; label: "Сброс (" + arRoot.checkedPaths.length + ")"; onTriggered: arRoot.checkedPaths = [] }

                        Text {
                            Layout.fillWidth: true
                            text: arRoot.statusMsg !== ""
                                  ? arRoot.statusMsg
                                  : (arRoot.checkedPaths.length > 0
                                     ? ("Выбрано: " + arRoot.checkedPaths.length + " · Space / \uf06e — Quick Look · Двойной клик → CodeEditor")
                                     : "Space / \uf06e — быстрый просмотр · Двойной клик → CodeEditor")
                            textFormat: Text.PlainText
                            color: arRoot.statusMsg !== "" ? (arRoot.statusIsErr ? Theme.uiDanger : Theme.uiSuccess) : Theme.uiTextDim
                            font.family: Theme.uiFontDisplay; font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        StudioButton_UX { implicitHeight: 26; fontSize: 10; label: "Сюда"; enabled: !arRoot.loading; onTriggered: arRoot.extractSelected("here", "") }
                        StudioButton_UX { implicitHeight: 26; fontSize: 10; label: "В новую папку"; primary: true; enabled: !arRoot.loading; onTriggered: arRoot.extractSelected("new_folder", "") }
                        StudioButton_UX { implicitHeight: 26; fontSize: 10; label: "Выбрать папку…"; enabled: !arRoot.loading; onTriggered: arRoot.customDestOpen = !arRoot.customDestOpen }
                    }
                }
            }
        }

        // =====================================================================
        // LAZY MODE B: CREATE / PACK ARCHIVE (with DropArea + Live Progress)
        // =====================================================================
        Loader {
            active: arRoot.viewMode === "pack"
            visible: active
            Layout.fillWidth: true
            Layout.fillHeight: true
            sourceComponent: Item {
                DropArea {
                    anchors.fill: parent
                    onDropped: (drop) => {
                        if (drop.hasUrls) {
                            for (let i = 0; i < drop.urls.length; i++) {
                                arRoot.addPackFile(String(drop.urls[i]));
                            }
                        }
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    StudioDepCard { studioId: "ArchiveStudio" }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: "СОЗДАНИЕ АРХИВА (" + arRoot.packFiles.length + " объектов)"
                            textFormat: Text.PlainText
                            color: Theme.uiAccent
                            font.family: Theme.uiFontMono; font.pixelSize: 11; font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredWidth: 280; Layout.preferredHeight: 28
                            radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiCard, 0.85)
                            border.width: 1; border.color: addPathIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                            TextInput {
                                id: addPathIn
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                selectByMouse: true
                                clip: true
                                color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                onAccepted: { arRoot.addPackFile(text); text = ""; }
                                Text { visible: addPathIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Добавить путь к файлу/папке или перетащите..."; textFormat: Text.PlainText; color: Theme.uiTextDim; opacity: 0.6; font.family: Theme.uiFontMono; font.pixelSize: 10 }
                            }
                        }
                        StudioButton_UX { implicitHeight: 28; fontSize: 10; label: "+ Добавить"; onTriggered: { arRoot.addPackFile(addPathIn.text); addPathIn.text = ""; } }
                    }

                    // Queued files list
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.uiRad(10)
                        color: Qt.alpha(Theme.uiCard, 0.55)
                        border.width: 1; border.color: Theme.uiBorder
                        clip: true

                        Text {
                            visible: arRoot.packFiles.length === 0
                            anchors.centerIn: parent
                            text: "Перетащите файлы сюда (или на иконку ArchiveStudio в StudioDock)"
                            textFormat: Text.PlainText
                            color: Theme.uiTextDim
                            font.family: Theme.uiFontDisplay; font.pixelSize: 12
                        }

                        ListView {
                            anchors.fill: parent
                            anchors.margins: 8
                            model: arRoot.packFiles
                            spacing: 4
                            clip: true
                            reuseItems: true
                            pixelAligned: true
                            boundsBehavior: Flickable.StopAtBounds
                            delegate: Rectangle {
                                id: pfRow
                                required property string modelData
                                required property int index
                                width: ListView.view.width
                                height: 28
                                radius: Theme.uiRad(6)
                                color: Qt.alpha(Theme.uiBg, 0.55)
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8
                                    Text { Layout.fillWidth: true; text: StudioRouter.shortenPath(pfRow.modelData); textFormat: Text.PlainText; color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10; elide: Text.ElideMiddle }
                                    StudioButton_UX {
                                        implicitHeight: 22; hPad: 6; fontSize: 10; label: "×"
                                        onTriggered: {
                                            const next = arRoot.packFiles.slice();
                                            next.splice(pfRow.index, 1);
                                            arRoot.packFiles = next;
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Format, Level Slider & Optional Password Controls
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 14
                        rowSpacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { text: "Формат:"; textFormat: Text.PlainText; color: Theme.uiTextDim; font.family: Theme.uiFontDisplay; font.pixelSize: 11 }
                            StudioSegmentedBar_UX {
                                trackHeight: 26
                                fontSize: 10
                                mono: true
                                itemHPad: 8
                                items: [
                                    { value: "zip", label: "ZIP" },
                                    { value: "tar.gz", label: "TAR.GZ" },
                                    { value: "tar.xz", label: "TAR.XZ" },
                                    { value: "tar.zst", label: "TAR.ZST" },
                                    { value: "7z", label: "7Z" }
                                ]
                                currentValue: arRoot.packFormat
                                onSelected: (v) => arRoot.updatePackOutputExt(v)
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text { text: "Сжатие (" + arRoot.packLevel + "/9):"; textFormat: Text.PlainText; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 10 }
                            StudioSlider_UX {
                                Layout.fillWidth: true
                                from: 0; to: 9; stepSize: 1
                                value: arRoot.packLevel
                                onMoved: (v) => arRoot.packLevel = Math.round(v)
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { text: "Выход:"; textFormat: Text.PlainText; color: Theme.uiTextDim; font.family: Theme.uiFontDisplay; font.pixelSize: 11 }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 28
                                radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiCard, 0.85)
                                border.width: 1; border.color: Theme.uiBorder
                                TextInput {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    verticalAlignment: Text.AlignVCenter
                                    text: arRoot.packOutputPath
                                    selectByMouse: true
                                    clip: true
                                    onTextEdited: arRoot.packOutputPath = text
                                    color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: arRoot.packFormat === "7z" || arRoot.packFormat === "zip"
                            Text { text: "Пароль (опц.):"; textFormat: Text.PlainText; color: Theme.uiTextDim; font.family: Theme.uiFontDisplay; font.pixelSize: 11 }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 28
                                radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiCard, 0.85)
                                border.width: 1; border.color: Theme.uiBorder
                                TextInput {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    verticalAlignment: Text.AlignVCenter
                                    echoMode: TextInput.Password
                                    selectByMouse: true
                                    clip: true
                                    text: arRoot.packPassword
                                    onTextEdited: arRoot.packPassword = text
                                    color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                }
                            }
                        }
                    }

                    // Live Progress Bar + Pack Button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Rectangle {
                                visible: arRoot.packing || arRoot.packPct > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 6
                                radius: 3
                                color: Qt.alpha(Theme.uiText, 0.10)
                                Rectangle {
                                    width: Math.round(parent.width * Math.max(0, Math.min(100, arRoot.packPct)) / 100)
                                    height: parent.height
                                    radius: 3
                                    color: Theme.uiAccent
                                    Behavior on width { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 120 } }
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: arRoot.packing
                                      ? ("Упаковка (" + arRoot.packPct + "%): " + arRoot.packCurFile)
                                      : arRoot.statusMsg
                                textFormat: Text.PlainText
                                color: arRoot.statusIsErr ? Theme.uiDanger : Theme.uiTextDim
                                font.family: Theme.uiFontMono; font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        StudioButton_UX {
                            implicitHeight: 30; fontSize: 11
                            label: arRoot.packing ? "Упаковка..." : "Упаковать архив"
                            primary: true
                            enabled: !arRoot.packing && arRoot.packFiles.length > 0
                            onTriggered: arRoot.startPackArchive()
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // LAZY QUICK LOOK MODAL (Space / Eye button: Text, Image, or Binary Info)
    // =========================================================================
    Loader {
        id: quickLookLoader
        active: arRoot.quickLookOpen
        visible: active
        anchors.fill: parent
        z: 60
        sourceComponent: Rectangle {
            color: Qt.alpha(Theme.uiBg, 0.72)

            MouseArea {
                anchors.fill: parent
                onClicked: arRoot.quickLookOpen = false
            }

            Rectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width - 48, 720)
                height: Math.min(parent.height - 48, 520)
                radius: Theme.uiRad(12)
                color: Theme.uiCard
                border.width: 1.5
                border.color: Theme.uiAccent
                clip: true

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: arRoot.quickLookKind === "image" ? "\uf03e" : (arRoot.quickLookKind === "text" ? "\uf15c" : "\uf1c9")
                            textFormat: Text.PlainText
                            color: Theme.uiAccent
                            font.family: Theme.uiFontMono; font.pixelSize: 13
                        }
                        Text {
                            Layout.fillWidth: true
                            text: arRoot.quickLookName + " · " + arRoot.fmtSize(arRoot.quickLookSize) + (arRoot.quickLookTruncated ? " (первые 128 КБ)" : "")
                            textFormat: Text.PlainText
                            color: Theme.uiText
                            font.family: Theme.uiFontMono; font.pixelSize: 11; font.bold: true
                            elide: Text.ElideMiddle
                        }
                        StudioButton_UX {
                            visible: arRoot.quickLookKind === "text"
                            compact: true; label: "Копировать"
                            onTriggered: {
                                Quickshell.execDetached(["wl-copy", "--", arRoot.quickLookText]);
                                arRoot.showStatus("Текст скопирован из Quick Look", false);
                            }
                        }
                        StudioButton_UX {
                            visible: arRoot.quickLookKind === "text"
                            compact: true; primary: true; label: "В CodeEditor"
                            onTriggered: {
                                const inner = arRoot.quickLookInnerPath;
                                arRoot.quickLookOpen = false;
                                arRoot.openEntryInCodeEditor({ path: inner, isDir: false });
                            }
                        }
                        StudioButton_UX {
                            compact: true; hPad: 8; label: "×"
                            onTriggered: arRoot.quickLookOpen = false
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.uiRad(8)
                        color: Qt.alpha(Theme.uiBg, 0.88)
                        border.width: 1; border.color: Theme.uiBorder
                        clip: true

                        // Image Preview
                        Image {
                            visible: arRoot.quickLookKind === "image"
                            anchors.fill: parent
                            anchors.margins: 10
                            source: arRoot.quickLookKind === "image" && arRoot.quickLookTempPath !== "" ? ("file://" + arRoot.quickLookTempPath) : ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                            smooth: true
                        }

                        // Text Preview
                        Flickable {
                            visible: arRoot.quickLookKind === "text"
                            anchors.fill: parent
                            anchors.margins: 10
                            contentWidth: Math.max(width, qlTextEdit.paintedWidth + 16)
                            contentHeight: Math.max(height, qlTextEdit.paintedHeight + 16)
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                            ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }
                            TextEdit {
                                id: qlTextEdit
                                width: Math.max(parent.width, paintedWidth + 12)
                                height: Math.max(parent.height, paintedHeight + 12)
                                readOnly: true
                                selectByMouse: true
                                textFormat: TextEdit.PlainText
                                text: arRoot.quickLookText
                                color: Theme.uiText
                                selectionColor: Qt.alpha(Theme.uiAccent, 0.35)
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                            }
                        }

                        // Binary Info Fallback
                        Column {
                            visible: arRoot.quickLookKind === "binary"
                            anchors.centerIn: parent
                            spacing: 8
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "\uf1c9 Бинарный файл"
                                textFormat: Text.PlainText
                                color: Theme.uiAccent
                                font.family: Theme.uiFontDisplay; font.pixelSize: 14; font.bold: true
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: arRoot.quickLookInnerPath + " (" + arRoot.fmtSize(arRoot.quickLookSize) + ")"
                                textFormat: Text.PlainText
                                color: Theme.uiTextDim
                                font.family: Theme.uiFontMono; font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }
    }
}
