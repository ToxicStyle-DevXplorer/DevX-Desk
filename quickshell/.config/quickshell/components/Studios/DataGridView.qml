pragma ComponentBehavior: Bound
// =========================================================================
// [Studio] DATAGRID — Virtualized SQLite / CSV / TSV / Tabular JSON Studio
// - 200-row paginated native C++20 libsqlite3 backend (studio_data_helper)
// - Sticky resizable headers, sort, column filter, global search
// - NULL / <BLOB N bytes> / long-text popover & inline cell editing
// - SQLite pending transaction buffer (Commit / Rollback) + SQL Console
// - CSV/TSV/JSON undo stack + atomic save + Export (CSV/TSV/JSON)
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: dgRoot
    anchors.fill: parent

    readonly property string dataHelper: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_data_helper"
    readonly property string activePath: StudioRouter.activePath

    // --- Dataset & Pagination State ---
    property string fileKind: "" // "sqlite" | "csv" | "tsv" | "json"
    property var tables: []
    property string activeTable: ""
    property bool isView: false
    property bool hasRowid: true
    property var columns: []
    property var colWidths: []
    property var rows: []
    property int totalRows: 0
    property int pageOffset: 0
    readonly property int pageLimit: 200
    property real elapsedMs: 0
    property bool loading: false

    // --- Sort & Filter State ---
    property string sortCol: ""
    property string sortDir: "asc"
    property string globalSearch: ""
    property string filterColName: ""
    property string filterColVal: ""

    // --- SQL Console State ---
    property bool sqlMode: false
    property string sqlText: ""
    property string sqlError: ""
    property var sqlHistory: []
    property bool sqlHistoryOpen: false
    property int sqlAffectedRows: 0

    // --- Inline Editing & Pending Buffer / Undo ---
    // pendingChanges item: { key, op:"update"|"insert"|"delete", table, rowid, hasRowid, pkMap, col, value, isNull, oldVal, oldNull }
    property var pendingChanges: []
    property var _pendingEditMap: ({})
    property var _pendingDeleteSet: ({})
    property var redoStack: []
    property int editingRowIdx: -1
    property int editingColIdx: -1
    property int selectedRowIdx: -1
    property int selectedColIdx: -1

    // --- Long Text / Cell Popover State ---
    property bool cellPopoverOpen: false
    property int popRowIdx: -1
    property int popColIdx: -1
    property string popColName: ""
    property string popValue: ""
    property bool popIsNull: false
    property bool popReadOnly: false
    property string popJsonStatus: ""
    property bool popJsonIsErr: false

    readonly property bool hasActiveFilters: globalSearch.trim() !== "" || filterColVal.trim() !== "" || sortCol !== ""

    // --- Status Message ---
    property string statusMsg: ""
    property bool statusIsErr: false

    readonly property int rowNumW: 54
    readonly property int totalTableW: {
        let sum = rowNumW;
        for (let i = 0; i < columns.length; i++) {
            sum += (i < colWidths.length ? colWidths[i] : 150);
        }
        return Math.max(420, sum);
    }

    onPendingChangesChanged: {
        StudioRouter.activeDirty = pendingChanges.length > 0;
        const emap = {};
        const dset = {};
        for (let i = 0; i < pendingChanges.length; i++) {
            const ch = pendingChanges[i];
            if (ch.op === "update") emap[ch.key] = ch;
            else if (ch.op === "delete") dset[ch.key] = true;
        }
        _pendingEditMap = emap;
        _pendingDeleteSet = dset;
    }

    onActivePathChanged: {
        resetAllState();
        if (activePath !== "") inspectFile();
    }

    Component.onCompleted: {
        if (activePath !== "") inspectFile();
    }

    Component.onDestruction: {
        statusClearTimer.stop();
        filterDebounce.stop();
    }

    Timer {
        id: statusClearTimer
        interval: 3400
        repeat: false
        onTriggered: { dgRoot.statusMsg = ""; dgRoot.statusIsErr = false; }
    }

    function showStatus(msg, isErr) {
        statusMsg = msg || "";
        statusIsErr = !!isErr;
        if (msg) statusClearTimer.restart();
    }

    function resetAllState() {
        fileKind = "";
        tables = [];
        activeTable = "";
        columns = [];
        colWidths = [];
        rows = [];
        totalRows = 0;
        pageOffset = 0;
        sortCol = "";
        sortDir = "asc";
        globalSearch = "";
        filterColName = "";
        filterColVal = "";
        sqlMode = false;
        sqlError = "";
        pendingChanges = [];
        redoStack = [];
        editingRowIdx = -1;
        editingColIdx = -1;
        selectedRowIdx = -1;
        selectedColIdx = -1;
        cellPopoverOpen = false;
    }

    function resetFiltersAndSort() {
        globalSearch = "";
        filterColVal = "";
        sortCol = "";
        sortDir = "asc";
        searchIn.text = "";
        colFiltIn.text = "";
        filterDebounce.stop();
        loadPage(0);
        showStatus("Фильтры и сортировка сброшены", false);
    }

    function _cellDisplayString(rowIdx, colIdx) {
        if (rowIdx < 0 || rowIdx >= rows.length || colIdx < 0 || colIdx >= columns.length) return "";
        const rObj = rows[rowIdx];
        const cObj = columns[colIdx];
        const cell = rObj.cells[colIdx];
        const pend = pendingEditFor(rObj, cObj.name);
        if (pend) return pend.isNull ? "NULL" : String(pend.value || "");
        if (!cell) return "";
        return cell.isNull ? "NULL" : String(cell.v || "");
    }

    function copySelectionToClipboard(forceWholeRow) {
        if (selectedRowIdx < 0 || selectedRowIdx >= rows.length) return;
        let out = "";
        let label = "";
        if (!forceWholeRow && selectedColIdx >= 0 && selectedColIdx < columns.length) {
            out = _cellDisplayString(selectedRowIdx, selectedColIdx);
            label = "Ячейка скопирована";
        } else {
            const vals = [];
            for (let c = 0; c < columns.length; c++) {
                vals.push(_cellDisplayString(selectedRowIdx, c).replace(/\t/g, " ").replace(/\r?\n/g, " "));
            }
            out = vals.join("\t");
            label = "Строка #" + (pageOffset + selectedRowIdx + 1) + " скопирована (TSV)";
        }
        Quickshell.execDetached(["wl-copy", "--", out]);
        showStatus(label, false);
    }

    function formatPopoverJson() {
        if (popIsNull) return;
        try {
            const parsed = JSON.parse(popValue);
            popValue = JSON.stringify(parsed, null, 2);
            popJsonStatus = "✓ Valid JSON";
            popJsonIsErr = false;
        } catch (e) {
            popJsonStatus = "✗ Invalid JSON: " + String(e.message || e);
            popJsonIsErr = true;
        }
    }

    function syncColWidths(cols) {
        let next = [];
        for (let i = 0; i < cols.length; i++) {
            if (i < colWidths.length && colWidths[i] >= 64) next.push(colWidths[i]);
            else {
                let nameLen = (cols[i].name || "").length;
                next.push(Math.max(115, Math.min(240, nameLen * 9 + 52)));
            }
        }
        colWidths = next;
    }

    function setColWidth(idx, newW) {
        let clamped = Math.max(64, Math.min(540, Math.round(newW)));
        let next = colWidths.slice();
        next[idx] = clamped;
        colWidths = next;
    }

    // --- Backend Process Helpers (native C++20, stdin JSON payloads) ---
    function inspectFile() {
        if (!activePath) return;
        loading = true;
        inspectProc.command = [dataHelper, "--inspect", activePath];
        inspectProc.running = false;
        inspectProc.running = true;
    }

    function loadPage(newOffset) {
        if (!activePath) return;
        if (newOffset !== undefined) pageOffset = Math.max(0, newOffset);
        if (sqlMode && fileKind === "sqlite" && sqlText.trim() !== "") {
            runSqlQuery(sqlText, pageOffset);
            return;
        }
        loading = true;
        editingRowIdx = -1;
        editingColIdx = -1;
        const colFilters = {};
        if (filterColName !== "" && filterColVal.trim() !== "") {
            colFilters[filterColName] = filterColVal.trim();
        }
        const opts = {
            table: activeTable,
            offset: pageOffset,
            limit: pageLimit,
            sortCol: sortCol,
            sortDir: sortDir,
            globalSearch: globalSearch.trim(),
            colFilters: colFilters
        };
        pageProc.pendingStdin = JSON.stringify(opts);
        pageProc.command = [dataHelper, "--query-page-stdin", activePath];
        pageProc.running = false;
        pageProc.running = true;
    }

    function runSqlQuery(sqlStr, off) {
        if (!activePath || fileKind !== "sqlite") return;
        const q = String(sqlStr || "").trim();
        if (!q) return;
        sqlText = q;
        sqlMode = true;
        sqlError = "";
        loading = true;
        pageOffset = Math.max(0, off || 0);
        const hist = [q];
        for (let i = 0; i < sqlHistory.length; i++) {
            if (sqlHistory[i] !== q) hist.push(sqlHistory[i]);
            if (hist.length >= 16) break;
        }
        sqlHistory = hist;
        sqlProc.pendingStdin = JSON.stringify({ sql: q, offset: pageOffset, limit: pageLimit });
        sqlProc.command = [dataHelper, "--run-sql-stdin", activePath];
        sqlProc.running = false;
        sqlProc.running = true;
    }

    function stageCellEdit(rowIdx, colIdx, newValue, isNullFlag) {
        if (sqlMode || isView) return;
        if (rowIdx < 0 || rowIdx >= rows.length || colIdx < 0 || colIdx >= columns.length) return;
        let rowObj = rows[rowIdx];
        let colObj = columns[colIdx];
        let cell = rowObj.cells[colIdx];
        if (cell && cell.isBlob) return;

        let oldVal = cell ? cell.v : "";
        let oldNull = cell ? !!cell.isNull : false;
        if (oldNull === !!isNullFlag && (!isNullFlag && oldVal === String(newValue))) return;

        let key = activeTable + "::" + String(rowObj.rowid) + "::" + colObj.name;
        let entry = {
            key: key,
            op: "update",
            table: activeTable,
            rowid: rowObj.rowid,
            hasRowid: !!rowObj.hasRowid,
            pkMap: rowObj.pkMap || {},
            col: colObj.name,
            value: isNullFlag ? null : String(newValue),
            isNull: !!isNullFlag,
            oldVal: oldVal,
            oldNull: oldNull
        };

        let next = pendingChanges.slice();
        next.push(entry);
        pendingChanges = next;
        redoStack = [];
    }

    function stageInsertBlankRow() {
        if (sqlMode || isView || !activePath) return;
        let rowData = {};
        for (let i = 0; i < columns.length; i++) {
            let c = columns[i];
            if (c.pk && fileKind === "sqlite") continue;
            rowData[c.name] = (fileKind === "sqlite" && c.notnull) ? "" : null;
        }
        let next = pendingChanges.slice();
        next.push({
            key: "ins_" + Date.now() + "_" + next.length,
            op: "insert",
            table: activeTable,
            rowData: rowData
        });
        pendingChanges = next;
        redoStack = [];
        showStatus("Добавление строки в очереди (Commit / Ctrl+S для записи)", false);
    }

    function stageDeleteRow(rowIdx) {
        if (sqlMode || isView || rowIdx < 0 || rowIdx >= rows.length) return;
        let rowObj = rows[rowIdx];
        let next = pendingChanges.slice();
        next.push({
            key: "del_" + String(rowObj.rowid),
            op: "delete",
            table: activeTable,
            rowid: rowObj.rowid,
            hasRowid: !!rowObj.hasRowid,
            pkMap: rowObj.pkMap || {}
        });
        pendingChanges = next;
        redoStack = [];
        showStatus("Удаление строки #" + (pageOffset + rowIdx + 1) + " в очереди", false);
    }

    function pendingEditFor(rowObj, colName) {
        if (!rowObj) return null;
        const key = activeTable + "::" + String(rowObj.rowid) + "::" + colName;
        return _pendingEditMap[key] || null;
    }

    function isRowPendingDelete(rowObj) {
        if (!rowObj) return false;
        return !!_pendingDeleteSet["del_" + String(rowObj.rowid)];
    }

    function undoPending() {
        if (pendingChanges.length === 0) return;
        let next = pendingChanges.slice();
        let popped = next.pop();
        pendingChanges = next;
        let r = redoStack.slice();
        r.push(popped);
        redoStack = r;
        showStatus("Отменено последнее изменение", false);
    }

    function redoPending() {
        if (redoStack.length === 0) return;
        let r = redoStack.slice();
        let restored = r.pop();
        redoStack = r;
        let next = pendingChanges.slice();
        next.push(restored);
        pendingChanges = next;
    }

    function rollbackPending() {
        pendingChanges = [];
        redoStack = [];
        editingRowIdx = -1;
        editingColIdx = -1;
        showStatus("Изменения отменены (Rollback)", false);
    }

    function commitOrSave() {
        if (pendingChanges.length === 0 || !activePath) return;
        loading = true;
        const cmdFlag = (fileKind === "sqlite") ? "--commit-sqlite-stdin" : "--save-flat-stdin";
        saveProc.pendingStdin = JSON.stringify(pendingChanges);
        saveProc.command = [dataHelper, cmdFlag, activePath];
        saveProc.running = false;
        saveProc.running = true;
    }

    function exportData(fmt) {
        if (!activePath) return;
        const colFilters = {};
        if (filterColName !== "" && filterColVal.trim() !== "") colFilters[filterColName] = filterColVal.trim();
        const opts = {
            format: fmt,
            table: activeTable,
            sortCol: sortCol,
            sortDir: sortDir,
            globalSearch: globalSearch.trim(),
            colFilters: colFilters,
            sql: sqlMode ? sqlText.trim() : ""
        };
        exportProc.pendingStdin = JSON.stringify(opts);
        exportProc.command = [dataHelper, "--export-stdin", activePath];
        exportProc.running = false;
        exportProc.running = true;
    }

    function openCellPopover(rowIdx, colIdx) {
        if (rowIdx < 0 || rowIdx >= rows.length || colIdx < 0 || colIdx >= columns.length) return;
        let rObj = rows[rowIdx];
        let cObj = columns[colIdx];
        let cell = rObj.cells[colIdx];
        let pend = pendingEditFor(rObj, cObj.name);
        popRowIdx = rowIdx;
        popColIdx = colIdx;
        popColName = cObj.name;
        popIsNull = pend ? !!pend.isNull : !!cell.isNull;
        popValue = pend ? (pend.isNull ? "" : String(pend.value || "")) : (cell.isNull ? "" : String(cell.v || ""));
        popReadOnly = sqlMode || isView || !!cell.isBlob;
        popJsonStatus = "";
        popJsonIsErr = false;
        cellPopoverOpen = true;
    }

    Timer {
        id: filterDebounce
        interval: 220
        repeat: false
        onTriggered: dgRoot.loadPage(0)
    }

    Keys.onPressed: (ev) => {
        if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_C && dgRoot.editingRowIdx === -1 && !dgRoot.cellPopoverOpen) {
            if (dgRoot.selectedRowIdx >= 0) {
                dgRoot.copySelectionToClipboard(Boolean(ev.modifiers & Qt.ShiftModifier));
                ev.accepted = true;
            }
        }
    }

    Connections {
        target: StudioRouter
        function onSaveActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "DataGrid") dgRoot.commitOrSave();
        }
        function onUndoActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "DataGrid") dgRoot.undoPending();
        }
        function onRedoActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "DataGrid") dgRoot.redoPending();
        }
        function onStudioActionRequested(actionId) {
            if (StudioRouter.activeStudioId !== "DataGrid") return;
            if (actionId === "reset_filters") dgRoot.resetFiltersAndSort();
        }
    }

    // --- Processes ---
    Process {
        id: inspectProc
        stdout: StdioCollector {
            onStreamFinished: {
                dgRoot.loading = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        dgRoot.showStatus(res.error || "Ошибка открытия файла", true);
                        return;
                    }
                    dgRoot.fileKind = res.kind || "";
                    dgRoot.tables = res.tables || [];
                    dgRoot.activeTable = res.defaultTable || "";
                    if (dgRoot.fileKind === "sqlite" && dgRoot.activeTable !== "") {
                        dgRoot.sqlText = "SELECT * FROM \"" + dgRoot.activeTable + "\" LIMIT 200;";
                    }
                    dgRoot.loadPage(0);
                } catch (e) {
                    dgRoot.showStatus("Ошибка разбора метаданных", true);
                }
            }
        }
    }

    Process {
        id: pageProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: {
            write(pendingStdin);
            pendingStdin = "";
            stdinEnabled = false;
        }
        onRunningChanged: if (!running) stdinEnabled = true
        stdout: StdioCollector {
            onStreamFinished: {
                dgRoot.loading = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        dgRoot.showStatus(res.error || "Ошибка чтения страницы", true);
                        return;
                    }
                    dgRoot.isView = !!res.isView;
                    dgRoot.hasRowid = !!res.hasRowid;
                    dgRoot.columns = res.columns || [];
                    dgRoot.syncColWidths(dgRoot.columns);
                    dgRoot.rows = res.rows || [];
                    dgRoot.totalRows = res.totalRows || 0;
                    dgRoot.elapsedMs = res.elapsedMs || 0;
                    if (dgRoot.filterColName === "" && dgRoot.columns.length > 0) {
                        dgRoot.filterColName = dgRoot.columns[0].name;
                    }
                } catch (e) {
                    dgRoot.showStatus("Ошибка разбора данных страницы", true);
                }
            }
        }
    }

    Process {
        id: sqlProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: {
            write(pendingStdin);
            pendingStdin = "";
            stdinEnabled = false;
        }
        onRunningChanged: if (!running) stdinEnabled = true
        stdout: StdioCollector {
            onStreamFinished: {
                dgRoot.loading = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    dgRoot.elapsedMs = res.elapsedMs || 0;
                    if (!res.ok) {
                        dgRoot.sqlError = res.error || "Ошибка SQL";
                        return;
                    }
                    dgRoot.sqlError = "";
                    if (res.isSelect) {
                        dgRoot.columns = res.columns || [];
                        dgRoot.syncColWidths(dgRoot.columns);
                        dgRoot.rows = res.rows || [];
                        dgRoot.totalRows = res.totalRows || 0;
                        dgRoot.showStatus("SQL OK: " + res.totalRows + " строк за " + res.elapsedMs + " мс", false);
                    } else {
                        dgRoot.sqlAffectedRows = res.affectedRows || 0;
                        dgRoot.showStatus("SQL выполнен: затронуто " + dgRoot.sqlAffectedRows + " строк (" + res.elapsedMs + " мс)", false);
                        dgRoot.inspectFile();
                    }
                } catch (e) {
                    dgRoot.sqlError = "Ошибка парсинга ответа SQL";
                }
            }
        }
    }

    Process {
        id: saveProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: {
            write(pendingStdin);
            pendingStdin = "";
            stdinEnabled = false;
        }
        onRunningChanged: if (!running) stdinEnabled = true
        stdout: StdioCollector {
            onStreamFinished: {
                dgRoot.loading = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        dgRoot.showStatus("Ошибка записи (Rollback): " + (res.error || ""), true);
                        return;
                    }
                    dgRoot.pendingChanges = [];
                    dgRoot.redoStack = [];
                    dgRoot.showStatus(dgRoot.fileKind === "sqlite"
                        ? ("Транзакция зафиксирована (" + (res.applied || 0) + " изм.)")
                        : ("Файл сохранён атомарно (" + (res.rowCount || 0) + " строк)"), false);
                    dgRoot.inspectFile();
                } catch (e) {
                    dgRoot.showStatus("Ошибка обработки результата сохранения", true);
                }
            }
        }
    }

    Process {
        id: exportProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: {
            write(pendingStdin);
            pendingStdin = "";
            stdinEnabled = false;
        }
        onRunningChanged: if (!running) stdinEnabled = true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) {
                        dgRoot.showStatus("Экспортировано " + res.rows + " строк → " + StudioRouter.shortenPath(res.outPath), false);
                    } else {
                        dgRoot.showStatus("Ошибка экспорта: " + (res.error || ""), true);
                    }
                } catch (e) {
                    dgRoot.showStatus("Ошибка экспорта", true);
                }
            }
        }
    }

    // =========================================================================
    // MAIN UI LAYOUT (Sidebar + Content)
    // =========================================================================
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // --- LEFT SIDEBAR (Tables / Schema Jump / File Info) ---
        Rectangle {
            Layout.preferredWidth: 214
            Layout.fillHeight: true
            color: Qt.alpha(Theme.uiCard, Theme.uiIsDark ? 0.65 : 0.72)

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: Theme.uiBorder
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: dgRoot.fileKind === "sqlite" ? "ТАБЛИЦЫ SQLITE" : (dgRoot.fileKind !== "" ? dgRoot.fileKind.toUpperCase() : "DATAGRID")
                        color: Theme.uiAccent
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1.0
                    }
                    Item { Layout.fillWidth: true }
                    // Quick Refresh
                    StudioButton_UX {
                        implicitHeight: 26
                        hPad: 7
                        label: "\uf021"
                        mono: true
                        onTriggered: dgRoot.inspectFile()
                    }
                }

                // Prominent «Схема» button in sidebar (switches directly to SchemaEditor on the same DB)
                StudioButton_UX {
                    visible: dgRoot.fileKind === "sqlite" || dgRoot.activePath === ""
                    Layout.fillWidth: true
                    implicitHeight: 32
                    active: true
                    icon: "\uf0e8"
                    label: dgRoot.fileKind === "sqlite" ? "Схема (SchemaEditor)" : "+ Создать .db схему"
                    onTriggered: StudioRouter.switchPeerStudio("SchemaEditor")
                }

                // Tables / Views List
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    reuseItems: true
                    pixelAligned: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: 3
                    model: dgRoot.tables
                    delegate: Rectangle {
                        id: tblItem
                        required property var modelData
                        readonly property bool isCur: modelData.name === dgRoot.activeTable && !dgRoot.sqlMode
                        width: ListView.view.width
                        height: 32
                        radius: Theme.uiRad(7)
                        color: isCur
                               ? Qt.alpha(Theme.uiAccent, Theme.uiIsDark ? 0.22 : 0.15)
                               : (tblM.containsMouse ? Qt.alpha(Theme.uiText, 0.06) : "transparent")
                        border.width: isCur ? 1 : 0
                        border.color: Qt.alpha(Theme.uiAccent, 0.55)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 6
                            Text {
                                text: tblItem.modelData.type === "view" ? "\uf06e" : "\uf0ce"
                                color: tblItem.isCur ? Theme.uiAccent : Theme.uiTextDim
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                            }
                            Text {
                                Layout.fillWidth: true
                                text: tblItem.modelData.name || ""
                                color: tblItem.isCur ? Theme.uiText : Theme.uiTextDim
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                                font.bold: tblItem.isCur
                                elide: Text.ElideRight
                            }
                            Text {
                                text: String(tblItem.modelData.rowCount || 0)
                                color: Theme.uiTextDim
                                font.family: Theme.uiFontMono
                                font.pixelSize: 10
                            }
                        }

                        MouseArea {
                            id: tblM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (dgRoot.pendingChanges.length > 0) dgRoot.rollbackPending();
                                dgRoot.sqlMode = false;
                                dgRoot.activeTable = tblItem.modelData.name;
                                dgRoot.sortCol = "";
                                dgRoot.filterColName = "";
                                dgRoot.filterColVal = "";
                                dgRoot.sqlText = "SELECT * FROM \"" + tblItem.modelData.name + "\" LIMIT 200;";
                                dgRoot.loadPage(0);
                            }
                        }
                    }
                }

                // Export Section
                Rectangle {
                    visible: dgRoot.activePath !== "" && dgRoot.columns.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    radius: Theme.uiRad(9)
                    color: Qt.alpha(Theme.uiBg, 0.45)
                    border.width: 1
                    border.color: Theme.uiBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 5
                        Text {
                            text: "ЭКСПОРТ РЕЗУЛЬТАТА"
                            color: Theme.uiTextDim
                            font.family: Theme.uiFontMono
                            font.pixelSize: 9
                            font.bold: true
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            StudioButton_UX { Layout.fillWidth: true; implicitHeight: 26; hPad: 6; fontSize: 10; label: "CSV"; onTriggered: dgRoot.exportData("csv") }
                            StudioButton_UX { Layout.fillWidth: true; implicitHeight: 26; hPad: 6; fontSize: 10; label: "TSV"; onTriggered: dgRoot.exportData("tsv") }
                            StudioButton_UX { Layout.fillWidth: true; implicitHeight: 26; hPad: 6; fontSize: 10; label: "JSON"; onTriggered: dgRoot.exportData("json") }
                        }
                    }
                }
            }
        }

        // --- RIGHT WORKSPACE (SQL Bar + Filter Bar + Virtualized Grid + Pagination) ---
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Empty State (no file opened yet)
            Item {
                visible: dgRoot.activePath === ""
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 48, 480)
                    spacing: 12

                    StudioDepCard { studioId: "DataGrid" }

                    Text {
                        text: "DATAGRID // ТАБЛИЦЫ И SQLITE"
                        color: Theme.uiAccent
                        font.family: Theme.uiFontMono
                        font.pixelSize: 12
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Откройте .db, .sqlite, .csv, .tsv или табличный .json из FileManager, перетащите сюда или введите путь:"
                        color: Theme.uiTextDim
                        font.family: Theme.uiFontDisplay
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: Theme.uiRad(8)
                            color: Qt.alpha(Theme.uiCard, 0.85)
                            border.width: 1
                            border.color: emptyPathIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                            TextInput {
                                id: emptyPathIn
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: Text.AlignVCenter
                                color: Theme.uiText
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                                clip: true
                                onAccepted: if (text.trim() !== "") StudioRouter.openWith("DataGrid", text.trim())
                                Text {
                                    visible: emptyPathIn.text === ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "~/data/app.db или ~/table.csv ..."
                                    color: Theme.uiTextDim
                                    opacity: 0.6
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 11
                                }
                            }
                        }
                        StudioButton_UX {
                            implicitHeight: 34
                            label: "Открыть"
                            primary: true
                            onTriggered: if (emptyPathIn.text.trim() !== "") StudioRouter.openWith("DataGrid", emptyPathIn.text.trim())
                        }
                    }
                }
            }

            // 1. SQL Query Console Bar (SQLite only)
            Rectangle {
                visible: dgRoot.activePath !== "" && dgRoot.fileKind === "sqlite"
                Layout.fillWidth: true
                Layout.preferredHeight: dgRoot.sqlError !== "" ? 68 : 42
                color: Qt.alpha(Theme.uiCard, 0.55)

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 1; color: Theme.uiBorder
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: "SQL>"
                            color: Theme.uiAccent
                            font.family: Theme.uiFontMono
                            font.pixelSize: 11
                            font.bold: true
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: Theme.uiRad(6)
                            color: Qt.alpha(Theme.uiBg, 0.72)
                            border.width: 1
                            border.color: sqlInput.activeFocus ? Theme.uiAccent : Theme.uiBorder
                            TextInput {
                                id: sqlInput
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                text: dgRoot.sqlText
                                onTextEdited: dgRoot.sqlText = text
                                color: Theme.uiText
                                selectionColor: Qt.alpha(Theme.uiAccent, 0.35)
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                                clip: true
                                Keys.onPressed: (ev) => {
                                    if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) && (ev.modifiers & Qt.ControlModifier)) {
                                        dgRoot.runSqlQuery(sqlInput.text, 0);
                                        ev.accepted = true;
                                    }
                                }
                            }
                        }

                        StudioButton_UX {
                            implicitHeight: 26; fontSize: 10
                            label: "▶ Run"
                            primary: true
                            onTriggered: dgRoot.runSqlQuery(sqlInput.text, 0)
                        }
                        StudioButton_UX {
                            implicitHeight: 26; fontSize: 10
                            visible: dgRoot.sqlMode
                            label: "Таблица"
                            onTriggered: {
                                dgRoot.sqlMode = false;
                                dgRoot.sqlError = "";
                                dgRoot.loadPage(0);
                            }
                        }
                        StudioButton_UX {
                            implicitHeight: 26; fontSize: 10
                            visible: dgRoot.sqlHistory.length > 0
                            label: "История (" + dgRoot.sqlHistory.length + ")"
                            onTriggered: dgRoot.sqlHistoryOpen = !dgRoot.sqlHistoryOpen
                        }
                    }

                    Text {
                        visible: dgRoot.sqlError !== ""
                        Layout.fillWidth: true
                        text: "SQL Error: " + dgRoot.sqlError
                        color: Theme.uiDanger
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }
            }

            // 2. Search, Column Filter & Pending Transaction Bar
            Rectangle {
                visible: dgRoot.activePath !== ""
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                color: Qt.alpha(Theme.uiBg, 0.45)

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 1; color: Theme.uiBorder
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 6

                    // Global search
                    Rectangle {
                        Layout.preferredWidth: 190
                        Layout.preferredHeight: 26
                        radius: Theme.uiRad(6)
                        color: Qt.alpha(Theme.uiCard, 0.85)
                        border.width: 1
                        border.color: searchIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                        TextInput {
                            id: searchIn
                            anchors.fill: parent
                            anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            color: Theme.uiText
                            font.family: Theme.uiFontMono
                            font.pixelSize: 11
                            clip: true
                            onTextEdited: {
                                dgRoot.globalSearch = text;
                                filterDebounce.restart();
                            }
                            Text {
                                visible: searchIn.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf002 Поиск по всем..."
                                color: Theme.uiTextDim
                                opacity: 0.65
                                font.family: Theme.uiFontMono
                                font.pixelSize: 10
                            }
                        }
                    }

                    // Column filter selector + value
                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        visible: dgRoot.columns.length > 0 && !dgRoot.sqlMode
                        label: (dgRoot.filterColName || "Колонка") + " ▾"
                        onTriggered: {
                            if (dgRoot.columns.length === 0) return;
                            let idx = 0;
                            for (let i = 0; i < dgRoot.columns.length; i++) {
                                if (dgRoot.columns[i].name === dgRoot.filterColName) { idx = (i + 1) % dgRoot.columns.length; break; }
                            }
                            dgRoot.filterColName = dgRoot.columns[idx].name;
                            if (dgRoot.filterColVal.trim() !== "") filterDebounce.restart();
                        }
                    }

                    Rectangle {
                        visible: dgRoot.columns.length > 0 && !dgRoot.sqlMode
                        Layout.preferredWidth: 145
                        Layout.preferredHeight: 26
                        radius: Theme.uiRad(6)
                        color: Qt.alpha(Theme.uiCard, 0.85)
                        border.width: 1
                        border.color: colFiltIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                        TextInput {
                            id: colFiltIn
                            anchors.fill: parent
                            anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            color: Theme.uiText
                            font.family: Theme.uiFontMono
                            font.pixelSize: 11
                            clip: true
                            onTextEdited: {
                                dgRoot.filterColVal = text;
                                filterDebounce.restart();
                            }
                            Text {
                                visible: colFiltIn.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Фильтр колонки..."
                                color: Theme.uiTextDim
                                opacity: 0.65
                                font.family: Theme.uiFontMono
                                font.pixelSize: 10
                            }
                        }
                    }

                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        visible: dgRoot.hasActiveFilters
                        label: "Reset filters"
                        onTriggered: dgRoot.resetFiltersAndSort()
                    }

                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        visible: dgRoot.selectedRowIdx >= 0 && dgRoot.rows.length > 0
                        label: "Копир. строку"
                        onTriggered: dgRoot.copySelectionToClipboard(true)
                    }

                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        visible: !dgRoot.sqlMode && !dgRoot.isView && dgRoot.columns.length > 0
                        label: "+ Строка"
                        onTriggered: dgRoot.stageInsertBlankRow()
                    }

                    Item { Layout.fillWidth: true }

                    // Pending changes badge + Commit/Save & Rollback/Undo
                    Rectangle {
                        visible: dgRoot.pendingChanges.length > 0
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: pendLbl.implicitWidth + 12
                        radius: Theme.uiRad(6)
                        color: Qt.alpha(Theme.uiWarning, 0.20)
                        border.width: 1
                        border.color: Qt.alpha(Theme.uiWarning, 0.65)
                        Text {
                            id: pendLbl
                            anchors.centerIn: parent
                            text: "Правки: " + dgRoot.pendingChanges.length
                            textFormat: Text.PlainText
                            color: Theme.uiWarning
                            font.family: Theme.uiFontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        visible: dgRoot.pendingChanges.length > 0
                        label: dgRoot.fileKind === "sqlite" ? "Rollback" : "Undo"
                        danger: dgRoot.fileKind === "sqlite"
                        onTriggered: {
                            if (dgRoot.fileKind === "sqlite") dgRoot.rollbackPending();
                            else dgRoot.undoPending();
                        }
                    }

                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        visible: dgRoot.pendingChanges.length > 0
                        label: dgRoot.fileKind === "sqlite" ? "Commit" : "Сохранить"
                        primary: true
                        onTriggered: dgRoot.commitOrSave()
                    }
                }
            }

            // 3. Virtualized Data Table with Sticky Resizable Column Headers
            Item {
                visible: dgRoot.activePath !== ""
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                // Sticky Column Header Strip (tracks tableHFlick.contentX)
                Rectangle {
                    id: headerStrip
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 32
                    color: Qt.alpha(Theme.uiCard, 0.94)
                    clip: true
                    z: 10

                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        height: 1; color: Theme.uiBorder
                    }

                    Row {
                        id: headerRow
                        height: parent.height
                        spacing: 0
                        transform: Translate { x: -Math.round(tableHFlick.contentX) }

                        // Row index header (#)
                        Rectangle {
                            width: dgRoot.rowNumW
                            height: parent.height
                            color: "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: "#"
                                color: Theme.uiTextDim
                                font.family: Theme.uiFontMono
                                font.pixelSize: 10
                                font.bold: true
                            }
                            Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: Theme.uiBorder }
                        }

                        Repeater {
                            model: dgRoot.columns
                            delegate: Rectangle {
                                id: hdrCell
                                required property var modelData
                                required property int index
                                readonly property int colW: (index < dgRoot.colWidths.length) ? dgRoot.colWidths[index] : 150
                                readonly property bool isSorted: dgRoot.sortCol === modelData.name

                                width: colW
                                height: headerStrip.height
                                color: hdrM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.10) : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 10
                                    spacing: 4

                                    Text {
                                        visible: !!hdrCell.modelData.pk
                                        text: "PK"
                                        color: Theme.uiWarning
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: hdrCell.modelData.name || ""
                                        color: hdrCell.isSorted ? Theme.uiAccent : Theme.uiText
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 11
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: hdrCell.isSorted
                                        text: dgRoot.sortDir === "asc" ? "▲" : "▼"
                                        color: Theme.uiAccent
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 9
                                    }
                                }

                                MouseArea {
                                    id: hdrM
                                    anchors.fill: parent
                                    anchors.rightMargin: 6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (dgRoot.sqlMode) return;
                                        if (dgRoot.sortCol === hdrCell.modelData.name) {
                                            dgRoot.sortDir = (dgRoot.sortDir === "asc") ? "desc" : "asc";
                                        } else {
                                            dgRoot.sortCol = hdrCell.modelData.name;
                                            dgRoot.sortDir = "asc";
                                        }
                                        dgRoot.loadPage(0);
                                    }
                                }

                                // Drag-to-resize column handle
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 1
                                    color: resizeM.containsMouse || resizeM.pressed ? Theme.uiAccent : Theme.uiBorder
                                }
                                MouseArea {
                                    id: resizeM
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 8
                                    hoverEnabled: true
                                    cursorShape: Qt.SplitHCursor
                                    property real startGlobalX: 0
                                    property int startColW: 150
                                    onPressed: (mouse) => {
                                        startGlobalX = mapToItem(dgRoot, mouse.x, 0).x;
                                        startColW = hdrCell.colW;
                                    }
                                    onPositionChanged: (mouse) => {
                                        if (!pressed) return;
                                        let curX = mapToItem(dgRoot, mouse.x, 0).x;
                                        dgRoot.setColWidth(hdrCell.index, startColW + (curX - startGlobalX));
                                    }
                                }
                            }
                        }
                    }
                }

                // Horizontal Flickable wrapping Virtualized Vertical ListView
                Flickable {
                    id: tableHFlick
                    anchors.top: headerStrip.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: dgRoot.totalTableW
                    contentHeight: height
                    clip: true

                    ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }

                    ListView {
                        id: rowList
                        width: Math.max(tableHFlick.width, dgRoot.totalTableW)
                        height: tableHFlick.height
                        model: dgRoot.rows
                        cacheBuffer: 280
                        clip: true
                        reuseItems: true
                        pixelAligned: true
                        boundsBehavior: Flickable.StopAtBounds

                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: rowDel
                            required property var modelData
                            required property int index
                            readonly property bool markedDel: dgRoot.isRowPendingDelete(modelData)

                            width: rowList.width
                            height: 28
                            color: markedDel
                                   ? Qt.alpha(Theme.uiDanger, 0.16)
                                   : (index % 2 === 0 ? "transparent" : Qt.alpha(Theme.uiText, Theme.uiIsDark ? 0.025 : 0.03))

                            Rectangle {
                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                height: 1; color: Qt.alpha(Theme.uiBorder, 0.55)
                            }

                            Row {
                                anchors.fill: parent
                                spacing: 0

                                // Row number + quick delete button on hover
                                Rectangle {
                                    width: dgRoot.rowNumW
                                    height: parent.height
                                    color: Qt.alpha(Theme.uiCard, 0.45)

                                    Text {
                                        visible: !rowNumM.containsMouse || dgRoot.sqlMode || dgRoot.isView
                                        anchors.centerIn: parent
                                        text: String(dgRoot.pageOffset + rowDel.index + 1)
                                        color: rowDel.markedDel ? Theme.uiDanger : Theme.uiTextDim
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 10
                                    }
                                    Text {
                                        visible: rowNumM.containsMouse && !dgRoot.sqlMode && !dgRoot.isView
                                        anchors.centerIn: parent
                                        text: "\uf1f8"
                                        color: Theme.uiDanger
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 11
                                    }
                                    MouseArea {
                                        id: rowNumM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: (!dgRoot.sqlMode && !dgRoot.isView) ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: if (!dgRoot.sqlMode && !dgRoot.isView) dgRoot.stageDeleteRow(rowDel.index)
                                    }
                                    Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: Theme.uiBorder }
                                }

                                // Cells
                                Repeater {
                                    model: rowDel.modelData.cells || []
                                    delegate: Rectangle {
                                        id: cellBox
                                        required property var modelData
                                        required property int index
                                        readonly property var colDef: (index < dgRoot.columns.length) ? dgRoot.columns[index] : null
                                        readonly property var pendEdit: colDef ? dgRoot.pendingEditFor(rowDel.modelData, colDef.name) : null
                                        readonly property bool dispNull: pendEdit ? !!pendEdit.isNull : !!modelData.isNull
                                        readonly property bool dispBlob: !pendEdit && !!modelData.isBlob
                                        readonly property string dispVal: pendEdit ? (pendEdit.isNull ? "NULL" : String(pendEdit.value || "")) : String(modelData.v || "")
                                        readonly property bool isLong: !dispNull && !dispBlob && (dispVal.length > 44 || dispVal.indexOf("\n") !== -1)
                                        readonly property bool isEditing: dgRoot.editingRowIdx === rowDel.index && dgRoot.editingColIdx === index
                                        readonly property bool isSelected: dgRoot.selectedRowIdx === rowDel.index && (dgRoot.selectedColIdx === index || dgRoot.selectedColIdx === -1)

                                        width: (index < dgRoot.colWidths.length) ? dgRoot.colWidths[index] : 150
                                        height: rowDel.height
                                        color: isEditing
                                               ? Qt.alpha(Theme.uiAccent, 0.16)
                                               : (pendEdit
                                                  ? Qt.alpha(Theme.uiWarning, Theme.uiIsDark ? 0.18 : 0.14)
                                                  : (isSelected ? Qt.alpha(Theme.uiAccent, 0.12) : "transparent"))
                                        border.width: (isEditing || (dgRoot.selectedRowIdx === rowDel.index && dgRoot.selectedColIdx === index)) ? 1 : 0
                                        border.color: Theme.uiAccent

                                        // Pending corner dot
                                        Rectangle {
                                            visible: cellBox.pendEdit !== null && !cellBox.isEditing
                                            anchors.top: parent.top; anchors.right: parent.right
                                            anchors.margins: 3
                                            width: 5; height: 5; radius: 3
                                            color: Theme.uiWarning
                                        }

                                        // Display text (NULL / BLOB / Value)
                                        Text {
                                            visible: !cellBox.isEditing
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: cellBox.isLong ? 20 : 8
                                            verticalAlignment: Text.AlignVCenter
                                            text: cellBox.dispVal.replace(/\r?\n/g, " ↵ ")
                                            elide: Text.ElideRight
                                            color: cellBox.dispNull
                                                   ? Theme.uiTextDim
                                                   : (cellBox.dispBlob ? Theme.uiAccent : Theme.uiText)
                                            opacity: cellBox.dispNull ? 0.62 : 1.0
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 11
                                            font.italic: cellBox.dispNull
                                        }

                                        // Long-text expand indicator
                                        Text {
                                            visible: !cellBox.isEditing && cellBox.isLong
                                            anchors.right: parent.right
                                            anchors.rightMargin: 5
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "⤢"
                                            color: Theme.uiAccent
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 10
                                        }

                                        // Inline TextInput (only active when editing this cell)
                                        Loader {
                                            active: cellBox.isEditing
                                            anchors.fill: parent
                                            anchors.leftMargin: 6
                                            anchors.rightMargin: 6
                                            sourceComponent: TextInput {
                                                id: inlineEd
                                                property bool _cancelled: false
                                                property bool _committed: false
                                                verticalAlignment: Text.AlignVCenter
                                                text: cellBox.dispNull ? "" : cellBox.dispVal
                                                color: Theme.uiText
                                                selectionColor: Qt.alpha(Theme.uiAccent, 0.35)
                                                font.family: Theme.uiFontMono
                                                font.pixelSize: 11
                                                selectByMouse: true
                                                clip: true
                                                function commitEdit() {
                                                    if (_committed || _cancelled) return;
                                                    _committed = true;
                                                    dgRoot.stageCellEdit(rowDel.index, cellBox.index, text, false);
                                                    dgRoot.editingRowIdx = -1;
                                                    dgRoot.editingColIdx = -1;
                                                }
                                                Component.onCompleted: {
                                                    forceActiveFocus();
                                                    selectAll();
                                                }
                                                onAccepted: commitEdit()
                                                onActiveFocusChanged: {
                                                    if (!activeFocus && !_cancelled && !_committed) commitEdit();
                                                }
                                                Keys.onEscapePressed: {
                                                    _cancelled = true;
                                                    dgRoot.editingRowIdx = -1;
                                                    dgRoot.editingColIdx = -1;
                                                }
                                            }
                                        }

                                        MouseArea {
                                            visible: !cellBox.isEditing
                                            anchors.fill: parent
                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                            onClicked: (mouse) => {
                                                dgRoot.forceActiveFocus();
                                                dgRoot.selectedRowIdx = rowDel.index;
                                                dgRoot.selectedColIdx = cellBox.index;
                                                if (mouse.button === Qt.RightButton || cellBox.isLong) {
                                                    dgRoot.openCellPopover(rowDel.index, cellBox.index);
                                                }
                                            }
                                            onDoubleClicked: {
                                                if (cellBox.dispBlob) {
                                                    dgRoot.showStatus("BLOB-ячейка (" + cellBox.modelData.blobLen + " байт) — только чтение", false);
                                                    return;
                                                }
                                                if (dgRoot.sqlMode || dgRoot.isView) {
                                                    dgRoot.openCellPopover(rowDel.index, cellBox.index);
                                                    return;
                                                }
                                                if (cellBox.isLong) {
                                                    dgRoot.openCellPopover(rowDel.index, cellBox.index);
                                                } else {
                                                    dgRoot.editingRowIdx = rowDel.index;
                                                    dgRoot.editingColIdx = cellBox.index;
                                                }
                                            }
                                        }

                                        Rectangle {
                                            anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                                            width: 1; color: Qt.alpha(Theme.uiBorder, 0.5)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Lazy SQL History Dropdown Overlay (0 nodes when closed)
                Loader {
                    active: dgRoot.sqlHistoryOpen && dgRoot.sqlHistory.length > 0
                    visible: active
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 10
                    width: Math.min(parent.width - 24, 460)
                    height: item ? item.implicitHeight : 0
                    z: 40
                    sourceComponent: Rectangle {
                        width: Math.min(dgRoot.width - 24, 460)
                        implicitHeight: Math.min(240, histCol.implicitHeight + 16)
                        height: implicitHeight
                        radius: Theme.uiRad(10)
                        color: Theme.uiCard
                        border.width: 1
                        border.color: Theme.uiAccent
                        clip: true

                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 8
                            contentHeight: histCol.implicitHeight
                            clip: true
                            Column {
                                id: histCol
                                width: parent.width
                                spacing: 4
                                Repeater {
                                    model: dgRoot.sqlHistory
                                    delegate: Rectangle {
                                        id: hItem
                                        required property string modelData
                                        width: histCol.width
                                        height: 26
                                        radius: Theme.uiRad(6)
                                        color: hM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.16) : "transparent"
                                        Text {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8; anchors.rightMargin: 8
                                            verticalAlignment: Text.AlignVCenter
                                            text: hItem.modelData
                                            textFormat: Text.PlainText
                                            color: Theme.uiText
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }
                                        MouseArea {
                                            id: hM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                dgRoot.sqlHistoryOpen = false;
                                                dgRoot.runSqlQuery(hItem.modelData, 0);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Lazy Long-Text & NULL Cell Inspector Popover (0 nodes when closed)
                Loader {
                    active: dgRoot.cellPopoverOpen
                    visible: active
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 40, 480)
                    height: Math.min(parent.height - 40, 290)
                    z: 50
                    sourceComponent: Rectangle {
                        radius: Theme.uiRad(12)
                        color: Theme.uiCard
                        border.width: 1
                        border.color: Theme.uiAccent

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "Ячейка: " + dgRoot.popColName + (dgRoot.popReadOnly ? " (RO)" : "")
                                    textFormat: Text.PlainText
                                    color: Theme.uiAccent
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                StudioButton_UX {
                                    implicitHeight: 26; fontSize: 10
                                    visible: !dgRoot.popIsNull
                                    label: "Format JSON"
                                    mono: true
                                    onTriggered: dgRoot.formatPopoverJson()
                                }
                                StudioButton_UX {
                                    implicitHeight: 26; fontSize: 10
                                    visible: !dgRoot.popReadOnly
                                    label: dgRoot.popIsNull ? "NULL ✓" : "Set NULL"
                                    primary: dgRoot.popIsNull
                                    onTriggered: dgRoot.popIsNull = !dgRoot.popIsNull
                                }
                                StudioButton_UX {
                                    implicitHeight: 26; hPad: 8; fontSize: 10
                                    label: "×"
                                    onTriggered: dgRoot.cellPopoverOpen = false
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: Theme.uiRad(8)
                                color: Qt.alpha(Theme.uiBg, 0.78)
                                border.width: 1
                                border.color: Theme.uiBorder
                                clip: true

                                ScrollView {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    TextEdit {
                                        id: popTextEdit
                                        property bool _syncing: false
                                        readOnly: dgRoot.popReadOnly || dgRoot.popIsNull
                                        textFormat: TextEdit.PlainText
                                        selectByMouse: true
                                        color: dgRoot.popIsNull ? Theme.uiTextDim : Theme.uiText
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 11
                                        wrapMode: TextEdit.Wrap
                                        function syncText() {
                                            _syncing = true;
                                            text = dgRoot.popIsNull ? "NULL" : dgRoot.popValue;
                                            _syncing = false;
                                        }
                                        Component.onCompleted: syncText()
                                        onTextChanged: if (!_syncing && !dgRoot.popIsNull) dgRoot.popValue = text
                                        Connections {
                                            target: dgRoot
                                            function onPopIsNullChanged() { popTextEdit.syncText(); }
                                            function onPopValueChanged() {
                                                if (!popTextEdit._syncing && !dgRoot.popIsNull && popTextEdit.text !== dgRoot.popValue) {
                                                    popTextEdit.syncText();
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Text {
                                    visible: dgRoot.popJsonStatus !== ""
                                    Layout.fillWidth: true
                                    text: dgRoot.popJsonStatus
                                    textFormat: Text.PlainText
                                    color: dgRoot.popJsonIsErr ? Theme.uiDanger : Theme.uiSuccess
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                                Item { visible: dgRoot.popJsonStatus === ""; Layout.fillWidth: true }
                                StudioButton_UX {
                                    implicitHeight: 26; fontSize: 10
                                    label: "Отмена"
                                    onTriggered: dgRoot.cellPopoverOpen = false
                                }
                                StudioButton_UX {
                                    implicitHeight: 26; fontSize: 10
                                    visible: !dgRoot.popReadOnly
                                    label: "Применить"
                                    primary: true
                                    onTriggered: {
                                        dgRoot.stageCellEdit(dgRoot.popRowIdx, dgRoot.popColIdx, dgRoot.popValue, dgRoot.popIsNull);
                                        dgRoot.cellPopoverOpen = false;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 4. Bottom Pagination & Telemetry Footer
            Rectangle {
                visible: dgRoot.activePath !== ""
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                color: Qt.alpha(Theme.uiCard, 0.85)

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    height: 1; color: Theme.uiBorder
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        text: {
                            if (dgRoot.loading) return "Загрузка...";
                            if (dgRoot.totalRows === 0) return "0 строк";
                            let s = dgRoot.pageOffset + 1;
                            let e = Math.min(dgRoot.totalRows, dgRoot.pageOffset + dgRoot.rows.length);
                            return "Строки " + s + "–" + e + " из " + dgRoot.totalRows + " · " + dgRoot.elapsedMs + " мс";
                        }
                        color: Theme.uiTextDim
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: dgRoot.statusMsg !== ""
                        text: dgRoot.statusMsg
                        color: dgRoot.statusIsErr ? Theme.uiDanger : Theme.uiSuccess
                        font.family: Theme.uiFontDisplay
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Item { visible: dgRoot.statusMsg === ""; Layout.fillWidth: true }

                    // Pagination Controls (200 rows/page)
                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        label: "← Пред"
                        enabled: dgRoot.pageOffset > 0 && !dgRoot.loading
                        onTriggered: dgRoot.loadPage(Math.max(0, dgRoot.pageOffset - dgRoot.pageLimit))
                    }
                    Text {
                        readonly property int curPage: Math.floor(dgRoot.pageOffset / dgRoot.pageLimit) + 1
                        readonly property int totalPages: Math.max(1, Math.ceil(dgRoot.totalRows / dgRoot.pageLimit))
                        text: curPage + " / " + totalPages
                        textFormat: Text.PlainText
                        color: Theme.uiText
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                        font.bold: true
                    }
                    StudioButton_UX {
                        implicitHeight: 26; fontSize: 10
                        label: "След →"
                        enabled: (dgRoot.pageOffset + dgRoot.pageLimit) < dgRoot.totalRows && !dgRoot.loading
                        onTriggered: dgRoot.loadPage(dgRoot.pageOffset + dgRoot.pageLimit)
                    }
                }
            }
        }
    }
}
