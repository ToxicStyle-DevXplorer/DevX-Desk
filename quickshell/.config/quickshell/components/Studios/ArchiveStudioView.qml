// =========================================================================
// [Studio] ARCHIVE STUDIO — Visual Archive Manager & Creator
// - Supports .zip, .tar.*, .tar.zst, .7z, .rar (reusing archive_safety.py)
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

    readonly property string archiveScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_archive.py"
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
    property bool needsPassword: false
    property string sessionPassword: "" // in-memory ONLY, cleared on close/switch

    property var allEntries: []
    property string currentDir: "" // "" = root, e.g. "src/utils"
    property string searchQuery: ""
    property string sortBy: "name" // "name" | "size" | "ratio"
    property var checkedPaths: []
    property bool loading: false
    property bool customDestOpen: false
    property string customDestPath: Quickshell.env("HOME") + "/Downloads"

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

    function initFromRouter() {
        sessionPassword = "";
        packPassword = "";
        checkedPaths = [];
        currentDir = "";
        searchQuery = "";
        needsPassword = false;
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

    // --- Backend Async Calls ---
    function loadArchiveList() {
        if (!activePath) return;
        loading = true;
        listProc.pendingStdin = JSON.stringify({ password: sessionPassword });
        listProc.command = ["python3", archiveScript, "--list-stdin", activePath];
        listProc.running = false;
        listProc.running = true;
    }

    function extractSelected(mode, customDest) {
        if (!activePath) return;
        loading = true;
        let opts = {
            mode: mode,
            entries: checkedPaths.length > 0 ? checkedPaths : null,
            password: sessionPassword
        };
        extractProc.pendingStdin = JSON.stringify(opts);
        extractProc.command = ["python3", archiveScript, "--extract-stdin", activePath, customDest || ""];
        extractProc.running = false;
        extractProc.running = true;
    }

    function openEntryInCodeEditor(entry) {
        if (!entry || entry.isDir || !activePath) return;
        loading = true;
        tempExtProc.pendingStdin = JSON.stringify({ password: sessionPassword });
        tempExtProc.command = ["python3", archiveScript, "--extract-temp-stdin", activePath, entry.path];
        tempExtProc.running = false;
        tempExtProc.running = true;
    }

    function startPackArchive() {
        if (packFiles.length === 0 || !packOutputPath.trim()) {
            showStatus("Добавьте файлы и укажите имя архива", true);
            return;
        }
        packing = true;
        packPct = 5;
        packCurFile = "Подготовка...";
        let opts = {
            files: packFiles,
            format: packFormat,
            level: packLevel,
            password: (packFormat === "7z" || packFormat === "zip") ? packPassword : ""
        };
        packProc.pendingStdin = JSON.stringify(opts);
        packProc.command = ["python3", archiveScript, "--pack-stdin", packOutputPath.trim()];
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

                ArBtn {
                    visible: arRoot.activePath !== ""
                    label: "Обзор архива"
                    primary: arRoot.viewMode === "browse"
                    onTriggered: arRoot.viewMode = "browse"
                }
                ArBtn {
                    label: "+ Создать архив"
                    primary: arRoot.viewMode === "pack"
                    onTriggered: arRoot.viewMode = "pack"
                }

                // Telemetry badges in browse mode
                Row {
                    visible: arRoot.viewMode === "browse" && arRoot.archiveFormat !== ""
                    spacing: 6
                    Layout.alignment: Qt.AlignVCenter

                    Rectangle {
                        height: 22; width: fmtTag.implicitWidth + 12; radius: Theme.uiRad(5)
                        color: Qt.alpha(Theme.uiAccent, 0.16); border.width: 1; border.color: Qt.alpha(Theme.uiAccent, 0.5)
                        Text { id: fmtTag; anchors.centerIn: parent; text: arRoot.archiveFormat + (arRoot.archiveUpdatable ? " · RW" : " · RO"); color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: arRoot.totalFiles + " файлов · " + arRoot.fmtSize(arRoot.packedSize) + " / " + arRoot.fmtSize(arRoot.totalSize) + " (−" + arRoot.ratioPct + "%)"
                        color: Theme.uiTextDim
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                    }
                }

                Item { Layout.fillWidth: true }

                ArBtn {
                    visible: arRoot.viewMode === "browse" && (arRoot.encrypted || arRoot.needsPassword)
                    label: arRoot.sessionPassword !== "" ? "\uf09c Пароль задан" : "\uf023 Пароль"
                    mono: true
                    onTriggered: arRoot.needsPassword = !arRoot.needsPassword
                }
            }
        }

        // Inline Password Prompt Bar (in-memory only)
        Rectangle {
            visible: arRoot.viewMode === "browse" && arRoot.needsPassword
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            color: Qt.alpha(Theme.uiWarning, Theme.uiIsDark ? 0.16 : 0.12)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Qt.alpha(Theme.uiWarning, 0.5) }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12; anchors.rightMargin: 12
                spacing: 8
                Text {
                    text: "\uf023 Пароль архива (не сохраняется):"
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
                        color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 11
                        onAccepted: {
                            arRoot.sessionPassword = text;
                            arRoot.needsPassword = false;
                            arRoot.loadArchiveList();
                        }
                    }
                }
                ArBtn {
                    label: "Открыть"
                    primary: true
                    onTriggered: {
                        arRoot.sessionPassword = pwdIn.text;
                        arRoot.needsPassword = false;
                        arRoot.loadArchiveList();
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }

        // =====================================================================
        // MODE A: BROWSE & SELECTIVE EXTRACT
        // =====================================================================
        ColumnLayout {
            visible: arRoot.viewMode === "browse"
            Layout.fillWidth: true
            Layout.fillHeight: true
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

                    // Breadcrumbs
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

                    // Search inside archive
                    Rectangle {
                        Layout.preferredWidth: 190; Layout.preferredHeight: 26
                        radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiCard, 0.85)
                        border.width: 1; border.color: arSearchIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                        TextInput {
                            id: arSearchIn
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                            onTextEdited: arRoot.searchQuery = text
                            Text { visible: arSearchIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "\uf002 Поиск в архиве..."; color: Theme.uiTextDim; opacity: 0.6; font.family: Theme.uiFontMono; font.pixelSize: 10 }
                        }
                    }

                    ArBtn {
                        label: "Сорт: " + (arRoot.sortBy === "name" ? "Имя" : (arRoot.sortBy === "size" ? "Размер" : "Сжатие"))
                        onTriggered: {
                            if (arRoot.sortBy === "name") arRoot.sortBy = "size";
                            else if (arRoot.sortBy === "size") arRoot.sortBy = "ratio";
                            else arRoot.sortBy = "name";
                        }
                    }
                }
            }

            // Tree Entries ListView
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: arRoot.visibleItems
                cacheBuffer: 240
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: entRow
                    required property var modelData
                    required property int index
                    readonly property bool checked: arRoot.isChecked(modelData.path)
                    readonly property int itemRatio: (modelData.size > 0 && modelData.packedSize > 0)
                                                     ? Math.max(0, Math.min(99, Math.round((1 - modelData.packedSize / modelData.size) * 100)))
                                                     : 0

                    width: ListView.view.width
                    height: 32
                    color: checked
                           ? Qt.alpha(Theme.uiAccent, 0.14)
                           : (entM.containsMouse ? Qt.alpha(Theme.uiText, 0.05) : (index % 2 === 0 ? "transparent" : Qt.alpha(Theme.uiText, 0.02)))

                    Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Qt.alpha(Theme.uiBorder, 0.45) }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12; anchors.rightMargin: 12
                        spacing: 10

                        // Checkbox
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

                        // Icon
                        Text {
                            text: entRow.modelData.isDir ? "\uf07b" : (entRow.modelData.encrypted ? "\uf023" : "\uf15c")
                            color: entRow.modelData.isDir ? Theme.uiAccent : (entRow.modelData.encrypted ? Theme.uiWarning : Theme.uiTextDim)
                            font.family: Theme.uiFontMono; font.pixelSize: 12
                        }

                        // Name (or full path while searching)
                        Text {
                            Layout.fillWidth: true
                            text: arRoot.searchQuery.trim() !== "" ? entRow.modelData.path : entRow.modelData.name
                            color: Theme.uiText
                            font.family: Theme.uiFontMono; font.pixelSize: 11
                            font.bold: entRow.modelData.isDir
                            elide: Text.ElideRight
                        }

                        // Compression ratio pill
                        Text {
                            visible: entRow.itemRatio > 0
                            text: "−" + entRow.itemRatio + "%"
                            color: Theme.uiSuccess
                            font.family: Theme.uiFontMono; font.pixelSize: 10
                        }

                        // Size
                        Text {
                            Layout.preferredWidth: 74
                            horizontalAlignment: Text.AlignRight
                            text: entRow.modelData.size > 0 ? arRoot.fmtSize(entRow.modelData.size) : (entRow.modelData.isDir ? "DIR" : "0 B")
                            color: Theme.uiTextDim
                            font.family: Theme.uiFontMono; font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: entM
                        anchors.fill: parent
                        anchors.leftMargin: 34
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onDoubleClicked: {
                            if (entRow.modelData.isDir) {
                                arRoot.currentDir = entRow.modelData.path;
                                arRoot.searchQuery = "";
                            } else {
                                arRoot.openEntryInCodeEditor(entRow.modelData);
                            }
                        }
                    }
                }
            }

            // Inline Custom Folder Picker Bar
            Rectangle {
                visible: arRoot.customDestOpen
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                color: Qt.alpha(Theme.uiAccent, 0.12)
                Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 1; color: Theme.uiAccent }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 12
                    spacing: 6
                    Text { text: "Папка:"; color: Theme.uiAccent; font.family: Theme.uiFontDisplay; font.pixelSize: 11; font.bold: true }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 26
                        radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiBg, 0.85)
                        border.width: 1; border.color: Theme.uiAccent
                        TextInput {
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            text: arRoot.customDestPath
                            onTextEdited: arRoot.customDestPath = text
                            color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                        }
                    }
                    ArBtn { label: "Downloads"; onTriggered: arRoot.customDestPath = Quickshell.env("HOME") + "/Downloads" }
                    ArBtn { label: "Desktop"; onTriggered: arRoot.customDestPath = Quickshell.env("HOME") + "/Desktop" }
                    ArBtn { label: "Извлечь"; primary: true; onTriggered: arRoot.extractSelected("custom", arRoot.customDestPath) }
                    ArBtn { label: "×"; onTriggered: arRoot.customDestOpen = false }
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

                    ArBtn { label: "Выбрать все"; onTriggered: arRoot.selectAllVisible() }
                    ArBtn { visible: arRoot.checkedPaths.length > 0; label: "Сброс (" + arRoot.checkedPaths.length + ")"; onTriggered: arRoot.checkedPaths = [] }

                    Text {
                        Layout.fillWidth: true
                        text: arRoot.statusMsg !== ""
                              ? arRoot.statusMsg
                              : (arRoot.checkedPaths.length > 0
                                 ? ("Выбрано элементов: " + arRoot.checkedPaths.length + " · Двойной клик по тексту → CodeEditor")
                                 : "Двойной клик по файлу → CodeEditor («ВНУТРИ АРХИВА»)")
                        color: arRoot.statusMsg !== "" ? (arRoot.statusIsErr ? Theme.uiDanger : Theme.uiSuccess) : Theme.uiTextDim
                        font.family: Theme.uiFontDisplay; font.pixelSize: 10
                        elide: Text.ElideRight
                    }

                    ArBtn { label: "Сюда"; enabled: !arRoot.loading; onTriggered: arRoot.extractSelected("here", "") }
                    ArBtn { label: "В новую папку"; primary: true; enabled: !arRoot.loading; onTriggered: arRoot.extractSelected("new_folder", "") }
                    ArBtn { label: "Выбрать папку…"; enabled: !arRoot.loading; onTriggered: arRoot.customDestOpen = !arRoot.customDestOpen }
                }
            }
        }

        // =====================================================================
        // MODE B: CREATE / PACK ARCHIVE (with DropArea + Live Progress)
        // =====================================================================
        Item {
            visible: arRoot.viewMode === "pack"
            Layout.fillWidth: true
            Layout.fillHeight: true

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
                            color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                            onAccepted: { arRoot.addPackFile(text); text = ""; }
                            Text { visible: addPathIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Добавить путь к файлу/папке или перетащите..."; color: Theme.uiTextDim; opacity: 0.6; font.family: Theme.uiFontMono; font.pixelSize: 10 }
                        }
                    }
                    ArBtn { label: "+ Добавить"; onTriggered: { arRoot.addPackFile(addPathIn.text); addPathIn.text = ""; } }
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
                        color: Theme.uiTextDim
                        font.family: Theme.uiFontDisplay; font.pixelSize: 12
                    }

                    ListView {
                        anchors.fill: parent
                        anchors.margins: 8
                        model: arRoot.packFiles
                        spacing: 4
                        clip: true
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
                                Text { Layout.fillWidth: true; text: StudioRouter.shortenPath(pfRow.modelData); color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10; elide: Text.ElideMiddle }
                                ArBtn {
                                    label: "×"
                                    onTriggered: {
                                        let next = arRoot.packFiles.slice();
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
                        Text { text: "Формат:"; color: Theme.uiTextDim; font.family: Theme.uiFontDisplay; font.pixelSize: 11 }
                        Repeater {
                            model: ["zip", "tar.gz", "tar.xz", "tar.zst", "7z"]
                            delegate: ArBtn {
                                required property string modelData
                                label: modelData.toUpperCase()
                                primary: arRoot.packFormat === modelData
                                onTriggered: arRoot.updatePackOutputExt(modelData)
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text { text: "Сжатие (" + arRoot.packLevel + "/9):"; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 10 }
                        Slider {
                            Layout.fillWidth: true
                            from: 0; to: 9; stepSize: 1
                            value: arRoot.packLevel
                            onMoved: arRoot.packLevel = Math.round(value)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text { text: "Выход:"; color: Theme.uiTextDim; font.family: Theme.uiFontDisplay; font.pixelSize: 11 }
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 28
                            radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiCard, 0.85)
                            border.width: 1; border.color: Theme.uiBorder
                            TextInput {
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                text: arRoot.packOutputPath
                                onTextEdited: arRoot.packOutputPath = text
                                color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: arRoot.packFormat === "7z" || arRoot.packFormat === "zip"
                        Text { text: "Пароль (опц.):"; color: Theme.uiTextDim; font.family: Theme.uiFontDisplay; font.pixelSize: 11 }
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 28
                            radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiCard, 0.85)
                            border.width: 1; border.color: Theme.uiBorder
                            TextInput {
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                echoMode: TextInput.Password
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
                                Behavior on width { NumberAnimation { duration: 120 } }
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: arRoot.packing
                                  ? ("Упаковка (" + arRoot.packPct + "%): " + arRoot.packCurFile)
                                  : arRoot.statusMsg
                            color: arRoot.statusIsErr ? Theme.uiDanger : Theme.uiTextDim
                            font.family: Theme.uiFontMono; font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    ArBtn {
                        label: arRoot.packing ? "Упаковка..." : "Упаковать архив"
                        primary: true
                        enabled: !arRoot.packing && arRoot.packFiles.length > 0
                        onTriggered: arRoot.startPackArchive()
                    }
                }
            }
        }
    }

    component ArBtn: Rectangle {
        id: ab
        property string label: ""
        property bool primary: false
        property bool mono: false
        signal triggered()

        Layout.preferredHeight: 26
        Layout.preferredWidth: abTxt.implicitWidth + 14
        radius: Theme.uiRad(6)
        opacity: enabled ? 1.0 : 0.42
        color: primary
               ? (abM.containsMouse ? Qt.lighter(Theme.uiAccent, 1.08) : Theme.uiAccent)
               : (abM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.16) : Qt.alpha(Theme.uiText, 0.06))
        border.width: 1
        border.color: primary ? Theme.uiAccent : (abM.containsMouse ? Theme.uiAccent : Theme.uiBorder)

        Text {
            id: abTxt
            anchors.centerIn: parent
            text: ab.label
            color: ab.primary ? Theme.uiOnAccent : Theme.uiText
            font.family: ab.mono ? Theme.uiFontMono : Theme.uiFontDisplay
            font.pixelSize: 10
            font.bold: ab.primary
        }
        MouseArea {
            id: abM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: ab.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (ab.enabled) ab.triggered()
        }
    }
}
