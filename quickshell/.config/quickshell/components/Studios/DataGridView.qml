// =========================================================================
// [Studio] DATAGRID — Virtualized SQLite / CSV / TSV / Tabular JSON Studio
// - 200-row paginated async Python stdlib backend (studio_data.py)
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

    readonly property string dataScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_data.py"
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
    property var redoStack: []
    property int editingRowIdx: -1
    property int editingColIdx: -1

    // --- Long Text / Cell Popover State ---
    property bool cellPopoverOpen: false
    property int popRowIdx: -1
    property int popColIdx: -1
    property string popColName: ""
    property string popValue: ""
    property bool popIsNull: false
    property bool popReadOnly: false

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
    }

    onActivePathChanged: {
        resetAllState();
        if (activePath !== "") inspectFile();
    }

    Component.onCompleted: {
        if (activePath !== "") inspectFile();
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
        cellPopoverOpen = false;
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

    // --- Backend Process Helpers (strictly array args, async) ---
    function inspectFile() {
        if (!activePath) return;
        loading = true;
        inspectProc.command = ["python3", dataScript, "--inspect", activePath];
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
        let colFilters = {};
        if (filterColName !== "" && filterColVal.trim() !== "") {
            colFilters[filterColName] = filterColVal.trim();
        }
        let opts = {
            table: activeTable,
            offset: pageOffset,
            limit: pageLimit,
            sortCol: sortCol,
            sortDir: sortDir,
            globalSearch: globalSearch.trim(),
            colFilters: colFilters
        };
        pageProc.command = ["python3", dataScript, "--query-page", activePath, JSON.stringify(opts)];
        pageProc.running = false;
        pageProc.running = true;
    }

    function runSqlQuery(sqlStr, off) {
        if (!activePath || fileKind !== "sqlite") return;
        let q = String(sqlStr || "").trim();
        if (!q) return;
        sqlText = q;
        sqlMode = true;
        sqlError = "";
        loading = true;
        pageOffset = Math.max(0, off || 0);
        // Push to history (deduplicated)
        let hist = [q];
        for (let i = 0; i < sqlHistory.length; i++) {
            if (sqlHistory[i] !== q) hist.push(sqlHistory[i]);
            if (hist.length >= 16) break;
        }
        sqlHistory = hist;
        sqlProc.command = ["python3", dataScript, "--run-sql", activePath, q, String(pageOffset), String(pageLimit)];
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
        if (!rowObj || pendingChanges.length === 0) return null;
        let key = activeTable + "::" + String(rowObj.rowid) + "::" + colName;
        for (let i = pendingChanges.length - 1; i >= 0; i--) {
            if (pendingChanges[i].op === "update" && pendingChanges[i].key === key) return pendingChanges[i];
        }
        return null;
    }

    function isRowPendingDelete(rowObj) {
        if (!rowObj || pendingChanges.length === 0) return false;
        let dk = "del_" + String(rowObj.rowid);
        for (let i = 0; i < pendingChanges.length; i++) {
            if (pendingChanges[i].op === "delete" && pendingChanges[i].key === dk) return true;
        }
        return false;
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
        let cmdFlag = (fileKind === "sqlite") ? "--commit-sqlite" : "--save-flat";
        saveProc.command = ["python3", dataScript, cmdFlag, activePath, JSON.stringify(pendingChanges)];
        saveProc.running = false;
        saveProc.running = true;
    }

    function exportData(fmt) {
        if (!activePath) return;
        let colFilters = {};
        if (filterColName !== "" && filterColVal.trim() !== "") colFilters[filterColName] = filterColVal.trim();
        let opts = {
            format: fmt,
            table: activeTable,
            sortCol: sortCol,
            sortDir: sortDir,
            globalSearch: globalSearch.trim(),
            colFilters: colFilters,
            sql: sqlMode ? sqlText.trim() : ""
        };
        exportProc.command = ["python3", dataScript, "--export", activePath, JSON.stringify(opts)];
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
        cellPopoverOpen = true;
    }

    Timer {
        id: filterDebounce
        interval: 220
        repeat: false
        onTriggered: dgRoot.loadPage(0)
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
                    DgBtn {
                        label: "\uf021"
                        mono: true
                        onTriggered: dgRoot.inspectFile()
                    }
                }

                // Prominent «Схема» button in sidebar (switches directly to SchemaEditor on the same DB)
                Rectangle {
                    visible: dgRoot.fileKind === "sqlite" || dgRoot.activePath === ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: Theme.uiRad(8)
                    color: schemaJumpM.containsMouse ? Theme.uiAccent : Qt.alpha(Theme.uiAccent, 0.16)
                    border.width: 1
                    border.color: Theme.uiAccent
                    Behavior on color { ColorAnimation { duration: 110 } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            text: "\uf0e8"
                            color: schemaJumpM.containsMouse ? Theme.uiOnAccent : Theme.uiAccent
                            font.family: Theme.uiFontMono
                            font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: dgRoot.fileKind === "sqlite" ? "Схема (SchemaEditor)" : "+ Создать .db схему"
                            color: schemaJumpM.containsMouse ? Theme.uiOnAccent : Theme.uiText
                            font.family: Theme.uiFontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        id: schemaJumpM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: StudioRouter.switchPeerStudio("SchemaEditor")
                    }
                }

                // Tables / Views List
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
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
                            DgBtn { Layout.fillWidth: true; label: "CSV"; onTriggered: dgRoot.exportData("csv") }
                            DgBtn { Layout.fillWidth: true; label: "TSV"; onTriggered: dgRoot.exportData("tsv") }
                            DgBtn { Layout.fillWidth: true; label: "JSON"; onTriggered: dgRoot.exportData("json") }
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
                        DgBtn {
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

                        DgBtn {
                            label: "▶ Run"
                            primary: true
                            onTriggered: dgRoot.runSqlQuery(sqlInput.text, 0)
                        }
                        DgBtn {
                            visible: dgRoot.sqlMode
                            label: "Таблица"
                            onTriggered: {
                                dgRoot.sqlMode = false;
                                dgRoot.sqlError = "";
                                dgRoot.loadPage(0);
                            }
                        }
                        DgBtn {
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
                    DgBtn {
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

                    DgBtn {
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
                            color: Theme.uiWarning
                            font.family: Theme.uiFontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    DgBtn {
                        visible: dgRoot.pendingChanges.length > 0
                        label: dgRoot.fileKind === "sqlite" ? "Rollback" : "Undo"
                        danger: dgRoot.fileKind === "sqlite"
                        onTriggered: {
                            if (dgRoot.fileKind === "sqlite") dgRoot.rollbackPending();
                            else dgRoot.undoPending();
                        }
                    }

                    DgBtn {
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
                        x: -tableHFlick.contentX
                        height: parent.height
                        spacing: 0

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

                                        width: (index < dgRoot.colWidths.length) ? dgRoot.colWidths[index] : 150
                                        height: rowDel.height
                                        color: isEditing
                                               ? Qt.alpha(Theme.uiAccent, 0.16)
                                               : (pendEdit ? Qt.alpha(Theme.uiWarning, Theme.uiIsDark ? 0.18 : 0.14) : "transparent")
                                        border.width: isEditing ? 1 : 0
                                        border.color: Theme.uiAccent
                                        clip: true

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
                                                verticalAlignment: Text.AlignVCenter
                                                text: cellBox.dispNull ? "" : cellBox.dispVal
                                                color: Theme.uiText
                                                selectionColor: Qt.alpha(Theme.uiAccent, 0.35)
                                                font.family: Theme.uiFontMono
                                                font.pixelSize: 11
                                                clip: true
                                                Component.onCompleted: {
                                                    forceActiveFocus();
                                                    selectAll();
                                                }
                                                onAccepted: {
                                                    dgRoot.stageCellEdit(rowDel.index, cellBox.index, text, false);
                                                    dgRoot.editingRowIdx = -1;
                                                    dgRoot.editingColIdx = -1;
                                                }
                                                Keys.onEscapePressed: {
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

                // SQL History Dropdown Overlay
                Rectangle {
                    visible: dgRoot.sqlHistoryOpen && dgRoot.sqlHistory.length > 0
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 10
                    width: Math.min(parent.width - 24, 460)
                    height: Math.min(240, histCol.implicitHeight + 16)
                    radius: Theme.uiRad(10)
                    color: Theme.uiCard
                    border.width: 1
                    border.color: Theme.uiAccent
                    z: 40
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
                                    required property string modelData
                                    width: histCol.width
                                    height: 26
                                    radius: Theme.uiRad(6)
                                    color: hM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.16) : "transparent"
                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8; anchors.rightMargin: 8
                                        verticalAlignment: Text.AlignVCenter
                                        text: modelData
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
                                            dgRoot.runSqlQuery(modelData, 0);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Long-Text & NULL Cell Inspector Popover
                Rectangle {
                    visible: dgRoot.cellPopoverOpen
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 40, 480)
                    height: Math.min(parent.height - 40, 290)
                    radius: Theme.uiRad(12)
                    color: Theme.uiCard
                    border.width: 1
                    border.color: Theme.uiAccent
                    z: 50

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Ячейка: " + dgRoot.popColName + (dgRoot.popReadOnly ? " (RO)" : "")
                                color: Theme.uiAccent
                                font.family: Theme.uiFontMono
                                font.pixelSize: 11
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            DgBtn {
                                visible: !dgRoot.popReadOnly
                                label: dgRoot.popIsNull ? "NULL ✓" : "Set NULL"
                                primary: dgRoot.popIsNull
                                onTriggered: dgRoot.popIsNull = !dgRoot.popIsNull
                            }
                            DgBtn {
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
                                    readOnly: dgRoot.popReadOnly || dgRoot.popIsNull
                                    text: dgRoot.popIsNull ? "NULL" : dgRoot.popValue
                                    onTextChanged: if (!dgRoot.popIsNull) dgRoot.popValue = text
                                    color: dgRoot.popIsNull ? Theme.uiTextDim : Theme.uiText
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 11
                                    wrapMode: TextEdit.Wrap
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Item { Layout.fillWidth: true }
                            DgBtn {
                                label: "Отмена"
                                onTriggered: dgRoot.cellPopoverOpen = false
                            }
                            DgBtn {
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
                    DgBtn {
                        label: "← Пред"
                        enabled: dgRoot.pageOffset > 0 && !dgRoot.loading
                        onTriggered: dgRoot.loadPage(Math.max(0, dgRoot.pageOffset - dgRoot.pageLimit))
                    }
                    Text {
                        readonly property int curPage: Math.floor(dgRoot.pageOffset / dgRoot.pageLimit) + 1
                        readonly property int totalPages: Math.max(1, Math.ceil(dgRoot.totalRows / dgRoot.pageLimit))
                        text: curPage + " / " + totalPages
                        color: Theme.uiText
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                        font.bold: true
                    }
                    DgBtn {
                        label: "След →"
                        enabled: (dgRoot.pageOffset + dgRoot.pageLimit) < dgRoot.totalRows && !dgRoot.loading
                        onTriggered: dgRoot.loadPage(dgRoot.pageOffset + dgRoot.pageLimit)
                    }
                }
            }
        }
    }

    component DgBtn: Rectangle {
        id: btn
        property string label: ""
        property bool primary: false
        property bool danger: false
        property bool mono: false
        signal triggered()

        Layout.preferredHeight: 26
        Layout.preferredWidth: btnTxt.implicitWidth + 16
        radius: Theme.uiRad(6)
        opacity: enabled ? 1.0 : 0.42
        color: primary
               ? (btnM.containsMouse ? Qt.lighter(Theme.uiAccent, 1.08) : Theme.uiAccent)
               : (danger
                  ? (btnM.containsMouse ? Qt.alpha(Theme.uiDanger, 0.25) : Qt.alpha(Theme.uiDanger, 0.12))
                  : (btnM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.16) : Qt.alpha(Theme.uiText, 0.06)))
        border.width: 1
        border.color: primary ? Theme.uiAccent : (danger ? Qt.alpha(Theme.uiDanger, 0.6) : (btnM.containsMouse ? Theme.uiAccent : Theme.uiBorder))

        Text {
            id: btnTxt
            anchors.centerIn: parent
            text: btn.label
            color: btn.primary ? Theme.uiOnAccent : (btn.danger ? Theme.uiDanger : Theme.uiText)
            font.family: btn.mono ? Theme.uiFontMono : Theme.uiFontDisplay
            font.pixelSize: 10
            font.bold: btn.primary
        }
        MouseArea {
            id: btnM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: btn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (btn.enabled) btn.triggered()
        }
    }
}
