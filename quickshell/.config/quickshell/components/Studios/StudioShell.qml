pragma ComponentBehavior: Bound
// =========================================================================
// [Core] STUDIO SHELL — Unified Morphing Window Frame for all 7 Studios
// - Smooth morph from FileManager / CodeEditor sourceRect (Easing.OutExpo)
// - Unified Top Bar: WindowControls_UI, Back (navStack), Title + dirty dot,
//   linked studio switcher pills ([Данные | Схема], [Визуал | Код]), Size cycle
// - Common hotkeys: Ctrl+S, Ctrl+Shift+M, F11, Ctrl+Z, Ctrl+Shift+Z, Esc
// =========================================================================
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../Shared"

PanelWindow {
    id: studioWin

    WlrLayershell.namespace: "devx-studio"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: StudioRouter.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: StudioRouter.visible || frameOpacity > 0.01

    // Precision Wayland input mask: clicks outside studioFrame pass straight through
    mask: Region {
        item: studioFrame
    }

    property var st: Theme.resolveStyle("devx-studio")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "devx-studio") studioWin.st = Theme.resolveStyle("devx-studio");
        }
    }
    readonly property var activeMeta: StudioRouter.studioMeta(StudioRouter.activeStudioId)
    readonly property bool isSqliteOrEmpty: {
        const p = (StudioRouter.activePath || "").toLowerCase();
        return p === "" || p.endsWith(".db") || p.endsWith(".sqlite") || p.endsWith(".sqlite3");
    }
    readonly property var peerBarItems: {
        if (!activeMeta || !activeMeta.peers || activeMeta.peers.length <= 1) return [];
        const out = [];
        const peers = activeMeta.peers;
        for (let i = 0; i < peers.length; i++) {
            const pid = peers[i];
            const pm = StudioRouter.studioMeta(pid);
            if (!pm) continue;
            const canShow = (pid === "CodeEditor")
                ? (StudioRouter.activePath !== "" && EditorService.isLikelyEditableFile(StudioRouter.activePath, ""))
                : (pid === "SchemaEditor" ? studioWin.isSqliteOrEmpty : true);
            if (canShow) out.push({ value: pid, label: pm.shortName });
        }
        return out;
    }
    readonly property real sw: Math.max(640, studioWin.width > 0 ? studioWin.width : (screen ? screen.width : 1920))
    readonly property real sh: Math.max(480, studioWin.height > 0 ? studioWin.height : (screen ? screen.height : 1200))
    readonly property real safeLeft: 74
    readonly property real safeRight: 22
    readonly property real safeTop: 22
    readonly property real safeBottom: 82

    property real frameX: 120
    property real frameY: 80
    property real frameW: 1020
    property real frameH: 680
    property real frameOpacity: 0.0
    property real contentScale: 1.0

    property bool paletteOpen: false
    property string paletteQuery: ""
    property int paletteSelIdx: 0
    property bool helpOpen: false
    property bool shellDropActive: false

    function togglePalette() {
        helpOpen = false;
        paletteOpen = !paletteOpen;
        if (paletteOpen) {
            paletteQuery = "";
            paletteSelIdx = 0;
        } else {
            studioKeyScope.forceActiveFocus();
        }
    }

    function toggleHelp() {
        paletteOpen = false;
        helpOpen = !helpOpen;
        if (!helpOpen) studioKeyScope.forceActiveFocus();
    }

    function buildPaletteItems(query) {
        const q = String(query || "").trim().toLowerCase();
        const list = [];

        // 1. Switch / Open Studios
        for (let i = 0; i < StudioRouter.studioDefs.length; i++) {
            const s = StudioRouter.studioDefs[i];
            list.push({
                kind: "studio",
                icon: s.icon,
                title: s.name + " — " + s.shortName,
                subtitle: s.desc,
                badge: "СТУДИЯ",
                studioId: s.id,
                search: (s.name + " " + s.shortName + " " + s.desc).toLowerCase()
            });
        }

        // 2. Quick & Studio Actions
        const actions = [
            { id: "save",         icon: "\uf0c7", title: "Сохранить активную студию",    subtitle: "Ctrl+S",          badge: "ДЕЙСТВИЕ" },
            { id: "new_tab",      icon: "+",      title: "Новая пустая вкладка",         subtitle: "Ctrl+T",          badge: "ВКЛАДКА" },
            { id: "close_tab",    icon: "×",      title: "Закрыть текущую вкладку",      subtitle: "Ctrl+W",          badge: "ВКЛАДКА" },
            { id: "cycle_size",   icon: "\uf065", title: "Сменить размер окна",          subtitle: "Ctrl+Shift+M",    badge: "ОКНО" },
            { id: "undo",         icon: "\uf0e2", title: "Отменить (Undo)",              subtitle: "Ctrl+Z",          badge: "ПРАВКА" },
            { id: "redo",         icon: "\uf01e", title: "Повторить (Redo)",             subtitle: "Ctrl+Shift+Z",    badge: "ПРАВКА" },
            { id: "duplicate",    icon: "\uf24d", title: "Дублировать выделенное",       subtitle: "Ctrl+D",          badge: "ПРАВКА" },
            { id: "fit",          icon: "\uf0b2", title: "Вписать холст (Fit)",          subtitle: "Logic / Diagram", badge: "ВИД" },
            { id: "auto_layout",  icon: "\uf0e8", title: "Авто-раскладка таблиц",        subtitle: "SchemaEditor",    badge: "СХЕМА" },
            { id: "reset_filters",icon: "\uf0b0", title: "Сбросить фильтры таблицы",     subtitle: "DataGrid",        badge: "ДАННЫЕ" },
            { id: "help",         icon: "?",      title: "Показать горячие клавиши",     subtitle: "F1 / ?",          badge: "СПРАВКА" }
        ];
        for (let i = 0; i < actions.length; i++) {
            const a = actions[i];
            list.push({
                kind: "action",
                icon: a.icon,
                title: a.title,
                subtitle: a.subtitle,
                badge: a.badge,
                actionId: a.id,
                search: (a.title + " " + a.subtitle + " " + a.badge + " " + a.id).toLowerCase()
            });
        }

        // 3. Recent files across ALL 7 studios
        const recMap = StudioRouter.recentByStudio || {};
        for (let i = 0; i < StudioRouter.studioDefs.length; i++) {
            const s = StudioRouter.studioDefs[i];
            const recs = Array.isArray(recMap[s.id]) ? recMap[s.id] : [];
            for (let j = 0; j < recs.length; j++) {
                const r = recs[j];
                if (!r || !r.path) continue;
                list.push({
                    kind: "recent",
                    icon: s.icon,
                    title: r.name || StudioRouter.baseName(r.path),
                    subtitle: StudioRouter.shortenPath(r.path),
                    badge: s.shortName.toUpperCase(),
                    studioId: s.id,
                    path: r.path,
                    search: ((r.name || "") + " " + r.path + " " + s.name + " " + s.shortName).toLowerCase()
                });
            }
        }

        if (q === "") return list.slice(0, 32);
        const terms = q.split(/\s+/).filter(t => t.length > 0);
        const out = [];
        for (let i = 0; i < list.length; i++) {
            let ok = true;
            for (let t = 0; t < terms.length; t++) {
                if (list[i].search.indexOf(terms[t]) === -1) { ok = false; break; }
            }
            if (ok) out.push(list[i]);
            if (out.length >= 32) break;
        }
        return out;
    }

    readonly property var paletteItems: paletteOpen ? buildPaletteItems(paletteQuery) : []

    function runPaletteItem(item) {
        if (!item) return;
        paletteOpen = false;
        if (item.kind === "studio") {
            StudioRouter.openWith(item.studioId, "", true);
        } else if (item.kind === "recent") {
            StudioRouter.openWith(item.studioId, item.path, false);
        } else if (item.kind === "action") {
            const id = item.actionId;
            if (id === "save") StudioRouter.saveActiveStudioRequested();
            else if (id === "new_tab") StudioRouter.newBlankTab(StudioRouter.activeStudioId);
            else if (id === "close_tab") StudioRouter.closeTab(StudioRouter.activeTabIdx);
            else if (id === "cycle_size") StudioRouter.cycleSizeMode();
            else if (id === "undo") StudioRouter.undoActiveStudioRequested();
            else if (id === "redo") StudioRouter.redoActiveStudioRequested();
            else if (id === "duplicate") StudioRouter.duplicateActiveStudioRequested();
            else if (id === "help") helpOpen = true;
            else StudioRouter.studioActionRequested(id);
        }
        studioKeyScope.forceActiveFocus();
    }

    function activeStudioHotkeys(studioId) {
        const common = [
            { keys: "Ctrl+K",       desc: "Командная палитра (студии, файлы, действия)" },
            { keys: "F1 / ?",       desc: "Показать / скрыть список горячих клавиш" },
            { keys: "Ctrl+S",       desc: "Сохранить / применить изменения" },
            { keys: "Ctrl+T / W",   desc: "Новая вкладка / закрыть вкладку" },
            { keys: "Ctrl+Tab",     desc: "Переключить следующую вкладку" },
            { keys: "Ctrl+Shift+M", desc: "Переключить размер окна (CMP/EXP/MAX)" },
            { keys: "F11 / Esc",    desc: "Развернуть / назад или закрыть" }
        ];
        let spec = [];
        if (studioId === "LogicEditor") {
            spec = [
                { keys: "ЛКМ рамка",     desc: "Мультивыделение узлов на пустом холсте" },
                { keys: "Двойной клик",  desc: "Переименовать узел (Enter/Esc)" },
                { keys: "Ctrl+Z / Y",    desc: "Отменить / повторить" },
                { keys: "Ctrl+D",        desc: "Дублировать выделенные узлы" },
                { keys: "Клик по проводу", desc: "Удалить провод (или ПКМ по пину)" },
                { keys: "Space + Drag",  desc: "Панорамирование, колесо — зум" },
                { keys: "Delete / ПКМ",  desc: "Удалить выделенные узлы" }
            ];
        } else if (studioId === "WidgetEditor") {
            spec = [
                { keys: "Ctrl+Z / Shift+Z", desc: "Отменить / повторить изменения виджета" },
                { keys: "Ctrl+D",           desc: "Дублировать выделенный элемент" },
                { keys: "↑ / ↓ в слоях",    desc: "Изменить порядок слоёв" },
                { keys: "Drag & Resize",    desc: "Перетаскивание с привязкой к сетке" }
            ];
        } else if (studioId === "SchemaEditor") {
            spec = [
                { keys: "Колесо мыши",   desc: "Зум холста схемы" },
                { keys: "СКМ / Space+Drag", desc: "Панорамирование холста" },
                { keys: "Drag от ●",     desc: "Создать FOREIGN KEY к колонке другой таблицы" }
            ];
        } else if (studioId === "DataGrid") {
            spec = [
                { keys: "Ctrl+C",        desc: "Копировать ячейку / выделенную строку (TSV)" },
                { keys: "Двойной клик",  desc: "Редактировать ячейку inline" },
                { keys: "Ctrl+S",        desc: "Применить правки к БД/CSV" }
            ];
        } else if (studioId === "ArchiveStudio") {
            spec = [
                { keys: "Space",         desc: "Быстрый предпросмотр (Quick Look) файла" },
                { keys: "Двойной клик",  desc: "Открыть папку или файл в CodeEditor" },
                { keys: "Drag & Drop",   desc: "Добавить файлы в открытый .zip / .7z" }
            ];
        } else if (studioId === "DiagramEditor") {
            spec = [
                { keys: "Двойной клик",  desc: "Подогнать масштаб превью (Fit)" },
                { keys: "Клик по ошибке", desc: "Перейти к строке синтаксической ошибки" },
                { keys: "Колесо / Drag", desc: "Зум и панорамирование превью" }
            ];
        } else if (studioId === "FormulaEditor") {
            spec = [
                { keys: "Ctrl+S",        desc: "Сохранить формулу в файл" },
                { keys: "★ Избранное",   desc: "Сохранить с собственным коротким названием" }
            ];
        }
        return { common: common, spec: spec };
    }

    function computeTargetRect() {
        let availW = Math.max(560, sw - safeLeft - safeRight);
        let availH = Math.max(400, sh - safeTop - safeBottom);
        let w = 0;
        let h = 0;
        let cx = safeLeft + availW * 0.5;
        let cy = safeTop + availH * 0.5;

        if (StudioRouter.sizeMode === "max") {
            w = Math.round(availW);
            h = Math.round(availH);
        } else if (StudioRouter.sizeMode === "compact") {
            w = Math.round(Math.max(680, Math.min(availW, sw * 0.58)));
            h = Math.round(Math.max(460, Math.min(availH, sh * 0.62)));
        } else {
            let sr = StudioRouter.sourceRect;
            if (sr && sr.width > 100 && sr.height > 100) {
                w = Math.round(Math.max(900, Math.min(sw * 0.88, sr.width * 1.24, availW)));
                h = Math.round(Math.max(620, Math.min(sh * 0.84, sr.height * 1.18, availH)));
                cx = sr.x + sr.width * 0.5;
                cy = sr.y + sr.height * 0.5;
            } else {
                w = Math.round(Math.max(880, Math.min(availW, sw * 0.80)));
                h = Math.round(Math.max(600, Math.min(availH, sh * 0.82)));
            }
        }

        let x = Math.round(Math.max(safeLeft, Math.min(sw - safeRight - w, cx - w * 0.5)));
        let y = Math.round(Math.max(safeTop, Math.min(sh - safeBottom - h, cy - h * 0.5)));
        return { x: x, y: y, width: w, height: h };
    }

    function startMorphOpen() {
        let tgt = computeTargetRect();
        let sr = StudioRouter.sourceRect;
        let hasSrc = sr && sr.width > 100 && sr.height > 100;

        morphCloseAnim.stop();
        morphOpenAnim.stop();

        if (hasSrc) {
            frameX = sr.x;
            frameY = sr.y;
            frameW = sr.width;
            frameH = sr.height;
            frameOpacity = 0.28;
            contentScale = 0.965;
        } else {
            frameX = tgt.x + Math.round(tgt.width * 0.03);
            frameY = tgt.y + Math.round(tgt.height * 0.03);
            frameW = Math.round(tgt.width * 0.94);
            frameH = Math.round(tgt.height * 0.94);
            frameOpacity = 0.0;
            contentScale = 0.97;
        }

        openX.to = tgt.x;
        openY.to = tgt.y;
        openW.to = tgt.width;
        openH.to = tgt.height;
        morphOpenAnim.restart();
    }

    function startMorphResize() {
        if (!StudioRouter.visible) return;
        let tgt = computeTargetRect();
        morphCloseAnim.stop();
        morphOpenAnim.stop();
        openX.to = tgt.x;
        openY.to = tgt.y;
        openW.to = tgt.width;
        openH.to = tgt.height;
        morphOpenAnim.restart();
    }

    function startMorphClose() {
        let stack = StudioRouter.navStack;
        let top = (stack && stack.length > 0) ? stack[stack.length - 1] : null;
        let sr = (top && top.sourceRect && top.sourceRect.width > 100) ? top.sourceRect : StudioRouter.sourceRect;

        morphOpenAnim.stop();
        morphCloseAnim.stop();

        if (sr && sr.width > 100 && sr.height > 100) {
            closeX.to = sr.x;
            closeY.to = sr.y;
            closeW.to = sr.width;
            closeH.to = sr.height;
        } else {
            closeX.to = frameX + Math.round(frameW * 0.025);
            closeY.to = frameY + Math.round(frameH * 0.025);
            closeW.to = Math.round(frameW * 0.95);
            closeH.to = Math.round(frameH * 0.95);
        }
        morphCloseAnim.restart();
    }

    ParallelAnimation {
        id: morphOpenAnim
        NumberAnimation { id: openX; target: studioWin; property: "frameX"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { id: openY; target: studioWin; property: "frameY"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { id: openW; target: studioWin; property: "frameW"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { id: openH; target: studioWin; property: "frameH"; duration: Theme.uiPerfMode ? 90 : 255; easing.type: Easing.OutExpo }
        NumberAnimation { target: studioWin; property: "frameOpacity"; to: 1.0; duration: Theme.uiPerfMode ? 70 : 190; easing.type: Easing.OutCubic }
        NumberAnimation { target: studioWin; property: "contentScale"; to: 1.0; duration: Theme.uiPerfMode ? 70 : 240; easing.type: Easing.OutCubic }
        onFinished: studioKeyScope.forceActiveFocus()
    }

    ParallelAnimation {
        id: morphCloseAnim
        NumberAnimation { id: closeX; target: studioWin; property: "frameX"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeY; target: studioWin; property: "frameY"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeW; target: studioWin; property: "frameW"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { id: closeH; target: studioWin; property: "frameH"; duration: Theme.uiPerfMode ? 80 : 210; easing.type: Easing.OutCubic }
        NumberAnimation { target: studioWin; property: "frameOpacity"; to: 0.0; duration: Theme.uiPerfMode ? 70 : 180; easing.type: Easing.OutQuad }
        NumberAnimation { target: studioWin; property: "contentScale"; to: 0.965; duration: Theme.uiPerfMode ? 70 : 190; easing.type: Easing.OutQuad }
        onFinished: StudioRouter.completeMorphClose()
    }

    Connections {
        target: StudioRouter
        function onMorphOpenRequested() { studioWin.startMorphOpen(); }
        function onMorphCloseRequested() { studioWin.startMorphClose(); }
        function onSizeModeChanged() { studioWin.startMorphResize(); }
        function onVisibleChanged() {
            if (!StudioRouter.visible) {
                studioWin.paletteOpen = false;
                studioWin.helpOpen = false;
                if (studioWin.frameOpacity > 0.01 && !morphCloseAnim.running) {
                    studioWin.frameOpacity = 0.0;
                }
            }
        }
    }

    // Active studio view source resolver (All 7 DevX Studio Suite views active!)
    function studioViewUrl(studioId) {
        if (studioId === "DataGrid") return Qt.resolvedUrl("DataGridView.qml");
        if (studioId === "SchemaEditor") return Qt.resolvedUrl("SchemaEditorView.qml");
        if (studioId === "ArchiveStudio") return Qt.resolvedUrl("ArchiveStudioView.qml");
        if (studioId === "DiagramEditor") return Qt.resolvedUrl("DiagramEditorView.qml");
        if (studioId === "FormulaEditor") return Qt.resolvedUrl("FormulaEditorView.qml");
        if (studioId === "LogicEditor") return Qt.resolvedUrl("LogicEditorView.qml");
        if (studioId === "WidgetEditor") return Qt.resolvedUrl("WidgetEditorView.qml");
        return Qt.resolvedUrl("StudioPlaceholderView.qml");
    }

    // =========================================================================
    // MORPHING STUDIO WINDOW FRAME
    // =========================================================================
    Item {
        id: studioFrame
        x: studioWin.frameX
        y: studioWin.frameY
        width: studioWin.frameW
        height: studioWin.frameH
        opacity: studioWin.frameOpacity
        // Strictly transient FBO caching during 210-255ms morph animation only (0 VRAM / crisp text at rest)
        layer.enabled: morphOpenAnim.running || morphCloseAnim.running

        Rectangle {
            x: 3
            y: 4
            width: parent.width
            height: parent.height
            radius: studioWin.st.radOuter
            color: studioWin.st.isDark ? Qt.rgba(0, 0, 0, 0.56) : Qt.alpha(studioWin.st.text, 0.14)
        }

        Rectangle {
            anchors.fill: parent
            radius: studioWin.st.radOuter
            color: Qt.alpha(studioWin.st.bg, Math.max(0.92, studioWin.st.alpha))
            border.width: 1
            border.color: studioWin.st.border
            clip: true

            Loader {
                anchors.fill: parent
                active: studioWin.visible && !Theme.uiPerfMode
                sourceComponent: MangaEditChrome_UI {
                    visible: true
                    accent: studioWin.st.accent
                    radius: studioWin.st.radOuter
                    isDark: studioWin.st.isDark
                    perfMode: Theme.uiPerfMode
                    fxEnabled: studioWin.st.fxEnabled
                    showHalftone: studioWin.st.isManga
                    showBrackets: false
                    showBeams: true
                    showAmbient: true
                    tagText: StudioRouter.activeStudioId ? ("STUDIO // " + StudioRouter.activeStudioId.toUpperCase()) : ""
                }
            }

            FocusScope {
                id: studioKeyScope
                anchors.fill: parent
                scale: studioWin.contentScale
                transformOrigin: Item.Center
                focus: true

                Keys.onPressed: (ev) => {
                    const ctrl = Boolean(ev.modifiers & Qt.ControlModifier);
                    const shift = Boolean(ev.modifiers & Qt.ShiftModifier);
                    if (ev.key === Qt.Key_Escape) {
                        if (studioWin.paletteOpen) {
                            studioWin.paletteOpen = false;
                            studioKeyScope.forceActiveFocus();
                            ev.accepted = true;
                            return;
                        }
                        if (studioWin.helpOpen) {
                            studioWin.helpOpen = false;
                            studioKeyScope.forceActiveFocus();
                            ev.accepted = true;
                            return;
                        }
                        if (StudioRouter.pendingDirtyAction !== null) {
                            StudioRouter.cancelDirtyAction();
                            ev.accepted = true;
                            return;
                        }
                        StudioRouter.goBack();
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_K) {
                        studioWin.togglePalette();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_F1 || (!ctrl && ev.text === "?")) {
                        studioWin.toggleHelp();
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_W) {
                        StudioRouter.closeTab(StudioRouter.activeTabIdx);
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_T) {
                        StudioRouter.newBlankTab(StudioRouter.activeStudioId);
                        ev.accepted = true;
                    } else if (ctrl && (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab)) {
                        StudioRouter.nextTab((shift || ev.key === Qt.Key_Backtab) ? -1 : 1);
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_D) {
                        StudioRouter.duplicateActiveStudioRequested();
                        ev.accepted = true;
                    } else if ((ctrl && shift && ev.key === Qt.Key_M) || ev.key === Qt.Key_F11) {
                        if (ev.key === Qt.Key_F11) StudioRouter.toggleMaxMode();
                        else StudioRouter.cycleSizeMode();
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_S) {
                        StudioRouter.saveActiveStudioRequested();
                        ev.accepted = true;
                    } else if ((ctrl && shift && ev.key === Qt.Key_Z) || (ctrl && ev.key === Qt.Key_Y)) {
                        StudioRouter.redoActiveStudioRequested();
                        ev.accepted = true;
                    } else if (ctrl && ev.key === Qt.Key_Z) {
                        StudioRouter.undoActiveStudioRequested();
                        ev.accepted = true;
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // --- UNIFIED TOP BAR ---
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        color: Qt.alpha(studioWin.st.card, Math.max(0.92, studioWin.st.alpha))

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: studioWin.st.border
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            // Single left-side window controls
                            WindowControls_UI {
                                Layout.alignment: Qt.AlignVCenter
                                showWindowControls: true
                                windowClass: "devx-studio"
                                windowTitle: studioWin.activeMeta ? studioWin.activeMeta.name : "DevX Studio"
                                isMaximized: StudioRouter.sizeMode === "max"
                                onCloseRequested: StudioRouter.closeStudio()
                                onMinimizeRequested: StudioRouter.closeStudio()
                                onMaximizeToggled: StudioRouter.toggleMaxMode()
                            }

                            // Back button (navStack)
                            StudioButton_UX {
                                visible: StudioRouter.navStack.length > 0
                                implicitHeight: 26
                                icon: "←"
                                label: "Назад"
                                onTriggered: StudioRouter.goBack()
                            }

                            // Active Studio Icon + File / Canvas Title + Dirty Dot
                            Row {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 7
                                clip: true

                                Text {
                                    text: studioWin.activeMeta ? studioWin.activeMeta.icon : "\uf0ad"
                                    textFormat: Text.PlainText
                                    color: Theme.uiAccent
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 13
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Rectangle {
                                    visible: StudioRouter.activeDirty
                                    width: 7
                                    height: 7
                                    radius: 4
                                    color: Theme.uiAccent
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: (studioWin.activeMeta ? studioWin.activeMeta.name : "Studio") +
                                          (StudioRouter.activePath !== "" ? (" · " + StudioRouter.baseName(StudioRouter.activePath)) : " · Новый холст")
                                    textFormat: Text.PlainText
                                    color: Theme.uiText
                                    font.family: Theme.uiFontDisplay
                                    font.pixelSize: 12
                                    font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            // Linked Peer Studio Switcher Pills ([Данные | Схема | Код], [Визуал | Код])
                            StudioSegmentedBar_UX {
                                visible: studioWin.peerBarItems.length > 1
                                Layout.alignment: Qt.AlignVCenter
                                trackHeight: 26
                                items: studioWin.peerBarItems
                                currentValue: StudioRouter.activeStudioId
                                onSelected: (pid) => StudioRouter.switchPeerStudio(pid)
                            }

                            // Command Palette (Ctrl+K) & Hotkey Help (F1/?) buttons
                            StudioButton_UX {
                                implicitHeight: 26
                                mono: true
                                hPad: 8
                                fontSize: 10
                                active: studioWin.paletteOpen
                                label: "Ctrl+K"
                                onTriggered: studioWin.togglePalette()
                            }
                            StudioButton_UX {
                                implicitHeight: 26
                                mono: true
                                hPad: 8
                                fontSize: 10
                                active: studioWin.helpOpen
                                label: "?"
                                onTriggered: studioWin.toggleHelp()
                            }

                            // Cycle Size Mode button (CMP / EXP / MAX)
                            StudioButton_UX {
                                implicitHeight: 26
                                mono: true
                                hPad: 8
                                fontSize: 10
                                label: StudioRouter.sizeMode === "compact" ? "CMP" : (StudioRouter.sizeMode === "expanded" ? "EXP" : "MAX")
                                onTriggered: StudioRouter.cycleSizeMode()
                            }
                        }
                    }

                    // --- INLINE DIRTY GUARD BAR (Lazy Loader) ---
                    Loader {
                        active: StudioRouter.pendingDirtyAction !== null
                        visible: active
                        Layout.fillWidth: true
                        Layout.preferredHeight: active ? 38 : 0
                        sourceComponent: Rectangle {
                            color: Qt.alpha(Theme.uiWarning, Theme.uiIsDark ? 0.18 : 0.14)
                            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Qt.alpha(Theme.uiWarning, 0.55) }
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12; anchors.rightMargin: 12
                                spacing: 8
                                Text {
                                    text: "⚠ Есть несохранённые изменения" + (StudioRouter.pendingDirtyAction && StudioRouter.pendingDirtyAction.label ? (" · " + StudioRouter.pendingDirtyAction.label) : "")
                                    textFormat: Text.PlainText
                                    color: Theme.uiWarning
                                    font.family: Theme.uiFontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                                StudioButton_UX {
                                    implicitHeight: 24; fontSize: 10; primary: true
                                    label: StudioRouter._waitingSaveForPending ? "Сохранение…" : "Сохранить"
                                    onTriggered: StudioRouter.confirmDirtySave()
                                }
                                StudioButton_UX {
                                    implicitHeight: 24; fontSize: 10; danger: true
                                    label: "Не сохранять"
                                    onTriggered: StudioRouter.confirmDirtyDiscard()
                                }
                                StudioButton_UX {
                                    implicitHeight: 24; fontSize: 10
                                    label: "Отмена"
                                    onTriggered: StudioRouter.cancelDirtyAction()
                                }
                            }
                        }
                    }

                    // --- MULTI-TAB STRIP (visible when tabs exist) ---
                    Rectangle {
                        visible: StudioRouter.openTabs.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 31
                        color: Qt.alpha(Theme.uiBg, 0.72)

                        Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8; anchors.rightMargin: 8
                            spacing: 4

                            Flickable {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentWidth: tabRow.implicitWidth
                                contentHeight: height
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                Row {
                                    id: tabRow
                                    height: parent.height
                                    spacing: 4

                                    Repeater {
                                        model: StudioRouter.openTabs
                                        delegate: Rectangle {
                                            id: tabPill
                                            required property var modelData
                                            required property int index
                                            readonly property bool isAct: index === StudioRouter.activeTabIdx
                                            readonly property var tMeta: StudioRouter.studioMeta(modelData.studioId)
                                            readonly property string tabTitle: modelData.path
                                                ? StudioRouter.baseName(modelData.path)
                                                : (tMeta ? (tMeta.shortName + " · Новый") : "Новый")

                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 24
                                            width: Math.min(200, tabInner.implicitWidth + 14)
                                            radius: Theme.uiRad(6)
                                            color: isAct
                                                ? Qt.alpha(Theme.uiAccent, 0.20)
                                                : (tabM.containsMouse ? Qt.alpha(Theme.uiText, 0.08) : Qt.alpha(Theme.uiCard, 0.55))
                                            border.width: 1
                                            border.color: isAct ? Theme.uiAccent : Theme.uiBorder

                                            Row {
                                                id: tabInner
                                                anchors.centerIn: parent
                                                spacing: 5

                                                Text {
                                                    text: tabPill.tMeta ? tabPill.tMeta.icon : "\uf0ad"
                                                    textFormat: Text.PlainText
                                                    color: tabPill.isAct ? Theme.uiAccent : Theme.uiTextDim
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 10
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                                Rectangle {
                                                    visible: !!tabPill.modelData.dirty
                                                    width: 6; height: 6; radius: 3
                                                    color: Theme.uiAccent
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                                Text {
                                                    text: tabPill.tabTitle
                                                    textFormat: Text.PlainText
                                                    color: tabPill.isAct ? Theme.uiText : Theme.uiTextDim
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 10
                                                    font.bold: tabPill.isAct
                                                    width: Math.min(implicitWidth, 128)
                                                    elide: Text.ElideMiddle
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                                Text {
                                                    text: "×"
                                                    textFormat: Text.PlainText
                                                    color: closeTabM.containsMouse ? Theme.uiDanger : Theme.uiTextDim
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 11
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    MouseArea {
                                                        id: closeTabM
                                                        anchors.fill: parent
                                                        anchors.margins: -4
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: StudioRouter.closeTab(tabPill.index)
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: tabM
                                                anchors.fill: parent
                                                anchors.rightMargin: 18
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: (m) => {
                                                    if (m.button === Qt.MiddleButton) StudioRouter.closeTab(tabPill.index);
                                                    else StudioRouter.activateTab(tabPill.index);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            StudioButton_UX {
                                implicitHeight: 22; hPad: 7; fontSize: 10; mono: true
                                label: "+"
                                onTriggered: StudioRouter.newBlankTab(StudioRouter.activeStudioId)
                            }
                        }
                    }

                    // --- ACTIVE STUDIO CONTENT VIEW (Safe Dynamic Loader) ---
                    Loader {
                        id: studioBodyLoader
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: StudioRouter.visible && StudioRouter.activeStudioId !== ""
                        source: active ? studioWin.studioViewUrl(StudioRouter.activeStudioId) : ""
                    }
                }

                // --- FULL-WINDOW DRAG & DROP OVERLAY ---
                DropArea {
                    id: shellDropArea
                    anchors.fill: parent
                    z: 40
                    onEntered: (drag) => {
                        if (drag.hasUrls) {
                            studioWin.shellDropActive = true;
                            drag.accept();
                        }
                    }
                    onExited: studioWin.shellDropActive = false
                    onDropped: (drop) => {
                        studioWin.shellDropActive = false;
                        if (!drop.hasUrls || drop.urls.length === 0) return;
                        const paths = [];
                        for (let i = 0; i < drop.urls.length; i++) {
                            const p = StudioRouter.normalizePath(String(drop.urls[i]));
                            if (p) paths.push(p);
                        }
                        if (paths.length === 0) return;
                        if (StudioRouter.activeStudioId === "ArchiveStudio") {
                            const firstLow = StudioRouter.baseName(paths[0]).toLowerCase();
                            if (paths.length === 1 && StudioRouter.isArchiveName(firstLow) && StudioRouter.activePath !== paths[0]) {
                                StudioRouter.openWith("ArchiveStudio", paths[0], false);
                            } else {
                                StudioRouter.dropFilesIntoArchiveRequested(paths);
                            }
                            return;
                        }
                        for (let i = 0; i < paths.length; i++) {
                            StudioRouter.open(paths[i]);
                        }
                    }
                }

                Rectangle {
                    visible: studioWin.shellDropActive
                    anchors.fill: parent
                    z: 45
                    color: Qt.alpha(Theme.uiBg, 0.72)
                    border.width: 2
                    border.color: Theme.uiAccent
                    radius: Theme.uiRadOuter

                    Rectangle {
                        anchors.centerIn: parent
                        width: dropLbl.implicitWidth + 36
                        height: 48
                        radius: Theme.uiRad(12)
                        color: Theme.uiCard
                        border.width: 1.5
                        border.color: Theme.uiAccent
                        Text {
                            id: dropLbl
                            anchors.centerIn: parent
                            text: StudioRouter.activeStudioId === "ArchiveStudio"
                                ? "\uf1c6 Отпустите файлы, чтобы добавить в ArchiveStudio"
                                : "\uf093 Отпустите файл — откроется в подходящей студии"
                            textFormat: Text.PlainText
                            color: Theme.uiAccent
                            font.family: Theme.uiFontDisplay
                            font.pixelSize: 13
                            font.bold: true
                        }
                    }
                }

                // --- COMMAND PALETTE OVERLAY (Ctrl+K, Lazy Loader) ---
                Loader {
                    id: paletteLoader
                    active: studioWin.paletteOpen
                    visible: active
                    anchors.fill: parent
                    z: 60
                    sourceComponent: Rectangle {
                        color: Qt.alpha(Theme.uiBg, 0.62)

                        MouseArea {
                            anchors.fill: parent
                            onClicked: studioWin.togglePalette()
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Math.min(72, Math.round(parent.height * 0.10))
                            width: Math.min(560, parent.width - 48)
                            height: Math.min(430, parent.height - 110)
                            radius: Theme.uiRad(12)
                            color: Theme.uiCard
                            border.width: 1.5
                            border.color: Theme.uiAccent
                            clip: true

                            MouseArea { anchors.fill: parent } // swallow backdrop clicks

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 8

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: Theme.uiRad(8)
                                    color: Qt.alpha(Theme.uiBg, 0.9)
                                    border.width: 1
                                    border.color: Theme.uiAccent

                                    TextInput {
                                        id: palInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10; anchors.rightMargin: 10
                                        verticalAlignment: Text.AlignVCenter
                                        color: Theme.uiText
                                        font.family: Theme.uiFontMono
                                        font.pixelSize: 12
                                        selectByMouse: true
                                        clip: true
                                        text: studioWin.paletteQuery
                                        onTextEdited: {
                                            studioWin.paletteQuery = text;
                                            studioWin.paletteSelIdx = 0;
                                        }
                                        Component.onCompleted: forceActiveFocus()
                                        Keys.onPressed: (ev) => {
                                            const cnt = studioWin.paletteItems.length;
                                            if (ev.key === Qt.Key_Escape) {
                                                studioWin.togglePalette();
                                                ev.accepted = true;
                                            } else if (ev.key === Qt.Key_Down && cnt > 0) {
                                                studioWin.paletteSelIdx = (studioWin.paletteSelIdx + 1) % cnt;
                                                palList.positionViewAtIndex(studioWin.paletteSelIdx, ListView.Contain);
                                                ev.accepted = true;
                                            } else if (ev.key === Qt.Key_Up && cnt > 0) {
                                                studioWin.paletteSelIdx = (studioWin.paletteSelIdx - 1 + cnt) % cnt;
                                                palList.positionViewAtIndex(studioWin.paletteSelIdx, ListView.Contain);
                                                ev.accepted = true;
                                            } else if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) && cnt > 0) {
                                                studioWin.runPaletteItem(studioWin.paletteItems[Math.min(studioWin.paletteSelIdx, cnt - 1)]);
                                                ev.accepted = true;
                                            }
                                        }
                                        Text {
                                            visible: palInput.text === ""
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "\uf002 Поиск студий, недавних файлов и команд…"
                                            textFormat: Text.PlainText
                                            color: Theme.uiTextDim
                                            opacity: 0.65
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 11
                                        }
                                    }
                                }

                                ListView {
                                    id: palList
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    reuseItems: true
                                    pixelAligned: true
                                    spacing: 3
                                    model: studioWin.paletteItems
                                    delegate: Rectangle {
                                        id: palRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSel: index === studioWin.paletteSelIdx
                                        width: ListView.view ? ListView.view.width : 520
                                        height: 36
                                        radius: Theme.uiRad(7)
                                        color: isSel
                                            ? Qt.alpha(Theme.uiAccent, 0.22)
                                            : (palRowM.containsMouse ? Qt.alpha(Theme.uiText, 0.06) : "transparent")
                                        border.width: isSel ? 1 : 0
                                        border.color: Theme.uiAccent

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10; anchors.rightMargin: 10
                                            spacing: 8

                                            Text {
                                                text: palRow.modelData.icon || "•"
                                                textFormat: Text.PlainText
                                                color: Theme.uiAccent
                                                font.family: Theme.uiFontMono
                                                font.pixelSize: 12
                                                Layout.preferredWidth: 18
                                                horizontalAlignment: Text.AlignHCenter
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: palRow.modelData.title || ""
                                                    textFormat: Text.PlainText
                                                    color: Theme.uiText
                                                    font.family: Theme.uiFontDisplay
                                                    font.pixelSize: 11
                                                    font.bold: palRow.isSel
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: palRow.modelData.subtitle || ""
                                                    textFormat: Text.PlainText
                                                    color: Theme.uiTextDim
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 9
                                                    elide: Text.ElideMiddle
                                                }
                                            }
                                            Rectangle {
                                                Layout.preferredHeight: 18
                                                Layout.preferredWidth: bdgTxt.implicitWidth + 10
                                                radius: Theme.uiRad(4)
                                                color: Qt.alpha(Theme.uiAccent, 0.14)
                                                Text {
                                                    id: bdgTxt
                                                    anchors.centerIn: parent
                                                    text: palRow.modelData.badge || ""
                                                    textFormat: Text.PlainText
                                                    color: Theme.uiAccent
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 8
                                                    font.bold: true
                                                }
                                            }
                                        }
                                        MouseArea {
                                            id: palRowM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: studioWin.paletteSelIdx = palRow.index
                                            onClicked: studioWin.runPaletteItem(palRow.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // --- HOTKEY HELP OVERLAY (F1 / ?, Lazy Loader) ---
                Loader {
                    id: helpLoader
                    active: studioWin.helpOpen
                    visible: active
                    anchors.fill: parent
                    z: 65
                    sourceComponent: Rectangle {
                        id: helpOverlay
                        readonly property var hk: studioWin.activeStudioHotkeys(StudioRouter.activeStudioId)
                        color: Qt.alpha(Theme.uiBg, 0.62)

                        MouseArea {
                            anchors.fill: parent
                            onClicked: studioWin.toggleHelp()
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(540, parent.width - 48)
                            height: Math.min(440, helpCol.implicitHeight + 28)
                            radius: Theme.uiRad(12)
                            color: Theme.uiCard
                            border.width: 1.5
                            border.color: Theme.uiAccent
                            clip: true

                            MouseArea { anchors.fill: parent }

                            Flickable {
                                anchors.fill: parent
                                anchors.margins: 14
                                contentHeight: helpCol.implicitHeight
                                clip: true

                                ColumnLayout {
                                    id: helpCol
                                    width: parent.width
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "ГОРЯЧИЕ КЛАВИШИ · " + (studioWin.activeMeta ? studioWin.activeMeta.name.toUpperCase() : "STUDIOS")
                                            textFormat: Text.PlainText
                                            color: Theme.uiAccent
                                            font.family: Theme.uiFontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            Layout.fillWidth: true
                                        }
                                        StudioButton_UX {
                                            implicitHeight: 22; hPad: 7; fontSize: 10; label: "×"
                                            onTriggered: studioWin.toggleHelp()
                                        }
                                    }

                                    Text {
                                        visible: helpOverlay.hk.spec.length > 0
                                        text: "АКТИВНАЯ СТУДИЯ"
                                        textFormat: Text.PlainText
                                        color: Theme.uiTextDim
                                        font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
                                    }

                                    Repeater {
                                        model: helpOverlay.hk.spec
                                        delegate: RowLayout {
                                            id: spRow
                                            required property var modelData
                                            Layout.fillWidth: true
                                            spacing: 10
                                            Rectangle {
                                                Layout.preferredWidth: 132; Layout.preferredHeight: 22; radius: Theme.uiRad(5)
                                                color: Qt.alpha(Theme.uiAccent, 0.14); border.width: 1; border.color: Qt.alpha(Theme.uiAccent, 0.4)
                                                Text { anchors.centerIn: parent; text: spRow.modelData.keys; textFormat: Text.PlainText; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true }
                                            }
                                            Text { Layout.fillWidth: true; text: spRow.modelData.desc; textFormat: Text.PlainText; color: Theme.uiText; font.family: Theme.uiFontDisplay; font.pixelSize: 11; elide: Text.ElideRight }
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.uiBorder }

                                    Text {
                                        text: "ОБЩИЕ (STUDIO SHELL)"
                                        textFormat: Text.PlainText
                                        color: Theme.uiTextDim
                                        font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
                                    }

                                    Repeater {
                                        model: helpOverlay.hk.common
                                        delegate: RowLayout {
                                            id: cmRow
                                            required property var modelData
                                            Layout.fillWidth: true
                                            spacing: 10
                                            Rectangle {
                                                Layout.preferredWidth: 132; Layout.preferredHeight: 22; radius: Theme.uiRad(5)
                                                color: Qt.alpha(Theme.uiBg, 0.8); border.width: 1; border.color: Theme.uiBorder
                                                Text { anchors.centerIn: parent; text: cmRow.modelData.keys; textFormat: Text.PlainText; color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true }
                                            }
                                            Text { Layout.fillWidth: true; text: cmRow.modelData.desc; textFormat: Text.PlainText; color: Theme.uiTextDim; font.family: Theme.uiFontDisplay; font.pixelSize: 11; elide: Text.ElideRight }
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
}
