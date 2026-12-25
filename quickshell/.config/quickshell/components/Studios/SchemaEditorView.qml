// =========================================================================
// [Studio] SCHEMA EDITOR — Visual SQLite Schema Designer & Migration Engine
// - Create new .db OR visually edit existing SQLite database
// - Draggable Table Cards (PK/FK/NN/UQ/DEFAULT) + Bezier FK wires
// - Drag from column FK port to another table's column to create FOREIGN KEY
// - Inspector: Columns, Composite Indexes, CHECK constraints, Live SQL Diff
// - Safe Apply: auto-backup (~/.cache/devx-studio/db-backups/), transaction,
//   PRAGMA integrity_check, and one-click sync back to DataGrid
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: scRoot
    anchors.fill: parent

    readonly property string dataHelper: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_data_helper"
    readonly property string activePath: StudioRouter.activePath
    readonly property int cardWidth: 256
    readonly property int cardHeaderH: 34
    readonly property int cardRowH: 26

    // --- Schema Model State ---
    // tables: [{ name, origName, x, y, columns:[{name,origName,type,pk,notnull,unique,defaultValue}], foreignKeys:[{fromCol,toTable,toCol,onDelete,onUpdate}], indexes:[{name,unique,columns}], checks:[str] }]
    property var tables: []
    property int selectedTableIdx: -1
    readonly property var selectedTable: (selectedTableIdx >= 0 && selectedTableIdx < tables.length) ? tables[selectedTableIdx] : null
    property int inspectorTab: 0 // 0=Columns, 1=Indexes&CHECK, 2=SQL Migration

    // --- New DB Creation State ---
    property bool createDbMode: false
    property string newDbPath: Quickshell.env("HOME") + "/Documents/new_database.db"

    // --- Live Migration Diff State ---
    property string migrationSql: ""
    property int migrationStmtCount: 0
    property var rebuildTables: []
    property var migrationWarnings: []
    property bool busy: false
    property string statusMsg: ""
    property bool statusIsErr: false
    property string lastBackupPath: ""

    // --- Interactive Drag-to-Connect FK Wire State ---
    property bool draggingFk: false
    property int dragFromTableIdx: -1
    property string dragFromCol: ""
    property real dragStartX: 0
    property real dragStartY: 0
    property real dragCurX: 0
    property real dragCurY: 0

    // --- Pan & Zoom Canvas State ---
    property real panX: 0
    property real panY: 0
    property real zoomLevel: 1.0
    property bool spaceHeld: false

    function fitSchemaCanvas() {
        if (!tables || tables.length === 0 || canvasViewport.width <= 40 || canvasViewport.height <= 40) {
            panX = 0; panY = 0; zoomLevel = 1.0;
            return;
        }
        let minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
        for (let i = 0; i < tables.length; i++) {
            const t = tables[i];
            const h = cardHeaderH + Math.max(1, (t.columns || []).length) * cardRowH + 8;
            minX = Math.min(minX, t.x);
            minY = Math.min(minY, t.y);
            maxX = Math.max(maxX, t.x + cardWidth);
            maxY = Math.max(maxY, t.y + h);
        }
        const pad = 44;
        const bw = Math.max(120, maxX - minX + pad * 2);
        const bh = Math.max(120, maxY - minY + pad * 2);
        const z = Math.max(0.45, Math.min(1.25, Math.min(canvasViewport.width / bw, canvasViewport.height / bh)));
        zoomLevel = z;
        panX = Math.round((canvasViewport.width - (maxX - minX) * z) * 0.5 - minX * z);
        panY = Math.round((canvasViewport.height - (maxY - minY) * z) * 0.5 - minY * z);
    }

    function autoLayoutTables() {
        if (!tables || tables.length === 0) return;
        let copy = JSON.parse(JSON.stringify(tables));
        const n = copy.length;
        const nameToIdx = {};
        for (let i = 0; i < n; i++) nameToIdx[copy[i].name] = i;

        // Compute FK layer depth: referenced parent tables -> left layers, child FK tables -> right layers
        const depth = [];
        for (let i = 0; i < n; i++) depth.push(0);
        for (let iter = 0; iter < n; iter++) {
            let changed = false;
            for (let i = 0; i < n; i++) {
                const fks = copy[i].foreignKeys || [];
                for (let k = 0; k < fks.length; k++) {
                    const pIdx = nameToIdx[fks[k].toTable];
                    if (pIdx !== undefined && pIdx !== i) {
                        const cand = Math.min(n - 1, depth[pIdx] + 1);
                        if (cand > depth[i]) {
                            depth[i] = cand;
                            changed = true;
                        }
                    }
                }
            }
            if (!changed) break;
        }

        // Group tables by layer; if all are layer 0 (no FKs), arrange in balanced grid
        const layers = {};
        let maxLayer = 0;
        for (let i = 0; i < n; i++) {
            const d = depth[i];
            if (d > maxLayer) maxLayer = d;
            if (!layers[d]) layers[d] = [];
            layers[d].push(i);
        }

        const startX = 48;
        const startY = 42;
        const colGap = 76;
        const rowGap = 32;

        if (maxLayer === 0 && n > 3) {
            const colsPerRow = Math.max(2, Math.ceil(Math.sqrt(n)));
            const colY = [];
            for (let c = 0; c < colsPerRow; c++) colY.push(startY);
            for (let i = 0; i < n; i++) {
                const c = i % colsPerRow;
                const h = cardHeaderH + Math.max(1, (copy[i].columns || []).length) * cardRowH + 8;
                copy[i].x = startX + c * (cardWidth + colGap);
                copy[i].y = colY[c];
                colY[c] += h + rowGap;
            }
        } else {
            for (let l = 0; l <= maxLayer; l++) {
                const group = layers[l] || [];
                let curY = startY;
                for (let j = 0; j < group.length; j++) {
                    const idx = group[j];
                    const h = cardHeaderH + Math.max(1, (copy[idx].columns || []).length) * cardRowH + 8;
                    copy[idx].x = startX + l * (cardWidth + colGap);
                    copy[idx].y = curY;
                    curY += h + rowGap;
                }
            }
        }

        tables = copy;
        fkCanvas.requestPaint();
        fitSchemaCanvas();
        showStatus("Авто-раскладка выполнена (" + n + " таблиц)", false);
    }

    // --- Index & CHECK Builder Temp State ---
    property string newIdxName: ""
    property bool newIdxUnique: false
    property var newIdxCols: []
    property string newCheckExpr: ""

    onMigrationStmtCountChanged: {
        StudioRouter.activeDirty = migrationStmtCount > 0;
    }

    onActivePathChanged: {
        if (activePath !== "") {
            createDbMode = false;
            loadSchema();
        } else {
            startNewDbDraft();
        }
    }

    Component.onCompleted: {
        if (activePath !== "") loadSchema();
        else startNewDbDraft();
    }

    Component.onDestruction: {
        diffDebounce.stop();
        statusTimer.stop();
    }

    Timer {
        id: diffDebounce
        interval: 220
        repeat: false
        onTriggered: scRoot.refreshMigrationDiff()
    }

    Timer {
        id: statusTimer
        interval: 4500
        repeat: false
        onTriggered: { scRoot.statusMsg = ""; scRoot.statusIsErr = false; }
    }

    function showStatus(msg, isErr) {
        statusMsg = msg || "";
        statusIsErr = !!isErr;
        if (msg) statusTimer.restart();
    }

    function startNewDbDraft() {
        createDbMode = true;
        tables = [
            {
                name: "users",
                origName: "",
                x: 60,
                y: 50,
                columns: [
                    { name: "id", origName: "", type: "INTEGER", pk: true, notnull: true, unique: false, defaultValue: "" },
                    { name: "username", origName: "", type: "TEXT", pk: false, notnull: true, unique: true, defaultValue: "" },
                    { name: "created_at", origName: "", type: "TEXT", pk: false, notnull: false, unique: false, defaultValue: "CURRENT_TIMESTAMP" }
                ],
                foreignKeys: [],
                indexes: [],
                checks: []
            }
        ];
        selectedTableIdx = 0;
        newIdxCols = [];
        fkCanvas.requestPaint();
        diffDebounce.restart();
    }

    function mutateTables(fn) {
        let copy = JSON.parse(JSON.stringify(tables || []));
        fn(copy);
        tables = copy;
        if (selectedTableIdx >= tables.length) selectedTableIdx = tables.length - 1;
        fkCanvas.requestPaint();
        diffDebounce.restart();
    }

    function addNewTable() {
        let baseIdx = tables.length + 1;
        let name = "table_" + baseIdx;
        let slotX = 60 + ((tables.length % 3) * 290);
        let slotY = 50 + (Math.floor(tables.length / 3) * 250);
        mutateTables((arr) => {
            arr.push({
                name: name,
                origName: "",
                x: slotX,
                y: slotY,
                columns: [
                    { name: "id", origName: "", type: "INTEGER", pk: true, notnull: true, unique: false, defaultValue: "" },
                    { name: "name", origName: "", type: "TEXT", pk: false, notnull: true, unique: false, defaultValue: "" }
                ],
                foreignKeys: [],
                indexes: [],
                checks: []
            });
        });
        selectedTableIdx = tables.length - 1;
    }

    function deleteSelectedTable() {
        if (selectedTableIdx < 0 || selectedTableIdx >= tables.length) return;
        let idx = selectedTableIdx;
        mutateTables((arr) => {
            let removedName = arr[idx].name;
            arr.splice(idx, 1);
            // Clean dangling FKs pointing to deleted table
            for (let i = 0; i < arr.length; i++) {
                arr[i].foreignKeys = (arr[i].foreignKeys || []).filter(f => f.toTable !== removedName);
            }
        });
    }

    function addColumnToSelected() {
        if (selectedTableIdx < 0) return;
        let idx = selectedTableIdx;
        mutateTables((arr) => {
            let cols = arr[idx].columns || [];
            cols.push({
                name: "col_" + (cols.length + 1),
                origName: "",
                type: "TEXT",
                pk: false,
                notnull: false,
                unique: false,
                defaultValue: ""
            });
            arr[idx].columns = cols;
        });
    }

    function removeColumnFromSelected(cIdx) {
        if (selectedTableIdx < 0) return;
        let idx = selectedTableIdx;
        mutateTables((arr) => {
            let cols = arr[idx].columns || [];
            if (cIdx < 0 || cIdx >= cols.length) return;
            let removedCol = cols[cIdx].name;
            cols.splice(cIdx, 1);
            arr[idx].foreignKeys = (arr[idx].foreignKeys || []).filter(f => f.fromCol !== removedCol);
        });
    }

    function cycleColType(cIdx) {
        const types = ["INTEGER", "TEXT", "REAL", "BLOB", "NUMERIC"];
        if (selectedTableIdx < 0) return;
        let idx = selectedTableIdx;
        mutateTables((arr) => {
            let cur = String(arr[idx].columns[cIdx].type || "TEXT").toUpperCase();
            let pos = types.indexOf(cur);
            arr[idx].columns[cIdx].type = types[(pos + 1) % types.length];
        });
    }

    function toggleColFlag(cIdx, field) {
        if (selectedTableIdx < 0) return;
        let idx = selectedTableIdx;
        mutateTables((arr) => {
            arr[idx].columns[cIdx][field] = !arr[idx].columns[cIdx][field];
        });
    }

    function updateColField(cIdx, field, val, explicitTableIdx) {
        let idx = (explicitTableIdx !== undefined && explicitTableIdx >= 0) ? explicitTableIdx : selectedTableIdx;
        if (idx < 0 || idx >= tables.length) return;
        let cols = tables[idx].columns || [];
        if (cIdx < 0 || cIdx >= cols.length) return;
        mutateTables((arr) => {
            if (arr[idx] && arr[idx].columns && arr[idx].columns[cIdx])
                arr[idx].columns[cIdx][field] = val;
        });
    }

    function cycleFkOnDelete(fkIdx) {
        const rules = ["NO ACTION", "CASCADE", "SET NULL", "RESTRICT"];
        if (selectedTableIdx < 0) return;
        let idx = selectedTableIdx;
        mutateTables((arr) => {
            let cur = String(arr[idx].foreignKeys[fkIdx].onDelete || "NO ACTION").toUpperCase();
            let pos = rules.indexOf(cur);
            arr[idx].foreignKeys[fkIdx].onDelete = rules[(pos + 1) % rules.length];
        });
    }

    function removeFk(fkIdx) {
        if (selectedTableIdx < 0) return;
        let idx = selectedTableIdx;
        mutateTables((arr) => {
            arr[idx].foreignKeys.splice(fkIdx, 1);
        });
    }

    function isColFk(tblObj, colName) {
        let fks = tblObj ? (tblObj.foreignKeys || []) : [];
        for (let i = 0; i < fks.length; i++) if (fks[i].fromCol === colName) return true;
        return false;
    }

    function findColPortPos(tableIdx, colName, rightSide) {
        if (tableIdx < 0 || tableIdx >= tables.length) return null;
        let t = tables[tableIdx];
        let cols = t.columns || [];
        let rowIdx = -1;
        for (let i = 0; i < cols.length; i++) {
            if (cols[i].name === colName) { rowIdx = i; break; }
        }
        if (rowIdx < 0) rowIdx = 0;
        let px = rightSide ? (t.x + cardWidth) : t.x;
        let py = t.y + cardHeaderH + rowIdx * cardRowH + cardRowH * 0.5;
        return { x: px, y: py };
    }

    function completeFkDrop(canvasX, canvasY) {
        if (!draggingFk) return;
        let srcIdx = dragFromTableIdx;
        let srcCol = dragFromCol;
        draggingFk = false;
        dragFromTableIdx = -1;
        dragFromCol = "";

        // Hit-test target table card & column row
        for (let ti = 0; ti < tables.length; ti++) {
            if (ti === srcIdx) continue;
            let t = tables[ti];
            let cardH = cardHeaderH + Math.max(1, (t.columns || []).length) * cardRowH + 8;
            if (canvasX >= t.x - 16 && canvasX <= t.x + cardWidth + 16 && canvasY >= t.y && canvasY <= t.y + cardH) {
                let cols = t.columns || [];
                if (cols.length === 0) break;
                let relRow = Math.floor((canvasY - (t.y + cardHeaderH)) / cardRowH);
                let colIdx = Math.max(0, Math.min(cols.length - 1, relRow));
                let targetCol = cols[colIdx].name;
                mutateTables((arr) => {
                    let fks = arr[srcIdx].foreignKeys || [];
                    // Avoid duplicate FK on same column->target
                    for (let k = 0; k < fks.length; k++) {
                        if (fks[k].fromCol === srcCol && fks[k].toTable === t.name && fks[k].toCol === targetCol) return;
                    }
                    fks.push({
                        fromCol: srcCol,
                        toTable: t.name,
                        toCol: targetCol,
                        onDelete: "CASCADE",
                        onUpdate: "NO ACTION"
                    });
                    arr[srcIdx].foreignKeys = fks;
                });
                selectedTableIdx = srcIdx;
                showStatus("Связь FK: " + tables[srcIdx].name + "." + srcCol + " → " + t.name + "." + targetCol, false);
                break;
            }
        }
        fkCanvas.requestPaint();
    }

    // --- Backend Commands ---
    function loadSchema() {
        if (!activePath) return;
        busy = true;
        readProc.command = [dataHelper, "--schema-read", activePath];
        readProc.running = false;
        readProc.running = true;
    }

    function refreshMigrationDiff() {
        let targetDb = createDbMode ? "" : activePath;
        diffProc.pendingPayload = JSON.stringify({ tables: tables });
        diffProc.command = [dataHelper, "--schema-diff-stdin", targetDb];
        diffProc.running = false;
        diffProc.stdinEnabled = true;
        diffProc.running = true;
    }

    function applyMigrationOrCreate() {
        let targetPath = createDbMode ? newDbPath.trim() : activePath;
        if (!targetPath) {
            showStatus("Укажите путь к файлу .db", true);
            return;
        }
        busy = true;
        let flag = createDbMode ? "--create-db-stdin" : "--schema-apply-stdin";
        applyProc.pendingPayload = JSON.stringify({ tables: tables });
        applyProc.command = [dataHelper, flag, targetPath];
        applyProc.running = false;
        applyProc.stdinEnabled = true;
        applyProc.running = true;
    }

    Connections {
        target: StudioRouter
        function onSaveActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "SchemaEditor") scRoot.applyMigrationOrCreate();
        }
        function onStudioActionRequested(actionId) {
            if (StudioRouter.activeStudioId !== "SchemaEditor") return;
            if (actionId === "auto_layout") scRoot.autoLayoutTables();
            else if (actionId === "fit") scRoot.fitSchemaCanvas();
        }
    }

    Keys.onPressed: (ev) => {
        if (ev.key === Qt.Key_Space && !ev.isAutoRepeat) scRoot.spaceHeld = true;
    }
    Keys.onReleased: (ev) => {
        if (ev.key === Qt.Key_Space && !ev.isAutoRepeat) scRoot.spaceHeld = false;
    }

    Process {
        id: readProc
        stdout: StdioCollector {
            onStreamFinished: {
                scRoot.busy = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        scRoot.showStatus(res.error || "Ошибка чтения схемы", true);
                        return;
                    }
                    scRoot.tables = res.tables || [];
                    scRoot.selectedTableIdx = scRoot.tables.length > 0 ? 0 : -1;
                    scRoot.newIdxCols = [];
                    fkCanvas.requestPaint();
                    scRoot.refreshMigrationDiff();
                } catch (e) {
                    scRoot.showStatus("Ошибка разбора схемы БД", true);
                }
            }
        }
    }

    Process {
        id: diffProc
        property string pendingPayload: ""
        stdinEnabled: true
        onStarted: {
            write(pendingPayload);
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) {
                        scRoot.migrationSql = res.sql || "";
                        scRoot.migrationStmtCount = (res.statements || []).filter(s => !s.startsWith("--")).length;
                        scRoot.rebuildTables = res.needsRebuildTables || [];
                        scRoot.migrationWarnings = res.warnings || [];
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: applyProc
        property string pendingPayload: ""
        stdinEnabled: true
        onStarted: {
            write(pendingPayload);
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                scRoot.busy = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        scRoot.showStatus("Миграция отклонена: " + (res.error || ""), true);
                        return;
                    }
                    scRoot.lastBackupPath = res.backupPath || "";
                    if (scRoot.createDbMode && res.path) {
                        scRoot.createDbMode = false;
                        StudioRouter.activePath = res.path;
                        StudioRouter.recordRecent("SchemaEditor", res.path);
                        StudioRouter.recordRecent("DataGrid", res.path);
                        scRoot.showStatus("Создана БД (" + res.integrity + "): " + StudioRouter.shortenPath(res.path), false);
                    } else {
                        let bInfo = res.backupPath ? (" · Бэкап: " + StudioRouter.baseName(res.backupPath)) : "";
                        scRoot.showStatus("Миграция применена (" + (res.appliedCount || 0) + " команд, integrity: " + (res.integrity || "ok") + ")" + bInfo, false);
                    }
                    scRoot.loadSchema();
                } catch (e) {
                    scRoot.showStatus("Ошибка обработки ответа миграции", true);
                }
            }
        }
    }

    // =========================================================================
    // MAIN UI LAYOUT (Top Action Strip + Visual Canvas + Right Inspector)
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Top Schema Toolbar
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

                StudioButton_UX {
                    label: "+ Таблица"
                    primary: true
                    onTriggered: scRoot.addNewTable()
                }
                StudioButton_UX {
                    label: "+ Новая .db"
                    onTriggered: scRoot.startNewDbDraft()
                }

                // New DB path input (shown in createDbMode)
                Rectangle {
                    visible: scRoot.createDbMode
                    Layout.preferredWidth: 260
                    Layout.preferredHeight: 28
                    radius: Theme.uiRad(6)
                    color: Qt.alpha(Theme.uiBg, 0.78)
                    border.width: 1
                    border.color: newDbIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                    TextInput {
                        id: newDbIn
                        anchors.fill: parent
                        anchors.leftMargin: 8; anchors.rightMargin: 8
                        verticalAlignment: Text.AlignVCenter
                        text: scRoot.newDbPath
                        onTextEdited: scRoot.newDbPath = text
                        color: Theme.uiText
                        font.family: Theme.uiFontMono
                        font.pixelSize: 10
                        selectByMouse: true
                        clip: true
                    }
                }

                Text {
                    visible: !scRoot.createDbMode
                    text: "Тяните точку ● справа от колонки на другую таблицу для создания FOREIGN KEY"
                    color: Theme.uiTextDim
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Item { visible: scRoot.createDbMode; Layout.fillWidth: true }

                StudioButton_UX {
                    label: "Авто-раскладка"
                    compact: true
                    onTriggered: scRoot.autoLayoutTables()
                }
                StudioButton_UX {
                    label: Math.round(scRoot.zoomLevel * 100) + "%"
                    mono: true
                    compact: true
                    onTriggered: scRoot.fitSchemaCanvas()
                }

                StudioButton_UX {
                    visible: !scRoot.createDbMode && scRoot.activePath !== ""
                    label: "Данные (DataGrid)"
                    onTriggered: StudioRouter.switchPeerStudio("DataGrid")
                }

                StudioButton_UX {
                    label: scRoot.createDbMode
                           ? "Создать .db"
                           : ("Применить (" + scRoot.migrationStmtCount + ")")
                    primary: scRoot.createDbMode || scRoot.migrationStmtCount > 0
                    enabled: !scRoot.busy && (scRoot.createDbMode || scRoot.migrationStmtCount > 0)
                    onTriggered: scRoot.applyMigrationOrCreate()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // --- VISUAL CANVAS WORKSPACE (Pan + Zoom like LogicEditor) ---
            Rectangle {
                id: canvasViewport
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Theme.uiBg
                clip: true

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.MiddleButton | Qt.LeftButton
                    cursorShape: panning ? Qt.ClosedHandCursor : (scRoot.spaceHeld ? Qt.OpenHandCursor : Qt.ArrowCursor)
                    property real lastX: 0
                    property real lastY: 0
                    property bool panning: false
                    onPressed: (mouse) => {
                        scRoot.forceActiveFocus();
                        if (mouse.button === Qt.MiddleButton || scRoot.spaceHeld) {
                            panning = true;
                            lastX = mouse.x;
                            lastY = mouse.y;
                        }
                    }
                    onPositionChanged: (mouse) => {
                        if (!panning) return;
                        scRoot.panX += (mouse.x - lastX);
                        scRoot.panY += (mouse.y - lastY);
                        lastX = mouse.x;
                        lastY = mouse.y;
                    }
                    onReleased: panning = false
                    onWheel: (wheel) => {
                        const fac = wheel.angleDelta.y > 0 ? 1.12 : 0.89;
                        const oldZ = scRoot.zoomLevel;
                        const newZ = Math.max(0.4, Math.min(2.0, oldZ * fac));
                        // Zoom around cursor position
                        const wx = (wheel.x - scRoot.panX) / oldZ;
                        const wy = (wheel.y - scRoot.panY) / oldZ;
                        scRoot.zoomLevel = newZ;
                        scRoot.panX = wheel.x - wx * newZ;
                        scRoot.panY = wheel.y - wy * newZ;
                        wheel.accepted = true;
                    }
                }

                Item {
                    id: world
                    x: scRoot.panX
                    y: scRoot.panY
                    width: 2600
                    height: 1800
                    scale: scRoot.zoomLevel
                    transformOrigin: Item.TopLeft

                        // Static architectural dot grid (GPU cached, repainted only on theme change)
                        Canvas {
                            id: gridBgCanvas
                            anchors.fill: parent
                            z: 0
                            renderStrategy: Canvas.Cooperative
                            layer.enabled: true
                            onPaint: {
                                let ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.fillStyle = Theme.uiIsDark ? "rgba(255,255,255,0.06)" : "rgba(0,0,0,0.08)";
                                for (let gx = 20; gx < width; gx += 28) {
                                    for (let gy = 20; gy < height; gy += 28) {
                                        ctx.fillRect(gx, gy, 1.5, 1.5);
                                    }
                                }
                            }
                            Connections {
                                target: Theme
                                function onUiIsDarkChanged() { gridBgCanvas.requestPaint(); }
                            }
                        }

                        // Dynamic Bezier FK wires layer (no grid loop on drag!)
                        Canvas {
                            id: fkCanvas
                            anchors.fill: parent
                            z: 1
                            renderStrategy: Canvas.Cooperative
                            onPaint: {
                                let ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);

                                // Build table lookup
                                let tIdxByName = {};
                                for (let i = 0; i < scRoot.tables.length; i++) {
                                    tIdxByName[scRoot.tables[i].name] = i;
                                }

                                // Cache colors outside loop
                                let ac = Theme.uiAccent;
                                let strokeCol = Qt.rgba(ac.r, ac.g, ac.b, 0.85).toString();
                                let dotCol = Qt.rgba(ac.r, ac.g, ac.b, 1.0).toString();
                                let badgeTextCol = Qt.rgba(ac.r, ac.g, ac.b, 0.95).toString();
                                let badgeBgCol = Theme.uiIsDark ? "rgba(16,18,24,0.9)" : "rgba(255,255,255,0.92)";

                                // Draw existing Foreign Key Bezier curves
                                for (let ti = 0; ti < scRoot.tables.length; ti++) {
                                    let t = scRoot.tables[ti];
                                    let fks = t.foreignKeys || [];
                                    for (let fi = 0; fi < fks.length; fi++) {
                                        let fk = fks[fi];
                                        let tgtIdx = tIdxByName[fk.toTable];
                                        if (tgtIdx === undefined) continue;
                                        let tgtT = scRoot.tables[tgtIdx];
                                        let fromRight = (tgtT.x >= t.x);
                                        let p1 = scRoot.findColPortPos(ti, fk.fromCol, fromRight);
                                        let p2 = scRoot.findColPortPos(tgtIdx, fk.toCol, !fromRight);
                                        if (!p1 || !p2) continue;

                                        let dx = Math.max(52, Math.abs(p2.x - p1.x) * 0.45);
                                        let c1x = p1.x + (fromRight ? dx : -dx);
                                        let c2x = p2.x + (fromRight ? -dx : dx);

                                        ctx.strokeStyle = strokeCol;
                                        ctx.lineWidth = 2;
                                        ctx.beginPath();
                                        ctx.moveTo(p1.x, p1.y);
                                        ctx.bezierCurveTo(c1x, p1.y, c2x, p2.y, p2.x, p2.y);
                                        ctx.stroke();

                                        // End dot + arrowhead
                                        ctx.fillStyle = dotCol;
                                        ctx.beginPath();
                                        ctx.arc(p2.x, p2.y, 4, 0, Math.PI * 2);
                                        ctx.fill();

                                        // ON DELETE badge at Bezier midpoint
                                        if (fk.onDelete && fk.onDelete !== "NO ACTION") {
                                            let mx = 0.125 * p1.x + 0.375 * c1x + 0.375 * c2x + 0.125 * p2.x;
                                            let my = 0.125 * p1.y + 0.375 * p1.y + 0.375 * p2.y + 0.125 * p2.y;
                                            ctx.fillStyle = badgeBgCol;
                                            ctx.fillRect(mx - 30, my - 9, 60, 16);
                                            ctx.fillStyle = badgeTextCol;
                                            ctx.font = "bold 9px monospace";
                                            ctx.textAlign = "center";
                                            ctx.fillText(fk.onDelete, mx, my + 2);
                                        }
                                    }
                                }

                                // Live drag-to-connect dashed wire
                                if (scRoot.draggingFk) {
                                    let sx = scRoot.dragStartX;
                                    let sy = scRoot.dragStartY;
                                    let ex = scRoot.dragCurX;
                                    let ey = scRoot.dragCurY;
                                    let ddx = Math.max(48, Math.abs(ex - sx) * 0.45);
                                    ctx.strokeStyle = badgeTextCol;
                                    ctx.lineWidth = 2;
                                    ctx.setLineDash([6, 4]);
                                    ctx.beginPath();
                                    ctx.moveTo(sx, sy);
                                    ctx.bezierCurveTo(sx + ddx, sy, ex - ddx, ey, ex, ey);
                                    ctx.stroke();
                                    ctx.setLineDash([]);
                                }
                            }
                            Connections {
                                target: Theme
                                function onUiAccentChanged() { fkCanvas.requestPaint(); }
                                function onUiIsDarkChanged() { fkCanvas.requestPaint(); }
                            }
                        }

                        // Draggable Table Cards
                        Repeater {
                            model: scRoot.tables
                            delegate: Rectangle {
                                id: tblCard
                                required property var modelData
                                required property int index
                                readonly property bool isSel: index === scRoot.selectedTableIdx

                                x: modelData.x
                                y: modelData.y
                                width: scRoot.cardWidth
                                height: scRoot.cardHeaderH + Math.max(1, (modelData.columns || []).length) * scRoot.cardRowH + 8
                                z: isSel ? 20 : 10
                                radius: Theme.uiRad(10)
                                color: Qt.alpha(Theme.uiCard, 0.95)
                                border.width: isSel ? 2 : 1
                                border.color: isSel ? Theme.uiAccent : Theme.uiBorder

                                // Header (drag handle)
                                Rectangle {
                                    id: cardHdr
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: scRoot.cardHeaderH
                                    radius: Theme.uiRad(10)
                                    color: tblCard.isSel ? Qt.alpha(Theme.uiAccent, 0.22) : Qt.alpha(Theme.uiText, 0.06)

                                    Rectangle {
                                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                        height: 1; color: Theme.uiBorder
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 6
                                        Text {
                                            text: "\uf0ce"
                                            color: Theme.uiAccent
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 11
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: tblCard.modelData.name || "table"
                                            color: Theme.uiText
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 12
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: String((tblCard.modelData.columns || []).length) + "c"
                                            color: Theme.uiTextDim
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 9
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        property real pressOffX: 0
                                        property real pressOffY: 0
                                        onPressed: (mouse) => {
                                            scRoot.selectedTableIdx = tblCard.index;
                                            let pt = mapToItem(world, mouse.x, mouse.y);
                                            pressOffX = pt.x - tblCard.x;
                                            pressOffY = pt.y - tblCard.y;
                                        }
                                        onPositionChanged: (mouse) => {
                                            if (!pressed) return;
                                            let pt = mapToItem(world, mouse.x, mouse.y);
                                            let nx = Math.max(12, Math.min(world.width - tblCard.width - 12, Math.round(pt.x - pressOffX)));
                                            let ny = Math.max(12, Math.min(world.height - tblCard.height - 12, Math.round(pt.y - pressOffY)));
                                            tblCard.x = nx;
                                            tblCard.y = ny;
                                            scRoot.tables[tblCard.index].x = nx;
                                            scRoot.tables[tblCard.index].y = ny;
                                            fkCanvas.requestPaint();
                                        }
                                    }
                                }

                                // Column Rows
                                Column {
                                    anchors.top: cardHdr.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.topMargin: 4
                                    spacing: 0

                                    Repeater {
                                        model: tblCard.modelData.columns || []
                                        delegate: Item {
                                            id: colRow
                                            required property var modelData
                                            required property int index
                                            readonly property bool isFk: scRoot.isColFk(tblCard.modelData, modelData.name)

                                            width: tblCard.width
                                            height: scRoot.cardRowH

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 18
                                                spacing: 5

                                                // Compact badges: PK / FK / NN / UQ
                                                Text {
                                                    visible: !!colRow.modelData.pk
                                                    text: "PK"
                                                    color: Theme.uiWarning
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                                Text {
                                                    visible: colRow.isFk
                                                    text: "FK"
                                                    color: Theme.uiAccent
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: colRow.modelData.name || ""
                                                    color: Theme.uiText
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 11
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    visible: !!colRow.modelData.notnull
                                                    text: "NN"
                                                    color: Theme.uiDanger
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 8
                                                    font.bold: true
                                                }
                                                Text {
                                                    visible: !!colRow.modelData.unique
                                                    text: "UQ"
                                                    color: Theme.uiSuccess
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 8
                                                    font.bold: true
                                                }
                                                Text {
                                                    text: (colRow.modelData.type || "TEXT").slice(0, 4)
                                                    color: Theme.uiTextDim
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 9
                                                }
                                            }

                                            // Click row to select table
                                            MouseArea {
                                                anchors.fill: parent
                                                anchors.rightMargin: 18
                                                onClicked: scRoot.selectedTableIdx = tblCard.index
                                            }

                                            // Right-edge Interactive FK Connector Port Dot
                                            Rectangle {
                                                id: fkPort
                                                anchors.right: parent.right
                                                anchors.rightMargin: -5
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 10
                                                height: 10
                                                radius: 5
                                                color: (fkPortM.containsMouse || colRow.isFk) ? Theme.uiAccent : Theme.uiCard
                                                border.width: 1.5
                                                border.color: Theme.uiAccent
                                                z: 5

                                                MouseArea {
                                                    id: fkPortM
                                                    anchors.fill: parent
                                                    anchors.margins: -4
                                                    hoverEnabled: true
                                                    cursorShape: Qt.CrossCursor
                                                    onPressed: (mouse) => {
                                                        let p = scRoot.findColPortPos(tblCard.index, colRow.modelData.name, true);
                                                        scRoot.draggingFk = true;
                                                        scRoot.dragFromTableIdx = tblCard.index;
                                                        scRoot.dragFromCol = colRow.modelData.name;
                                                        scRoot.dragStartX = p ? p.x : (tblCard.x + scRoot.cardWidth);
                                                        scRoot.dragStartY = p ? p.y : (tblCard.y + scRoot.cardHeaderH);
                                                        scRoot.dragCurX = scRoot.dragStartX;
                                                        scRoot.dragCurY = scRoot.dragStartY;
                                                        fkCanvas.requestPaint();
                                                    }
                                                    onPositionChanged: (mouse) => {
                                                        if (!pressed) return;
                                                        let pt = mapToItem(world, mouse.x, mouse.y);
                                                        scRoot.dragCurX = pt.x;
                                                        scRoot.dragCurY = pt.y;
                                                        fkCanvas.requestPaint();
                                                    }
                                                    onReleased: (mouse) => {
                                                        let pt = mapToItem(world, mouse.x, mouse.y);
                                                        scRoot.completeFkDrop(pt.x, pt.y);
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

            // --- RIGHT INSPECTOR PANEL (Columns | Indexes & CHECK | Live SQL Migration) ---
            Rectangle {
                Layout.preferredWidth: 356
                Layout.fillHeight: true
                color: Qt.alpha(Theme.uiCard, 0.85)

                Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: Theme.uiBorder }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    // Inspector Tabs (iOS spring pill segmented bar)
                    StudioSegmentedBar_UX {
                        Layout.fillWidth: true
                        items: [
                            { value: "0", label: "Колонки" },
                            { value: "1", label: "Индексы" },
                            { value: "2", label: "SQL (" + scRoot.migrationStmtCount + ")" }
                        ]
                        currentValue: String(scRoot.inspectorTab)
                        onSelected: (v) => { scRoot.inspectorTab = parseInt(v, 10) || 0; }
                    }

                    // TAB 0: Columns & Foreign Keys Inspector (Lazy Loader)
                    Loader {
                        active: scRoot.inspectorTab === 0 && scRoot.selectedTable !== null
                        visible: active
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        sourceComponent: Flickable {
                            contentHeight: colInspCol.implicitHeight + 16
                            clip: true

                            ColumnLayout {
                                id: colInspCol
                                width: parent.width
                                spacing: 8

                                // Table Name & Delete
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 28
                                        radius: Theme.uiRad(6)
                                        color: Qt.alpha(Theme.uiBg, 0.78)
                                        border.width: 1
                                        border.color: tblNameIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                                        TextInput {
                                            id: tblNameIn
                                            anchors.fill: parent
                                            anchors.leftMargin: 8; anchors.rightMargin: 8
                                            verticalAlignment: Text.AlignVCenter
                                            text: scRoot.selectedTable ? scRoot.selectedTable.name : ""
                                            color: Theme.uiText
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            selectByMouse: true
                                            clip: true
                                            property int boundTableIdx: -1
                                            onActiveFocusChanged: {
                                                if (activeFocus) boundTableIdx = scRoot.selectedTableIdx;
                                            }
                                            onEditingFinished: {
                                                let nv = text.trim();
                                                let idx = boundTableIdx >= 0 ? boundTableIdx : scRoot.selectedTableIdx;
                                                if (nv && idx >= 0 && idx < scRoot.tables.length && nv !== scRoot.tables[idx].name) {
                                                    let oldName = scRoot.tables[idx].name;
                                                    scRoot.mutateTables((arr) => {
                                                        arr[idx].name = nv;
                                                        for (let i = 0; i < arr.length; i++) {
                                                            for (let j = 0; j < (arr[i].foreignKeys || []).length; j++) {
                                                                if (arr[i].foreignKeys[j].toTable === oldName) arr[i].foreignKeys[j].toTable = nv;
                                                            }
                                                        }
                                                    });
                                                }
                                            }
                                        }
                                    }
                                    StudioButton_UX { label: "+ Кол."; primary: true; onTriggered: scRoot.addColumnToSelected() }
                                    StudioButton_UX { label: "\uf1f8"; danger: true; mono: true; onTriggered: scRoot.deleteSelectedTable() }
                                }

                                // Columns List
                                Repeater {
                                    model: scRoot.selectedTable ? scRoot.selectedTable.columns : []
                                    delegate: Rectangle {
                                        id: cCard
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 64
                                        radius: Theme.uiRad(8)
                                        color: Qt.alpha(Theme.uiBg, 0.52)
                                        border.width: 1
                                        border.color: Theme.uiBorder

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 4

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 4
                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 22
                                                    radius: Theme.uiRad(4)
                                                    color: Qt.alpha(Theme.uiCard, 0.9)
                                                    border.width: 1; border.color: Theme.uiBorder
                                                    TextInput {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 6; anchors.rightMargin: 6
                                                        verticalAlignment: Text.AlignVCenter
                                                        text: cCard.modelData.name || ""
                                                        color: Theme.uiText
                                                        font.family: Theme.uiFontMono
                                                        font.pixelSize: 10
                                                        selectByMouse: true
                                                        clip: true
                                                        property int boundTableIdx: -1
                                                        onActiveFocusChanged: {
                                                            if (activeFocus) boundTableIdx = scRoot.selectedTableIdx;
                                                        }
                                                        onEditingFinished: {
                                                            let nv = text.trim();
                                                            if (nv && nv !== cCard.modelData.name) scRoot.updateColField(cCard.index, "name", nv, boundTableIdx);
                                                        }
                                                    }
                                                }
                                                StudioButton_UX {
                                                    label: cCard.modelData.type || "TEXT"
                                                    mono: true
                                                    onTriggered: scRoot.cycleColType(cCard.index)
                                                }
                                                StudioButton_UX {
                                                    label: "×"
                                                    danger: true
                                                    onTriggered: scRoot.removeColumnFromSelected(cCard.index)
                                                }
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 4
                                                StudioButton_UX { label: "PK"; primary: !!cCard.modelData.pk; onTriggered: scRoot.toggleColFlag(cCard.index, "pk") }
                                                StudioButton_UX { label: "NN"; primary: !!cCard.modelData.notnull; onTriggered: scRoot.toggleColFlag(cCard.index, "notnull") }
                                                StudioButton_UX { label: "UQ"; primary: !!cCard.modelData.unique; onTriggered: scRoot.toggleColFlag(cCard.index, "unique") }
                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 22
                                                    radius: Theme.uiRad(4)
                                                    color: Qt.alpha(Theme.uiCard, 0.9)
                                                    border.width: 1; border.color: Theme.uiBorder
                                                    TextInput {
                                                        id: defIn
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 6; anchors.rightMargin: 6
                                                        verticalAlignment: Text.AlignVCenter
                                                        text: cCard.modelData.defaultValue || ""
                                                        color: Theme.uiText
                                                        font.family: Theme.uiFontMono
                                                        font.pixelSize: 9
                                                        selectByMouse: true
                                                        clip: true
                                                        property int boundTableIdx: -1
                                                        onActiveFocusChanged: {
                                                            if (activeFocus) boundTableIdx = scRoot.selectedTableIdx;
                                                        }
                                                        onEditingFinished: scRoot.updateColField(cCard.index, "defaultValue", text.trim(), boundTableIdx)
                                                        Text {
                                                            visible: defIn.text === ""
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            text: "DEFAULT..."
                                                            color: Theme.uiTextDim
                                                            opacity: 0.55
                                                            font.family: Theme.uiFontMono
                                                            font.pixelSize: 9
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Foreign Keys of Selected Table
                                Text {
                                    visible: scRoot.selectedTable && (scRoot.selectedTable.foreignKeys || []).length > 0
                                    text: "FOREIGN KEYS"
                                    color: Theme.uiAccent
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                Repeater {
                                    model: scRoot.selectedTable ? scRoot.selectedTable.foreignKeys : []
                                    delegate: Rectangle {
                                        id: fkRow
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 30
                                        radius: Theme.uiRad(6)
                                        color: Qt.alpha(Theme.uiAccent, 0.10)
                                        border.width: 1
                                        border.color: Qt.alpha(Theme.uiAccent, 0.45)

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8; anchors.rightMargin: 6
                                            spacing: 4
                                            Text {
                                                Layout.fillWidth: true
                                                text: fkRow.modelData.fromCol + " → " + fkRow.modelData.toTable + "." + fkRow.modelData.toCol
                                                color: Theme.uiText
                                                font.family: Theme.uiFontMono
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }
                                            StudioButton_UX {
                                                label: fkRow.modelData.onDelete || "NO ACTION"
                                                mono: true
                                                onTriggered: scRoot.cycleFkOnDelete(fkRow.index)
                                            }
                                            StudioButton_UX {
                                                label: "×"
                                                danger: true
                                                onTriggered: scRoot.removeFk(fkRow.index)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // TAB 1: Composite Indexes & CHECK Constraints (Lazy Loader)
                    Loader {
                        active: scRoot.inspectorTab === 1 && scRoot.selectedTable !== null
                        visible: active
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        sourceComponent: Flickable {
                            contentHeight: idxCol.implicitHeight + 16
                            clip: true

                            ColumnLayout {
                                id: idxCol
                                width: parent.width
                                spacing: 8

                                Text {
                                    text: "СОСТАВНЫЕ ИНДЕКСЫ"
                                    color: Theme.uiAccent
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 26
                                        radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiBg, 0.78)
                                        border.width: 1; border.color: Theme.uiBorder
                                        TextInput {
                                            id: idxNameField
                                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                            verticalAlignment: Text.AlignVCenter
                                            text: scRoot.newIdxName
                                            onTextEdited: scRoot.newIdxName = text
                                            color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                            selectByMouse: true; clip: true
                                            Text { visible: idxNameField.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "idx_table_cols"; color: Theme.uiTextDim; opacity: 0.55; font.family: Theme.uiFontMono; font.pixelSize: 10 }
                                        }
                                    }
                                    StudioButton_UX { label: "UQ"; primary: scRoot.newIdxUnique; onTriggered: scRoot.newIdxUnique = !scRoot.newIdxUnique }
                                    StudioButton_UX {
                                        label: "+ Индекс"
                                        primary: true
                                        onTriggered: {
                                            if (!scRoot.selectedTable || scRoot.newIdxCols.length === 0) return;
                                            let nm = scRoot.newIdxName.trim() || ("idx_" + scRoot.selectedTable.name + "_" + scRoot.newIdxCols.join("_"));
                                            let colsCopy = scRoot.newIdxCols.slice();
                                            let isU = scRoot.newIdxUnique;
                                            let idx = scRoot.selectedTableIdx;
                                            scRoot.mutateTables((arr) => {
                                                let lst = arr[idx].indexes || [];
                                                lst.push({ name: nm, unique: isU, columns: colsCopy });
                                                arr[idx].indexes = lst;
                                            });
                                            scRoot.newIdxName = "";
                                            scRoot.newIdxCols = [];
                                        }
                                    }
                                }

                                // Clickable column chips for composite index
                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Repeater {
                                        model: scRoot.selectedTable ? scRoot.selectedTable.columns : []
                                        delegate: Rectangle {
                                            id: chip
                                            required property var modelData
                                            readonly property bool picked: scRoot.newIdxCols.indexOf(modelData.name) !== -1
                                            height: 22
                                            width: chipTxt.implicitWidth + 12
                                            radius: Theme.uiRad(5)
                                            color: picked ? Theme.uiAccent : Qt.alpha(Theme.uiBg, 0.55)
                                            border.width: 1; border.color: picked ? Theme.uiAccent : Theme.uiBorder
                                            Text {
                                                id: chipTxt
                                                anchors.centerIn: parent
                                                text: chip.modelData.name
                                                color: chip.picked ? Theme.uiOnAccent : Theme.uiText
                                                font.family: Theme.uiFontMono; font.pixelSize: 9
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    let arr = scRoot.newIdxCols.slice();
                                                    let pos = arr.indexOf(chip.modelData.name);
                                                    if (pos === -1) arr.push(chip.modelData.name);
                                                    else arr.splice(pos, 1);
                                                    scRoot.newIdxCols = arr;
                                                }
                                            }
                                        }
                                    }
                                }

                                Repeater {
                                    model: scRoot.selectedTable ? scRoot.selectedTable.indexes : []
                                    delegate: Rectangle {
                                        id: ixRow
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true; Layout.preferredHeight: 28
                                        radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiBg, 0.55)
                                        border.width: 1; border.color: Theme.uiBorder
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6
                                            Text {
                                                Layout.fillWidth: true
                                                text: (ixRow.modelData.unique ? "[UQ] " : "") + ixRow.modelData.name + " (" + (ixRow.modelData.columns || []).join(", ") + ")"
                                                color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10; elide: Text.ElideRight
                                            }
                                            StudioButton_UX {
                                                label: "×"; danger: true
                                                onTriggered: {
                                                    let tidx = scRoot.selectedTableIdx;
                                                    let iidx = ixRow.index;
                                                    scRoot.mutateTables((arr) => arr[tidx].indexes.splice(iidx, 1));
                                                }
                                            }
                                        }
                                    }
                                }

                                // CHECK Constraints
                                Text {
                                    text: "CHECK-ОГРАНИЧЕНИЯ"
                                    color: Theme.uiAccent
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    Layout.topMargin: 8
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 26
                                        radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiBg, 0.78)
                                        border.width: 1; border.color: Theme.uiBorder
                                        TextInput {
                                            id: chkIn
                                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                            verticalAlignment: Text.AlignVCenter
                                            text: scRoot.newCheckExpr
                                            onTextEdited: scRoot.newCheckExpr = text
                                            color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                            selectByMouse: true; clip: true
                                            Text { visible: chkIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "length(username) > 2"; color: Theme.uiTextDim; opacity: 0.55; font.family: Theme.uiFontMono; font.pixelSize: 10 }
                                        }
                                    }
                                    StudioButton_UX {
                                        label: "+ CHECK"
                                        primary: true
                                        onTriggered: {
                                            let ex = scRoot.newCheckExpr.trim();
                                            if (!ex || !scRoot.selectedTable) return;
                                            let tidx = scRoot.selectedTableIdx;
                                            scRoot.mutateTables((arr) => {
                                                let lst = arr[tidx].checks || [];
                                                lst.push(ex);
                                                arr[tidx].checks = lst;
                                            });
                                            scRoot.newCheckExpr = "";
                                        }
                                    }
                                }

                                Repeater {
                                    model: scRoot.selectedTable ? scRoot.selectedTable.checks : []
                                    delegate: Rectangle {
                                        id: chRow
                                        required property string modelData
                                        required property int index
                                        Layout.fillWidth: true; Layout.preferredHeight: 28
                                        radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiBg, 0.55)
                                        border.width: 1; border.color: Theme.uiBorder
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6
                                            Text { Layout.fillWidth: true; text: "CHECK (" + chRow.modelData + ")"; color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10; elide: Text.ElideRight }
                                            StudioButton_UX {
                                                label: "×"; danger: true
                                                onTriggered: {
                                                    let tidx = scRoot.selectedTableIdx;
                                                    let cidx = chRow.index;
                                                    scRoot.mutateTables((arr) => arr[tidx].checks.splice(cidx, 1));
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // TAB 2: Live SQL Migration Preview & Safe Apply (Lazy Loader)
                    Loader {
                        active: scRoot.inspectorTab === 2
                        visible: active
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        sourceComponent: ColumnLayout {
                            spacing: 8

                            Rectangle {
                                visible: scRoot.rebuildTables.length > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: rbTxt.implicitHeight + 14
                                radius: Theme.uiRad(8)
                                color: Qt.alpha(Theme.uiWarning, 0.16)
                                border.width: 1; border.color: Qt.alpha(Theme.uiWarning, 0.55)
                                Text {
                                    id: rbTxt
                                    anchors.fill: parent; anchors.margins: 7
                                    text: "Безопасный rebuild таблиц (ограничение SQLite ALTER TABLE): " + scRoot.rebuildTables.join(", ")
                                    color: Theme.uiWarning
                                    font.family: Theme.uiFontDisplay; font.pixelSize: 10; wrapMode: Text.WordWrap
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: Theme.uiRad(8)
                                color: Qt.alpha(Theme.uiBg, 0.78)
                                border.width: 1; border.color: Theme.uiBorder
                                clip: true

                                ScrollView {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    TextArea {
                                        readOnly: true
                                        textFormat: TextEdit.PlainText
                                        selectByMouse: true
                                        text: scRoot.migrationSql !== "" ? scRoot.migrationSql : "-- Изменений схемы нет"
                                        color: scRoot.migrationSql !== "" ? Theme.uiText : Theme.uiTextDim
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 10
                                        wrapMode: TextEdit.Wrap
                                        background: Item {}
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "Перед применением создаётся авто-бэкап в ~/.cache/devx-studio/db-backups/ и запускается PRAGMA integrity_check."
                                color: Theme.uiTextDim
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 10
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    // Status Bar inside Inspector
                    Rectangle {
                        visible: scRoot.statusMsg !== ""
                        Layout.fillWidth: true
                        Layout.preferredHeight: stMsgTxt.implicitHeight + 12
                        radius: Theme.uiRad(7)
                        color: scRoot.statusIsErr ? Qt.alpha(Theme.uiDanger, 0.18) : Qt.alpha(Theme.uiSuccess, 0.18)
                        border.width: 1
                        border.color: scRoot.statusIsErr ? Theme.uiDanger : Theme.uiSuccess
                        Text {
                            id: stMsgTxt
                            anchors.fill: parent; anchors.margins: 6
                            text: scRoot.statusMsg
                            color: scRoot.statusIsErr ? Theme.uiDanger : Theme.uiSuccess
                            font.family: Theme.uiFontDisplay; font.pixelSize: 10; wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }
    }

}
