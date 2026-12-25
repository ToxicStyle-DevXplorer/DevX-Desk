// =========================================================================
// [Studio] WIDGET EDITOR — Visual Desktop Widget Constructor for DevX-Desk
// - Snap-to-grid (8/16 px), live Dark/Light/Live theme preview switcher
// - Elements: Clock/Date, Text/Command (array args + pollMs + jsonField),
//   Ring/Arc Meter, Progress Bar, Icon/Glyph, Container/Group
// - Semantic Theme.qml token bindings (auto-recolors on theme switch)
// - Dual Export: *.widget.json (rendered by CustomWidgetRenderer) AND
//   validated standalone *.qml (WidgetQmlValidator.js + Open in CodeEditor)
// - Pin directly to DesktopWidgets (widgets.json + IPC widgets reload)
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Widgets"
import "WidgetQmlValidator.js" as Validator

Item {
    id: weRoot
    anchors.fill: parent

    readonly property string renderHelper: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_render_helper"
    readonly property string widgetsHelper: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_helper"
    readonly property string customDir: Quickshell.env("HOME") + "/.config/quickshell/components/Widgets/Custom"
    readonly property string activePath: StudioRouter.activePath

    // --- Widget Spec State ---
    property var widgetSpec: ({
        name: "DevX Telemetry Card",
        width: 288,
        height: 152,
        grid: 8,
        radius: 18,
        opacity: 0.94,
        borderWidth: 1,
        bgToken: "uiCard",
        borderToken: "uiBorder",
        elements: [
            { id: "el_1", type: "icon",  x: 16, y: 16, w: 32, h: 32, glyph: "\uf2db", colorToken: "uiAccent", fontSize: 18, opacity: 1.0 },
            { id: "el_2", type: "clock", x: 56, y: 16, w: 120, h: 32, format: "HH:mm", colorToken: "uiText", fontSize: 22, weight: "bold", align: "left", opacity: 1.0 },
            { id: "el_3", type: "text",  x: 16, y: 56, w: 160, h: 24, text: "DEVX // SYSTEM", colorToken: "uiTextDim", fontSize: 11, weight: "medium", align: "left", opacity: 0.9, cmdArgs: [], pollMs: 5000, jsonField: "" },
            { id: "el_4", type: "bar",   x: 16, y: 92, w: 160, h: 10, metric: "battery", value: 0.76, colorToken: "uiAccent", opacity: 1.0 },
            { id: "el_5", type: "ring",  x: 200, y: 32, w: 72, h: 72, metric: "ram", value: 0.48, colorToken: "uiAccent", opacity: 1.0 }
        ]
    })

    property int selectedElIdx: 0
    readonly property var selectedEl: (widgetSpec && Array.isArray(widgetSpec.elements) && selectedElIdx >= 0 && selectedElIdx < widgetSpec.elements.length)
                                      ? widgetSpec.elements[selectedElIdx] : null

    property int snapStep: 8              // 8 | 16
    property string previewTheme: "live"  // "live" | "dark" | "light"
    property bool runPreviewCommands: false
    property string lastExportedQmlPath: ""
    property string lastSavedJsonPath: ""
    property string validationError: ""
    property string statusMsg: ""
    property bool statusIsErr: false

    // --- Undo / Redo & Glyph Picker State ---
    property var undoStack: []
    property var redoStack: []
    property bool glyphPickerOpen: false

    readonly property var quickGlyphs: [
        { g: "\uf2db", name: "CPU" },      { g: "\uf538", name: "RAM" },
        { g: "\uf240", name: "Battery" },  { g: "\uf017", name: "Clock" },
        { g: "\uf073", name: "Calendar" }, { g: "\uf185", name: "Sun" },
        { g: "\uf0c2", name: "Cloud" },    { g: "\uf0e9", name: "Rain" },
        { g: "\uf1eb", name: "Wi-Fi" },    { g: "\uf293", name: "BT" },
        { g: "\uf028", name: "Audio" },    { g: "\uf001", name: "Music" },
        { g: "\uf120", name: "Term" },     { g: "\uf121", name: "Code" },
        { g: "\uf07b", name: "Folder" },   { g: "\uf126", name: "Git" },
        { g: "\uf004", name: "Heart" },    { g: "\uf005", name: "Star" },
        { g: "\uf0e7", name: "Bolt" },     { g: "\uf06d", name: "Fire" },
        { g: "\uf023", name: "Lock" },     { g: "\uf0f3", name: "Bell" },
        { g: "\uf135", name: "Rocket" },   { g: "\uf013", name: "Gear" }
    ]

    readonly property var starterPresets: [
        {
            id: "minimal_clock",
            label: "Часы",
            spec: {
                name: "Minimal Clock",
                width: 240, height: 112, grid: 8, radius: 18, opacity: 0.94, borderWidth: 1,
                bgToken: "uiCard", borderToken: "uiBorder",
                elements: [
                    { id: "mc_1", type: "clock", x: 16, y: 16, w: 208, h: 48, format: "HH:mm", colorToken: "uiText", fontSize: 36, weight: "bold", align: "center", opacity: 1.0 },
                    { id: "mc_2", type: "clock", x: 16, y: 68, w: 208, h: 24, format: "ddd, dd MMM", colorToken: "uiAccent", fontSize: 12, weight: "medium", align: "center", opacity: 0.95 }
                ]
            }
        },
        {
            id: "sys_monitor",
            label: "Монитор",
            spec: {
                name: "System Monitor",
                width: 304, height: 152, grid: 8, radius: 18, opacity: 0.94, borderWidth: 1,
                bgToken: "uiCard", borderToken: "uiBorder",
                elements: [
                    { id: "sm_1", type: "icon",  x: 16,  y: 16, w: 24, h: 24, glyph: "\uf2db", colorToken: "uiAccent", fontSize: 15, opacity: 1.0 },
                    { id: "sm_2", type: "text",  x: 48,  y: 16, w: 160, h: 24, text: "SYSTEM TELEMETRY", colorToken: "uiText", fontSize: 11, weight: "bold", align: "left", opacity: 1.0, cmdArgs: [], pollMs: 5000, jsonField: "" },
                    { id: "sm_3", type: "ring",  x: 16,  y: 48, w: 72, h: 72, metric: "cpu", value: 0.34, colorToken: "uiAccent", opacity: 1.0 },
                    { id: "sm_4", type: "ring",  x: 112, y: 48, w: 72, h: 72, metric: "ram", value: 0.58, colorToken: "uiSuccess", opacity: 1.0 },
                    { id: "sm_5", type: "ring",  x: 208, y: 48, w: 72, h: 72, metric: "battery", value: 0.82, colorToken: "uiWarning", opacity: 1.0 },
                    { id: "sm_6", type: "bar",   x: 16,  y: 128, w: 272, h: 8, metric: "battery", value: 0.82, colorToken: "uiAccent", opacity: 1.0 }
                ]
            }
        },
        {
            id: "weather_status",
            label: "Статус",
            spec: {
                name: "Weather & Status",
                width: 272, height: 128, grid: 8, radius: 18, opacity: 0.94, borderWidth: 1,
                bgToken: "uiCard", borderToken: "uiBorder",
                elements: [
                    { id: "ws_1", type: "icon",  x: 16, y: 16, w: 40, h: 40, glyph: "\uf185", colorToken: "uiWarning", fontSize: 26, opacity: 1.0 },
                    { id: "ws_2", type: "text",  x: 64, y: 16, w: 112, h: 28, text: "22°C · Clear", colorToken: "uiText", fontSize: 15, weight: "bold", align: "left", opacity: 1.0, cmdArgs: [], pollMs: 5000, jsonField: "" },
                    { id: "ws_3", type: "clock", x: 184, y: 16, w: 72, h: 24, format: "HH:mm", colorToken: "uiAccent", fontSize: 14, weight: "bold", align: "right", opacity: 1.0 },
                    { id: "ws_4", type: "text",  x: 64, y: 44, w: 192, h: 20, text: "DEVX WORKSTATION · ONLINE", colorToken: "uiTextDim", fontSize: 10, weight: "medium", align: "left", opacity: 0.9, cmdArgs: [], pollMs: 5000, jsonField: "" },
                    { id: "ws_5", type: "bar",   x: 16, y: 88, w: 240, h: 10, metric: "volume", value: 0.65, colorToken: "uiAccent", opacity: 1.0 }
                ]
            }
        }
    ]

    readonly property var colorTokens: ["uiText", "uiTextDim", "uiAccent", "uiOnAccent", "uiBg", "uiCard", "uiElevated", "uiBorder", "uiSuccess", "uiWarning", "uiDanger", "transparent"]
    readonly property var fontChoices: {
        let base = [Theme.uiFontDisplay, Theme.uiFontMono];
        let installed = EditorService.installedMonoFonts || [];
        for (let i = 0; i < installed.length; i++) {
            if (base.indexOf(installed[i]) === -1) base.push(installed[i]);
        }
        return base;
    }

    function showStatus(msg, isErr) {
        statusMsg = msg || "";
        statusIsErr = !!isErr;
        if (msg) statusTimer.restart();
    }

    Timer {
        id: statusTimer
        interval: 4000
        repeat: false
        onTriggered: { weRoot.statusMsg = ""; weRoot.statusIsErr = false; }
    }

    function _pushUndo() {
        let u = undoStack.slice();
        u.push(JSON.stringify(widgetSpec));
        if (u.length > 40) u.shift();
        undoStack = u;
        redoStack = [];
    }

    function undoAction() {
        if (undoStack.length === 0) return;
        let u = undoStack.slice();
        let prev = u.pop();
        undoStack = u;
        let r = redoStack.slice();
        r.push(JSON.stringify(widgetSpec));
        redoStack = r;
        try {
            let d = JSON.parse(prev);
            widgetSpec = d;
            if (selectedElIdx >= (d.elements ? d.elements.length : 0)) {
                selectedElIdx = (d.elements ? d.elements.length : 0) - 1;
            }
            StudioRouter.activeDirty = true;
        } catch (e) {}
    }

    function redoAction() {
        if (redoStack.length === 0) return;
        let r = redoStack.slice();
        let next = r.pop();
        redoStack = r;
        let u = undoStack.slice();
        u.push(JSON.stringify(widgetSpec));
        undoStack = u;
        try {
            let d = JSON.parse(next);
            widgetSpec = d;
            if (selectedElIdx >= (d.elements ? d.elements.length : 0)) {
                selectedElIdx = (d.elements ? d.elements.length : 0) - 1;
            }
            StudioRouter.activeDirty = true;
        } catch (e) {}
    }

    function mutateSpec(fn) {
        _pushUndo();
        let copy = JSON.parse(JSON.stringify(widgetSpec));
        fn(copy);
        widgetSpec = copy;
        StudioRouter.activeDirty = true;
    }

    function loadPreset(presetObj) {
        if (!presetObj || !presetObj.spec) return;
        _pushUndo();
        widgetSpec = JSON.parse(JSON.stringify(presetObj.spec));
        selectedElIdx = (widgetSpec.elements && widgetSpec.elements.length > 0) ? 0 : -1;
        glyphPickerOpen = false;
        StudioRouter.activeDirty = true;
        showStatus("Загружен пресет: " + presetObj.label, false);
    }

    function duplicateSelectedElement() {
        if (selectedElIdx < 0 || !widgetSpec || !Array.isArray(widgetSpec.elements) || selectedElIdx >= widgetSpec.elements.length) return;
        let idx = selectedElIdx;
        mutateSpec((sp) => {
            let clone = JSON.parse(JSON.stringify(sp.elements[idx]));
            clone.id = "el_" + (Date.now() % 100000) + "_" + sp.elements.length;
            clone.x = Math.min(Math.max(0, (sp.width || 288) - (clone.w || 32)), (Number(clone.x) || 0) + snapStep);
            clone.y = Math.min(Math.max(0, (sp.height || 152) - (clone.h || 24)), (Number(clone.y) || 0) + snapStep);
            sp.elements.splice(idx + 1, 0, clone);
        });
        selectedElIdx = idx + 1;
        showStatus("Элемент дублирован", false);
    }

    function moveLayer(idx, delta) {
        if (!widgetSpec || !Array.isArray(widgetSpec.elements)) return;
        let target = idx + delta;
        if (idx < 0 || target < 0 || idx >= widgetSpec.elements.length || target >= widgetSpec.elements.length) return;
        mutateSpec((sp) => {
            let tmp = sp.elements[idx];
            sp.elements[idx] = sp.elements[target];
            sp.elements[target] = tmp;
        });
        selectedElIdx = target;
    }

    function alignSelected(mode) {
        if (!selectedEl) return;
        const cw = Math.max(80, Math.round(Number(widgetSpec.width) || 288));
        const ch = Math.max(60, Math.round(Number(widgetSpec.height) || 152));
        const ew = Math.max(16, Math.round(Number(selectedEl.w) || 100));
        const eh = Math.max(8, Math.round(Number(selectedEl.h) || 32));
        const pad = snapStep;
        if (mode === "left") updateSel("x", pad);
        else if (mode === "centerX") updateSel("x", Math.max(0, Math.round((cw - ew) * 0.5)));
        else if (mode === "right") updateSel("x", Math.max(0, cw - ew - pad));
        else if (mode === "top") updateSel("y", pad);
        else if (mode === "centerY") updateSel("y", Math.max(0, Math.round((ch - eh) * 0.5)));
        else if (mode === "bottom") updateSel("y", Math.max(0, ch - eh - pad));
    }

    function snapVal(v) {
        return Math.max(0, Math.round(v / snapStep) * snapStep);
    }

    function addElement(elType) {
        mutateSpec((sp) => {
            let els = sp.elements || [];
            let id = "el_" + (Date.now() % 100000) + "_" + els.length;
            let base = { id: id, type: elType, x: 16, y: 16, w: 128, h: 32, radius: 10, padding: 0, opacity: 1.0, borderWidth: 1, colorToken: "uiText", bgToken: "uiElevated", borderToken: "uiBorder", fontSize: 14, weight: "medium", align: "left", fontFamily: "" };
            if (elType === "clock") { base.format = "HH:mm"; base.fontSize = 24; base.weight = "bold"; base.h = 36; }
            else if (elType === "text") { base.text = "Label"; base.cmdArgs = []; base.pollMs = 5000; base.jsonField = ""; }
            else if (elType === "ring") { base.w = 64; base.h = 64; base.metric = "battery"; base.value = 0.72; base.colorToken = "uiAccent"; }
            else if (elType === "bar") { base.w = 160; base.h = 10; base.metric = "volume"; base.value = 0.65; base.colorToken = "uiAccent"; }
            else if (elType === "icon") { base.w = 32; base.h = 32; base.glyph = "\uf005"; base.fontSize = 18; base.colorToken = "uiAccent"; }
            else if (elType === "container") { base.w = 144; base.h = 72; base.bgToken = "uiElevated"; }
            els.push(base);
            sp.elements = els;
        });
        selectedElIdx = widgetSpec.elements.length - 1;
    }

    function removeSelectedElement() {
        if (selectedElIdx < 0 || selectedElIdx >= widgetSpec.elements.length) return;
        let idx = selectedElIdx;
        mutateSpec((sp) => sp.elements.splice(idx, 1));
        selectedElIdx = Math.min(idx, widgetSpec.elements.length - 1);
    }

    Component.onDestruction: {
        statusTimer.stop();
    }

    function updateSel(field, val, explicitIdx) {
        let idx = (explicitIdx !== undefined && explicitIdx >= 0) ? explicitIdx : selectedElIdx;
        if (idx < 0 || !widgetSpec || !Array.isArray(widgetSpec.elements) || idx >= widgetSpec.elements.length) return;
        mutateSpec((sp) => {
            if (sp.elements && sp.elements[idx]) sp.elements[idx][field] = val;
        });
    }

    function cycleToken(curTok) {
        let i = colorTokens.indexOf(curTok);
        return colorTokens[(i + 1) % colorTokens.length];
    }

    function saveWidgetJson() {
        let slug = (widgetSpec.name || "custom_widget").toLowerCase().replace(/[^a-z0-9_-]+/g, "_");
        let targetP = (activePath && activePath.toLowerCase().endsWith(".widget.json"))
            ? activePath
            : (customDir + "/" + slug + ".widget.json");
        let payload = JSON.stringify(widgetSpec, null, 2) + "\n";
        saveJsonProc.targetPath = targetP;
        saveJsonProc.pendingContent = payload;
        saveJsonProc.command = [renderHelper, "--write-text-stdin", targetP];
        saveJsonProc.running = false;
        saveJsonProc.stdinEnabled = true;
        saveJsonProc.running = true;
    }

    function exportStandaloneQml() {
        let qmlSrc = Validator.generateStandaloneQml(widgetSpec);
        let check = Validator.validateQmlSource(qmlSrc);
        if (!check.ok) {
            validationError = check.errors.join("; ");
            showStatus("Валидация QML провалена: " + validationError, true);
            return;
        }
        validationError = "";
        let pascal = (widgetSpec.name || "CustomWidget").replace(/[^a-zA-Z0-9]+/g, " ").trim().split(/\s+/).map(w => w.charAt(0).toUpperCase() + w.slice(1)).join("") || "CustomWidget";
        let targetP = customDir + "/" + pascal + "Widget.qml";
        exportQmlProc.targetPath = targetP;
        exportQmlProc.pendingContent = qmlSrc;
        exportQmlProc.command = [renderHelper, "--write-text-stdin", targetP];
        exportQmlProc.running = false;
        exportQmlProc.stdinEnabled = true;
        exportQmlProc.running = true;
    }

    function pinCurrentWidgetToDesktop() {
        let jsonP = lastSavedJsonPath || (activePath && activePath.toLowerCase().endsWith(".widget.json") ? activePath : "");
        if (!jsonP) {
            // Save JSON first, then pin
            pinAfterSave = true;
            saveWidgetJson();
            return;
        }
        // Single locked read-modify-write inside native widgets_helper (dedups custom_json by specPath)
        pinProc.pendingPayload = JSON.stringify({
            id: "wc_" + Date.now(),
            type: "custom_json",
            specPath: jsonP,
            x: 120,
            y: 120,
            scale: 1.0,
            opacity: 0.94,
            styleMode: "auto",
            allowCommands: weRoot.runPreviewCommands
        });
        pinProc.command = [widgetsHelper, "--add-widget-stdin"];
        pinProc.running = false;
        pinProc.stdinEnabled = true;
        pinProc.running = true;
    }

    property bool pinAfterSave: false

    function initFromRouter() {
        validationError = "";
        runPreviewCommands = false;
        undoStack = [];
        redoStack = [];
        glyphPickerOpen = false;
        if (activePath && activePath.toLowerCase().endsWith(".widget.json")) {
            lastSavedJsonPath = activePath;
        }
    }

    onActivePathChanged: initFromRouter()
    Component.onCompleted: initFromRouter()

    FileView {
        id: specFileView
        path: (weRoot.activePath && weRoot.activePath.toLowerCase().endsWith(".widget.json")) ? weRoot.activePath : ""
        blockLoading: false
        onLoaded: {
            try {
                let d = JSON.parse((text() || "").trim() || "{}");
                if (d && Array.isArray(d.elements)) {
                    weRoot.widgetSpec = d;
                    weRoot.selectedElIdx = d.elements.length > 0 ? 0 : -1;
                    StudioRouter.activeDirty = false;
                }
            } catch (e) {}
        }
    }

    Process {
        id: saveJsonProc
        property string targetPath: ""
        property string pendingContent: ""
        stdinEnabled: true
        onStarted: {
            write(pendingContent);
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) {
                        StudioRouter.activeDirty = false;
                        weRoot.lastSavedJsonPath = res.path || saveJsonProc.targetPath;
                        if (StudioRouter.activePath === "") {
                            StudioRouter.activePath = weRoot.lastSavedJsonPath;
                            StudioRouter.recordRecent("WidgetEditor", weRoot.lastSavedJsonPath);
                        }
                        weRoot.showStatus("Сохранён JSON-пресет: " + StudioRouter.shortenPath(weRoot.lastSavedJsonPath), false);
                        if (weRoot.pinAfterSave) {
                            weRoot.pinAfterSave = false;
                            weRoot.pinCurrentWidgetToDesktop();
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: exportQmlProc
        property string targetPath: ""
        property string pendingContent: ""
        stdinEnabled: true
        onStarted: {
            write(pendingContent);
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) {
                        weRoot.lastExportedQmlPath = res.path || exportQmlProc.targetPath;
                        weRoot.showStatus("Экспортирован QML (валидация OK): " + StudioRouter.shortenPath(weRoot.lastExportedQmlPath), false);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: pinProc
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
                        Quickshell.execDetached(["quickshell", "ipc", "call", "widgets", "reload"]);
                        weRoot.showStatus("Виджет добавлен на рабочий стол (DesktopWidgets перезагружен)", false);
                    }
                } catch (e) {}
            }
        }
    }

    Connections {
        target: StudioRouter
        function onSaveActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "WidgetEditor") weRoot.saveWidgetJson();
        }
        function onUndoActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "WidgetEditor") weRoot.undoAction();
        }
        function onRedoActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "WidgetEditor") weRoot.redoAction();
        }
        function onDuplicateActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "WidgetEditor") weRoot.duplicateSelectedElement();
        }
    }

    // =========================================================================
    // MAIN UI LAYOUT
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // 1. Top Toolbar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            color: Qt.alpha(Theme.uiCard, 0.68)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                spacing: 6

                StudioButton_UX {
                    label: "Сетка: " + weRoot.snapStep + "px"
                    mono: true
                    compact: true
                    onTriggered: weRoot.snapStep = (weRoot.snapStep === 8 ? 16 : 8)
                }

                // Live / Dark / Light Theme Preview Switcher (iOS spring segmented bar)
                StudioSegmentedBar_UX {
                    Layout.preferredWidth: 196
                    items: [
                        { value: "live",  label: "Live Theme" },
                        { value: "dark",  label: "Dark" },
                        { value: "light", label: "Light" }
                    ]
                    currentValue: weRoot.previewTheme
                    onSelected: (v) => { weRoot.previewTheme = v; }
                }

                StudioButton_UX {
                    label: weRoot.runPreviewCommands ? "Cmd: ON" : "Cmd: OFF (safe)"
                    primary: weRoot.runPreviewCommands
                    mono: true
                    compact: true
                    onTriggered: weRoot.runPreviewCommands = !weRoot.runPreviewCommands
                }

                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 20; color: Theme.uiBorder }

                // 3 Starter Presets
                Repeater {
                    model: weRoot.starterPresets
                    delegate: StudioButton_UX {
                        required property var modelData
                        compact: true
                        label: modelData.label
                        onTriggered: weRoot.loadPreset(modelData)
                    }
                }

                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 20; color: Theme.uiBorder }

                StudioButton_UX {
                    label: "↶"
                    mono: true; compact: true
                    enabled: weRoot.undoStack.length > 0
                    onTriggered: weRoot.undoAction()
                }
                StudioButton_UX {
                    label: "↷"
                    mono: true; compact: true
                    enabled: weRoot.redoStack.length > 0
                    onTriggered: weRoot.redoAction()
                }

                Item { Layout.fillWidth: true }

                StudioButton_UX { label: "Сохранить JSON"; compact: true; onTriggered: weRoot.saveWidgetJson() }
                StudioButton_UX { label: "На рабочий стол"; primary: true; compact: true; onTriggered: weRoot.pinCurrentWidgetToDesktop() }
                StudioButton_UX { label: "Экспорт .qml"; compact: true; onTriggered: weRoot.exportStandaloneQml() }
                StudioButton_UX {
                    visible: weRoot.lastExportedQmlPath !== ""
                    label: "Открыть в CodeEditor"
                    compact: true
                    onTriggered: {
                        StudioRouter.visible = false;
                        EditorService.openFile(weRoot.lastExportedQmlPath, 0);
                    }
                }
            }
        }

        // 2. Main Split: Left Palette & Layers | Center Snap Canvas | Right Property Inspector
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // LEFT PALETTE & LAYERS
            Rectangle {
                Layout.preferredWidth: 192
                Layout.fillHeight: true
                color: Qt.alpha(Theme.uiCard, 0.72)
                Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: Theme.uiBorder }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 8

                    Text { text: "ДОБАВИТЬ ЭЛЕМЕНТ"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 4; rowSpacing: 4
                        StudioButton_UX { Layout.fillWidth: true; compact: true; label: "Clock/Date"; onTriggered: weRoot.addElement("clock") }
                        StudioButton_UX { Layout.fillWidth: true; compact: true; label: "Text/Cmd";   onTriggered: weRoot.addElement("text") }
                        StudioButton_UX { Layout.fillWidth: true; compact: true; label: "Ring Meter"; onTriggered: weRoot.addElement("ring") }
                        StudioButton_UX { Layout.fillWidth: true; compact: true; label: "Progress";   onTriggered: weRoot.addElement("bar") }
                        StudioButton_UX { Layout.fillWidth: true; compact: true; label: "Icon/Glyph"; onTriggered: weRoot.addElement("icon") }
                        StudioButton_UX { Layout.fillWidth: true; compact: true; label: "Container";  onTriggered: weRoot.addElement("container") }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { Layout.fillWidth: true; text: "СЛОИ (" + (weRoot.widgetSpec.elements ? weRoot.widgetSpec.elements.length : 0) + ")"; textFormat: Text.PlainText; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true }
                        StudioButton_UX {
                            compact: true; mono: true; hPad: 5; label: "↑"
                            enabled: weRoot.selectedElIdx > 0
                            onTriggered: weRoot.moveLayer(weRoot.selectedElIdx, -1)
                        }
                        StudioButton_UX {
                            compact: true; mono: true; hPad: 5; label: "↓"
                            enabled: weRoot.selectedElIdx >= 0 && weRoot.widgetSpec.elements && weRoot.selectedElIdx < weRoot.widgetSpec.elements.length - 1
                            onTriggered: weRoot.moveLayer(weRoot.selectedElIdx, 1)
                        }
                        StudioButton_UX {
                            compact: true; mono: true; hPad: 5; label: "⧉"
                            enabled: weRoot.selectedEl !== null
                            onTriggered: weRoot.duplicateSelectedElement()
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        reuseItems: true
                        pixelAligned: true
                        spacing: 3
                        model: weRoot.widgetSpec.elements || []
                        delegate: Rectangle {
                            id: layRow
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === weRoot.selectedElIdx
                            width: ListView.view ? ListView.view.width : 176
                            height: 26
                            radius: Theme.uiRad(6)
                            color: isSel ? Qt.alpha(Theme.uiAccent, 0.22) : Qt.alpha(Theme.uiBg, 0.45)
                            border.width: isSel ? 1 : 0; border.color: Theme.uiAccent

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6
                                Text {
                                    Layout.fillWidth: true
                                    text: (layRow.modelData.type || "el").toUpperCase() + " · " + (layRow.modelData.text || layRow.modelData.format || layRow.modelData.metric || layRow.modelData.glyph || layRow.modelData.id)
                                    color: layRow.isSel ? Theme.uiAccent : Theme.uiText
                                    font.family: Theme.uiFontMono; font.pixelSize: 9; elide: Text.ElideRight
                                }
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: weRoot.selectedElIdx = layRow.index
                            }
                        }
                    }
                }
            }

            // CENTER STAGE: Desktop Backdrop + Dotted Snap Grid + Live CustomWidgetRenderer + Interactive Handles
            Rectangle {
                id: previewStage
                Layout.fillWidth: true
                Layout.fillHeight: true
                readonly property bool stageDark: weRoot.previewTheme === "live" ? Theme.uiIsDark : (weRoot.previewTheme === "dark")
                color: stageDark ? "#0b0d13" : "#e6e4de"
                clip: true

                // Subtle simulated wallpaper gradient + snap dot grid (GPU cached)
                Canvas {
                    id: stageBgCanvas
                    anchors.fill: parent
                    renderStrategy: Canvas.Cooperative
                    layer.enabled: true
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        let g = ctx.createLinearGradient(0, 0, width, height);
                        if (previewStage.stageDark) {
                            g.addColorStop(0, "#0d1018");
                            g.addColorStop(1, "#181525");
                        } else {
                            g.addColorStop(0, "#edeae4");
                            g.addColorStop(1, "#dfe3ec");
                        }
                        ctx.fillStyle = g;
                        ctx.fillRect(0, 0, width, height);
                        ctx.fillStyle = previewStage.stageDark ? "rgba(255,255,255,0.08)" : "rgba(0,0,0,0.08)";
                        let st = weRoot.snapStep;
                        for (let x = st; x < width; x += st * 2) {
                            for (let y = st; y < height; y += st * 2) {
                                ctx.fillRect(x, y, 1.5, 1.5);
                            }
                        }
                    }
                    Connections {
                        target: weRoot
                        function onPreviewThemeChanged() { stageBgCanvas.requestPaint(); }
                        function onSnapStepChanged() { stageBgCanvas.requestPaint(); }
                    }
                    Connections {
                        target: Theme
                        function onUiIsDarkChanged() { if (weRoot.previewTheme === "live") stageBgCanvas.requestPaint(); }
                    }
                }

                // Centered Interactive Widget Frame
                Item {
                    id: widgetFrame
                    anchors.centerIn: parent
                    width: Math.max(80, Math.round(Number(weRoot.widgetSpec.width) || 288))
                    height: Math.max(60, Math.round(Number(weRoot.widgetSpec.height) || 152))

                    // Live Widget Renderer (exact same component DesktopWidgets.qml uses!)
                    CustomWidgetRenderer {
                        anchors.fill: parent
                        widgetSpec: weRoot.widgetSpec
                        previewThemeMode: weRoot.previewTheme
                        allowCommands: weRoot.runPreviewCommands
                    }

                    // Interactive Drag & Resize Selection Overlays for each element
                    Repeater {
                        model: weRoot.widgetSpec.elements || []
                        delegate: Rectangle {
                            id: elOverlay
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === weRoot.selectedElIdx

                            x: Math.round(Number(modelData.x) || 0)
                            y: Math.round(Number(modelData.y) || 0)
                            width: Math.max(16, Math.round(Number(modelData.w) || 120))
                            height: Math.max(16, Math.round(Number(modelData.h) || 32))
                            color: "transparent"
                            border.width: isSel ? 1.5 : (elM.containsMouse ? 1 : 0)
                            border.color: isSel ? Theme.uiAccent : Qt.alpha(Theme.uiAccent, 0.45)
                            z: isSel ? 20 : 10

                            MouseArea {
                                id: elM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                property real sx: 0
                                property real sy: 0
                                property int origX: 0
                                property int origY: 0
                                property bool moved: false
                                onPressed: (m) => {
                                    weRoot.selectedElIdx = elOverlay.index;
                                    let pt = mapToItem(widgetFrame, m.x, m.y);
                                    sx = pt.x; sy = pt.y;
                                    origX = elOverlay.x; origY = elOverlay.y;
                                    moved = false;
                                }
                                onPositionChanged: (m) => {
                                    if (!pressed) return;
                                    let pt = mapToItem(widgetFrame, m.x, m.y);
                                    let nx = weRoot.snapVal(origX + (pt.x - sx));
                                    let ny = weRoot.snapVal(origY + (pt.y - sy));
                                    if (nx !== elOverlay.x || ny !== elOverlay.y) {
                                        elOverlay.x = nx;
                                        elOverlay.y = ny;
                                        moved = true;
                                    }
                                }
                                onReleased: {
                                    if (!moved) return;
                                    let nx = elOverlay.x;
                                    let ny = elOverlay.y;
                                    let idx = elOverlay.index;
                                    weRoot.mutateSpec((sp) => {
                                        if (sp.elements && sp.elements[idx]) {
                                            sp.elements[idx].x = nx;
                                            sp.elements[idx].y = ny;
                                        }
                                    });
                                }
                            }

                            // Bottom-right Resize Handle
                            Rectangle {
                                visible: elOverlay.isSel
                                anchors.right: parent.right; anchors.bottom: parent.bottom
                                anchors.margins: -4
                                width: 10; height: 10; radius: 3
                                color: Theme.uiAccent
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -4
                                    cursorShape: Qt.SizeFDiagCursor
                                    property real sx: 0
                                    property real sy: 0
                                    property int origW: 0
                                    property int origH: 0
                                    property bool resized: false
                                    onPressed: (m) => {
                                        let pt = mapToItem(widgetFrame, m.x, m.y);
                                        sx = pt.x; sy = pt.y;
                                        origW = elOverlay.width; origH = elOverlay.height;
                                        resized = false;
                                    }
                                    onPositionChanged: (m) => {
                                        if (!pressed) return;
                                        let pt = mapToItem(widgetFrame, m.x, m.y);
                                        let nw = Math.max(16, weRoot.snapVal(origW + (pt.x - sx)));
                                        let nh = Math.max(8, weRoot.snapVal(origH + (pt.y - sy)));
                                        if (nw !== elOverlay.width || nh !== elOverlay.height) {
                                            elOverlay.width = nw;
                                            elOverlay.height = nh;
                                            resized = true;
                                        }
                                    }
                                    onReleased: {
                                        if (!resized) return;
                                        let nw = elOverlay.width;
                                        let nh = elOverlay.height;
                                        let idx = elOverlay.index;
                                        weRoot.mutateSpec((sp) => {
                                            if (sp.elements && sp.elements[idx]) {
                                                sp.elements[idx].w = nw;
                                                sp.elements[idx].h = nh;
                                            }
                                        });
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // RIGHT PROPERTY INSPECTOR
            Rectangle {
                Layout.preferredWidth: 310
                Layout.fillHeight: true
                color: Qt.alpha(Theme.uiCard, 0.85)
                Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: Theme.uiBorder }

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 10
                    contentHeight: inspCol.implicitHeight + 20
                    clip: true

                    ColumnLayout {
                        id: inspCol
                        width: parent.width
                        spacing: 8

                        // Widget Canvas Properties
                        Text { text: "КАРТОЧКА ВИДЖЕТА"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true }

                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            Text { Layout.preferredWidth: 54; text: "Имя"; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 9 }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 24; radius: Theme.uiRad(5)
                                color: Qt.alpha(Theme.uiBg, 0.78); border.width: 1; border.color: nameIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                                TextInput {
                                    id: nameIn
                                    anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                                    verticalAlignment: Text.AlignVCenter
                                    text: weRoot.widgetSpec.name || ""
                                    color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                    selectByMouse: true; clip: true
                                    onEditingFinished: weRoot.mutateSpec(sp => sp.name = text)
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: [
                                    { label: "W", key: "width",  step: 16, min: 96 },
                                    { label: "H", key: "height", step: 16, min: 64 },
                                    { label: "R", key: "radius", step: 2,  min: 0  }
                                ]
                                delegate: Rectangle {
                                    id: cardNum
                                    required property var modelData
                                    Layout.fillWidth: true; Layout.preferredHeight: 24; radius: Theme.uiRad(5)
                                    color: Qt.alpha(Theme.uiBg, 0.72); border.width: 1; border.color: Theme.uiBorder
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 4; spacing: 3
                                        Text { text: cardNum.modelData.label; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 9 }
                                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: String(Math.round(Number(weRoot.widgetSpec[cardNum.modelData.key]) || 0)); color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true }
                                        Text { text: "−"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: weRoot.mutateSpec(sp => sp[cardNum.modelData.key] = Math.max(cardNum.modelData.min, Math.round(sp[cardNum.modelData.key] - cardNum.modelData.step))) } }
                                        Text { text: "+"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: weRoot.mutateSpec(sp => sp[cardNum.modelData.key] = Math.max(cardNum.modelData.min, Math.round(sp[cardNum.modelData.key] + cardNum.modelData.step))) } }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            StudioButton_UX { Layout.fillWidth: true; compact: true; label: "Фон: " + (weRoot.widgetSpec.bgToken || "uiCard"); mono: true; onTriggered: weRoot.mutateSpec(sp => sp.bgToken = weRoot.cycleToken(sp.bgToken)) }
                            StudioButton_UX { Layout.fillWidth: true; compact: true; label: "Борд: " + (weRoot.widgetSpec.borderToken || "uiBorder"); mono: true; onTriggered: weRoot.mutateSpec(sp => sp.borderToken = weRoot.cycleToken(sp.borderToken)) }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.uiBorder }

                        // Selected Element Properties
                        RowLayout {
                            visible: weRoot.selectedEl !== null
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                text: "ЭЛЕМЕНТ: " + (weRoot.selectedEl ? weRoot.selectedEl.type.toUpperCase() : "")
                                textFormat: Text.PlainText
                                color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            StudioButton_UX { label: "Дубл."; compact: true; onTriggered: weRoot.duplicateSelectedElement() }
                            StudioButton_UX { label: "Удалить"; danger: true; compact: true; onTriggered: weRoot.removeSelectedElement() }
                        }

                        ColumnLayout {
                            visible: weRoot.selectedEl !== null
                            Layout.fillWidth: true
                            spacing: 6

                            // Quick Alignment Buttons (Left / CenterX / Right | Top / CenterY / Bottom)
                            RowLayout {
                                Layout.fillWidth: true; spacing: 3
                                Repeater {
                                    model: [
                                        { mode: "left",    label: "⟸" },
                                        { mode: "centerX", label: "⇔" },
                                        { mode: "right",   label: "⟹" },
                                        { mode: "top",     label: "⟰" },
                                        { mode: "centerY", label: "⇕" },
                                        { mode: "bottom",  label: "⟱" }
                                    ]
                                    delegate: StudioButton_UX {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        compact: true; mono: true; hPad: 4
                                        label: modelData.label
                                        onTriggered: weRoot.alignSelected(modelData.mode)
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                Repeater {
                                    model: [
                                        { label: "X", key: "x", min: 0 },
                                        { label: "Y", key: "y", min: 0 }
                                    ]
                                    delegate: Rectangle {
                                        id: posNum
                                        required property var modelData
                                        Layout.fillWidth: true; Layout.preferredHeight: 24; radius: Theme.uiRad(5)
                                        color: Qt.alpha(Theme.uiBg, 0.72); border.width: 1; border.color: Theme.uiBorder
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 4; spacing: 3
                                            Text { text: posNum.modelData.label; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 9 }
                                            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: String(weRoot.selectedEl ? Math.round(Number(weRoot.selectedEl[posNum.modelData.key]) || 0) : 0); color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true }
                                            Text { text: "−"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: if (weRoot.selectedEl) weRoot.updateSel(posNum.modelData.key, Math.max(posNum.modelData.min, Math.round(weRoot.selectedEl[posNum.modelData.key] - weRoot.snapStep))) } }
                                            Text { text: "+"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: if (weRoot.selectedEl) weRoot.updateSel(posNum.modelData.key, Math.max(posNum.modelData.min, Math.round(weRoot.selectedEl[posNum.modelData.key] + weRoot.snapStep))) } }
                                        }
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                Repeater {
                                    model: [
                                        { label: "W", key: "w", min: 16, def: 100 },
                                        { label: "H", key: "h", min: 8,  def: 32 }
                                    ]
                                    delegate: Rectangle {
                                        id: szNum
                                        required property var modelData
                                        Layout.fillWidth: true; Layout.preferredHeight: 24; radius: Theme.uiRad(5)
                                        color: Qt.alpha(Theme.uiBg, 0.72); border.width: 1; border.color: Theme.uiBorder
                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 4; spacing: 3
                                            Text { text: szNum.modelData.label; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 9 }
                                            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: String(weRoot.selectedEl ? Math.round(Number(weRoot.selectedEl[szNum.modelData.key]) || szNum.modelData.def) : szNum.modelData.def); color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true }
                                            Text { text: "−"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: if (weRoot.selectedEl) weRoot.updateSel(szNum.modelData.key, Math.max(szNum.modelData.min, Math.round(weRoot.selectedEl[szNum.modelData.key] - weRoot.snapStep))) } }
                                            Text { text: "+"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: if (weRoot.selectedEl) weRoot.updateSel(szNum.modelData.key, Math.max(szNum.modelData.min, Math.round(weRoot.selectedEl[szNum.modelData.key] + weRoot.snapStep))) } }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                StudioButton_UX {
                                    Layout.fillWidth: true
                                    compact: true
                                    label: "Цвет: " + (weRoot.selectedEl ? (weRoot.selectedEl.colorToken || "uiText") : "")
                                    mono: true
                                    onTriggered: if (weRoot.selectedEl) weRoot.updateSel("colorToken", weRoot.cycleToken(weRoot.selectedEl.colorToken))
                                }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 24; radius: Theme.uiRad(5)
                                    color: Qt.alpha(Theme.uiBg, 0.72); border.width: 1; border.color: Theme.uiBorder
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 4; spacing: 3
                                        Text { text: "px"; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 9 }
                                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: String(weRoot.selectedEl ? Math.round(Number(weRoot.selectedEl.fontSize) || 14) : 14); color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10; font.bold: true }
                                        Text { text: "−"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: if (weRoot.selectedEl) weRoot.updateSel("fontSize", Math.max(8, Math.min(48, Math.round((weRoot.selectedEl.fontSize || 14) - 1)))) } }
                                        Text { text: "+"; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: if (weRoot.selectedEl) weRoot.updateSel("fontSize", Math.max(8, Math.min(48, Math.round((weRoot.selectedEl.fontSize || 14) + 1)))) } }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                StudioButton_UX {
                                    Layout.fillWidth: true
                                    compact: true
                                    label: "Вес: " + (weRoot.selectedEl ? (weRoot.selectedEl.weight || "medium") : "")
                                    onTriggered: {
                                        if (!weRoot.selectedEl) return;
                                        const ws = ["normal", "medium", "bold"];
                                        let cur = weRoot.selectedEl.weight || "medium";
                                        weRoot.updateSel("weight", ws[(ws.indexOf(cur) + 1) % ws.length]);
                                    }
                                }
                                StudioButton_UX {
                                    Layout.fillWidth: true
                                    compact: true
                                    label: "Выр: " + (weRoot.selectedEl ? (weRoot.selectedEl.align || "left") : "")
                                    onTriggered: {
                                        if (!weRoot.selectedEl) return;
                                        const al = ["left", "center", "right"];
                                        let cur = weRoot.selectedEl.align || "left";
                                        weRoot.updateSel("align", al[(al.indexOf(cur) + 1) % al.length]);
                                    }
                                }
                            }

                            // Installed Font Family Cycler
                            StudioButton_UX {
                                Layout.fillWidth: true
                                compact: true
                                label: "Шрифт: " + (weRoot.selectedEl && weRoot.selectedEl.fontFamily ? weRoot.selectedEl.fontFamily : "Theme Default")
                                mono: true
                                onTriggered: {
                                    if (!weRoot.selectedEl) return;
                                    let cur = weRoot.selectedEl.fontFamily || "";
                                    let idx = weRoot.fontChoices.indexOf(cur);
                                    weRoot.updateSel("fontFamily", weRoot.fontChoices[(idx + 1) % weRoot.fontChoices.length]);
                                }
                            }

                            // Element-specific fields (with boundElIdx focus guard)
                            Repeater {
                                model: [
                                    { label: "Формат",   field: "format",    elType: "clock", def: "HH:mm", isCmd: false, trim: false },
                                    { label: "Глиф",     field: "glyph",     elType: "icon",  def: "",      isCmd: false, trim: false },
                                    { label: "Текст",    field: "text",      elType: "text",  def: "",      isCmd: false, trim: false },
                                    { label: "Cmd[]",    field: "cmdArgs",   elType: "text",  def: "",      isCmd: true,  trim: true  },
                                    { label: "JSON key", field: "jsonField", elType: "text",  def: "",      isCmd: false, trim: true  }
                                ]
                                delegate: RowLayout {
                                    id: elFieldRow
                                    required property var modelData
                                    visible: weRoot.selectedEl !== null && weRoot.selectedEl.type === modelData.elType
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text { Layout.preferredWidth: 54; text: elFieldRow.modelData.label; color: Theme.uiTextDim; font.family: Theme.uiFontMono; font.pixelSize: 9 }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 24; radius: Theme.uiRad(5)
                                        color: Qt.alpha(Theme.uiBg, 0.78); border.width: 1; border.color: elFieldIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                                        TextInput {
                                            id: elFieldIn
                                            anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                                            verticalAlignment: Text.AlignVCenter
                                            text: {
                                                if (!weRoot.selectedEl) return "";
                                                let v = weRoot.selectedEl[elFieldRow.modelData.field];
                                                if (elFieldRow.modelData.isCmd) return Array.isArray(v) ? v.join(" ") : "";
                                                return (v !== undefined && v !== null) ? String(v) : elFieldRow.modelData.def;
                                            }
                                            color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                            selectByMouse: true; clip: true
                                            property int boundElIdx: -1
                                            onActiveFocusChanged: {
                                                if (activeFocus) boundElIdx = weRoot.selectedElIdx;
                                            }
                                            onEditingFinished: {
                                                let targetIdx = boundElIdx >= 0 ? boundElIdx : weRoot.selectedElIdx;
                                                if (elFieldRow.modelData.isCmd) {
                                                    let parts = text.trim() ? text.trim().split(/\s+/) : [];
                                                    weRoot.updateSel("cmdArgs", parts, targetIdx);
                                                } else {
                                                    let out = elFieldRow.modelData.trim ? text.trim() : text;
                                                    weRoot.updateSel(elFieldRow.modelData.field, out, targetIdx);
                                                }
                                            }
                                        }
                                    }
                                    StudioButton_UX {
                                        visible: elFieldRow.modelData.field === "glyph"
                                        compact: true; mono: true; hPad: 6
                                        active: weRoot.glyphPickerOpen
                                        label: "\uf00a"
                                        onTriggered: weRoot.glyphPickerOpen = !weRoot.glyphPickerOpen
                                    }
                                }
                            }

                            // Lazy Quick NerdFont Icon Picker (24 common glyphs)
                            Loader {
                                active: weRoot.glyphPickerOpen && weRoot.selectedEl !== null && weRoot.selectedEl.type === "icon"
                                visible: active
                                Layout.fillWidth: true
                                sourceComponent: Rectangle {
                                    implicitHeight: gpGrid.implicitHeight + 12
                                    radius: Theme.uiRad(8)
                                    color: Qt.alpha(Theme.uiBg, 0.92)
                                    border.width: 1; border.color: Theme.uiAccent

                                    GridLayout {
                                        id: gpGrid
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        columns: 6
                                        columnSpacing: 4; rowSpacing: 4
                                        Repeater {
                                            model: weRoot.quickGlyphs
                                            delegate: Rectangle {
                                                id: gpCell
                                                required property var modelData
                                                readonly property bool isCur: weRoot.selectedEl && weRoot.selectedEl.glyph === modelData.g
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 30
                                                radius: Theme.uiRad(5)
                                                color: isCur ? Qt.alpha(Theme.uiAccent, 0.28) : (gpM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.14) : Qt.alpha(Theme.uiCard, 0.7))
                                                border.width: 1; border.color: isCur ? Theme.uiAccent : Theme.uiBorder
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: gpCell.modelData.g
                                                    textFormat: Text.PlainText
                                                    color: gpCell.isCur ? Theme.uiAccent : Theme.uiText
                                                    font.family: Theme.uiFontMono
                                                    font.pixelSize: 13
                                                }
                                                MouseArea {
                                                    id: gpM
                                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        weRoot.updateSel("glyph", gpCell.modelData.g);
                                                        weRoot.glyphPickerOpen = false;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            StudioButton_UX {
                                visible: weRoot.selectedEl && (weRoot.selectedEl.type === "ring" || weRoot.selectedEl.type === "bar")
                                Layout.fillWidth: true
                                compact: true
                                label: "Метрика: " + (weRoot.selectedEl ? (weRoot.selectedEl.metric || "battery") : "")
                                mono: true
                                onTriggered: {
                                    if (!weRoot.selectedEl) return;
                                    const ms = ["cpu", "ram", "battery", "volume", "custom"];
                                    let cur = weRoot.selectedEl.metric || "battery";
                                    weRoot.updateSel("metric", ms[(ms.indexOf(cur) + 1) % ms.length]);
                                }
                            }
                        }

                        // Status / Validation Banner
                        Rectangle {
                            visible: weRoot.statusMsg !== "" || weRoot.validationError !== ""
                            Layout.fillWidth: true
                            Layout.preferredHeight: stTxt.implicitHeight + 12
                            radius: Theme.uiRad(7)
                            color: (weRoot.statusIsErr || weRoot.validationError !== "") ? Qt.alpha(Theme.uiDanger, 0.18) : Qt.alpha(Theme.uiSuccess, 0.18)
                            border.width: 1
                            border.color: (weRoot.statusIsErr || weRoot.validationError !== "") ? Theme.uiDanger : Theme.uiSuccess
                            Text {
                                id: stTxt
                                anchors.fill: parent; anchors.margins: 6
                                text: weRoot.validationError !== "" ? weRoot.validationError : weRoot.statusMsg
                                color: (weRoot.statusIsErr || weRoot.validationError !== "") ? Theme.uiDanger : Theme.uiSuccess
                                font.family: Theme.uiFontDisplay; font.pixelSize: 10; wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
            }
        }
    }

}
