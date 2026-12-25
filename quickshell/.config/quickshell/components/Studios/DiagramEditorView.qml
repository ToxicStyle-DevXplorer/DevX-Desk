pragma ComponentBehavior: Bound
// =========================================================================
// [Studio] DIAGRAM EDITOR — Split Mermaid / Graphviz / PlantUML Studio
// - 3 engines (mmdc, dot/neato/fdp/circo, plantuml) with independent status
// - Graceful StudioDepCard per engine without blocking DSL editing
// - Draggable split pane, CodeEditor font/syntax bridge, zoom & pan preview
// - 400ms debounce + generation counter + dimmed last-good render on error
// - Templates, Theme/Transparent/Light bg, SVG/PNG (1x/2x/3x), wl-copy PNG
// - Two-way CodeEditor Context Pill («Применить обратно в CodeEditor»)
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: diagRoot
    anchors.fill: parent

    readonly property string renderHelper: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_render_helper"
    readonly property string activePath: StudioRouter.activePath
    readonly property bool fromCodeEditor: !!(StudioRouter.activePayload && StudioRouter.activePayload.fromCodeEditor)

    // --- Engine & Options State ---
    property string engine: "mermaid" // "mermaid" | "graphviz" | "plantuml"
    property string gvLayout: "dot"   // "dot" | "neato" | "fdp" | "circo"
    property string themeMode: "theme" // "theme" | "transparent" | "light"
    property int exportScale: 2        // 1 | 2 | 3
    property real splitRatio: 0.46

    // --- Editor & Render State ---
    property string savedText: ""
    property bool _syncingText: false
    property int renderGen: 0
    property bool rendering: false
    property string lastGoodUrl: ""
    property string lastGoodPath: ""
    property real lastElapsedMs: 0
    property string renderError: ""
    property int renderErrorLine: 0
    property string statusMsg: ""
    property bool statusIsErr: false

    // --- Zoom & Pan State ---
    property real zoomLevel: 1.0
    property bool fitMode: true
    property real panX: 0
    property real panY: 0

    readonly property bool engineAvailable: {
        if (engine === "mermaid") return StudioDepsService.has("mmdc");
        if (engine === "graphviz") return StudioDepsService.has("dot");
        if (engine === "plantuml") return StudioDepsService.has("plantuml");
        return false;
    }

    readonly property int monoSize: Math.max(10, Math.min(24, Math.round(EditorService.fontSize)))

    readonly property var templates: [
        { id: "flowchart", label: "Flowchart", engine: "mermaid",  code: "flowchart TD\n    A[Start] --> B{Valid?}\n    B -- Yes --> C[Process]\n    B -- No --> D[Fix Input]\n    C --> E[Done]\n" },
        { id: "sequence",  label: "Sequence",  engine: "mermaid",  code: "sequenceDiagram\n    participant U as User\n    participant S as Studio\n    U->>S: Open File\n    S-->>U: Render SVG\n" },
        { id: "class",     label: "Class",     engine: "mermaid",  code: "classDiagram\n    class Studio {\n      +String id\n      +open(path)\n    }\n    class DiagramEditor {\n      +render()\n    }\n    Studio <|-- DiagramEditor\n" },
        { id: "er",        label: "ER",        engine: "mermaid",  code: "erDiagram\n    USER ||--o{ ORDER : places\n    ORDER ||--|{ ITEM : contains\n" },
        { id: "state",     label: "State",     engine: "mermaid",  code: "stateDiagram-v2\n    [*] --> Idle\n    Idle --> Rendering : edit\n    Rendering --> Ready : ok\n    Rendering --> Error : fail\n" },
        { id: "graph",     label: "Graphviz",  engine: "graphviz", code: "digraph G {\n    rankdir=LR;\n    node [shape=box, style=rounded];\n    FileManager -> StudioRouter -> DiagramEditor;\n    CodeEditor -> DiagramEditor [style=dashed];\n}\n" },
        { id: "puml",      label: "PlantUML",  engine: "plantuml", code: "@startuml\nactor User\nUser -> Quickshell : Super+B\nQuickshell -> StudioDock : reveal\n@enduml\n" }
    ]

    function showStatus(msg, isErr) {
        statusMsg = msg || "";
        statusIsErr = !!isErr;
        if (msg) statusClearTimer.restart();
    }

    Timer {
        id: statusClearTimer
        interval: 3800
        repeat: false
        onTriggered: { diagRoot.statusMsg = ""; diagRoot.statusIsErr = false; }
    }

    Timer {
        id: renderDebounce
        interval: 400
        repeat: false
        onTriggered: diagRoot.triggerRender()
    }

    function detectEngineFromPathOrLang(p, lang) {
        let l = String(lang || "").toLowerCase();
        if (l === "mermaid" || l === "mmd") return "mermaid";
        if (l === "plantuml" || l === "puml") return "plantuml";
        if (l === "dot" || l === "gv" || l === "graphviz") return "graphviz";
        let low = String(p || "").toLowerCase();
        if (low.endsWith(".dot") || low.endsWith(".gv")) return "graphviz";
        if (low.endsWith(".puml") || low.endsWith(".plantuml")) return "plantuml";
        if (low.endsWith(".mmd") || low.endsWith(".mermaid")) return "mermaid";
        // Prefer an installed engine if starting blank
        if (StudioDepsService.has("dot") && !StudioDepsService.has("mmdc")) return "graphviz";
        if (StudioDepsService.has("plantuml") && !StudioDepsService.has("mmdc")) return "plantuml";
        return "mermaid";
    }

    function setEditorText(txt) {
        _syncingText = true;
        dslEdit.text = txt;
        savedText = txt;
        StudioRouter.activeDirty = false;
        _syncingText = false;
        renderDebounce.restart();
    }

    function initFromRouter() {
        lastGoodUrl = "";
        lastGoodPath = "";
        renderError = "";
        renderErrorLine = 0;
        let payload = StudioRouter.activePayload || {};
        if (payload.fromCodeEditor) {
            engine = detectEngineFromPathOrLang("", payload.lang || "");
            setEditorText(String(payload.blockText || ""));
            return;
        }
        engine = detectEngineFromPathOrLang(activePath, "");
        if (activePath === "") {
            const defTpl = engine === "graphviz" ? templates[5] : (engine === "plantuml" ? templates[6] : templates[0]);
            setEditorText(defTpl.code);
        }
    }

    onActivePathChanged: initFromRouter()
    Component.onCompleted: initFromRouter()
    Component.onDestruction: {
        statusClearTimer.stop();
        renderDebounce.stop();
    }

    onEngineChanged: { renderError = ""; renderDebounce.restart(); }
    onGvLayoutChanged: { if (engine === "graphviz") renderDebounce.restart(); }
    onThemeModeChanged: renderDebounce.restart()

    FileView {
        id: srcFileView
        path: (!diagRoot.fromCodeEditor && diagRoot.activePath !== "") ? diagRoot.activePath : ""
        blockLoading: false
        onLoaded: diagRoot.setEditorText(text() || "")
    }

    // --- Live Render with Generation Counter (native C++20, stdin JSON) ---
    function triggerRender() {
        if (!engineAvailable) {
            rendering = false;
            return;
        }
        const code = dslEdit.text || "";
        if (!code.trim()) return;
        renderGen++;
        const myGen = renderGen;
        rendering = true;
        const opts = {
            engine: engine,
            gvLayout: gvLayout,
            code: code,
            format: "svg",
            themeMode: themeMode,
            isDark: Theme.uiIsDark,
            bgHex: String(Theme.uiBg),
            scale: exportScale,
            gen: myGen
        };
        renderProc.expectedGen = myGen;
        renderProc.pendingStdin = JSON.stringify(opts);
        renderProc.command = [renderHelper, "--render-diagram-stdin"];
        renderProc.running = false;
        renderProc.running = true;
    }

    function saveSourceFile() {
        if (fromCodeEditor) {
            StudioRouter.applyBlockBack(dslEdit.text);
            return;
        }
        let targetPath = activePath;
        if (!targetPath) {
            const ext = engine === "graphviz" ? ".dot" : (engine === "plantuml" ? ".puml" : ".mmd");
            targetPath = Quickshell.env("HOME") + "/Documents/diagram_" + Date.now() + ext;
        }
        saveSrcProc.targetPath = targetPath;
        saveSrcProc.pendingStdin = dslEdit.text;
        saveSrcProc.command = [renderHelper, "--write-text-stdin", targetPath];
        saveSrcProc.running = false;
        saveSrcProc.running = true;
    }

    function exportDiagram(fmt, copyToClipboard) {
        if (!engineAvailable) {
            showStatus("Установите движок " + engine + " для экспорта", true);
            return;
        }
        const baseName = activePath ? StudioRouter.baseName(activePath).replace(/\.[^.]+$/, "") : ("diagram_" + engine);
        const parentDir = activePath ? activePath.slice(0, activePath.lastIndexOf("/")) : (Quickshell.env("HOME") + "/Downloads");
        const outP = copyToClipboard
            ? (Quickshell.env("HOME") + "/.cache/devx-studio/render-tmp/clip_diagram_" + Date.now() + ".png")
            : (parentDir + "/" + baseName + (fmt === "png" ? ("_" + exportScale + "x.png") : ".svg"));
        const opts = {
            engine: engine,
            gvLayout: gvLayout,
            code: dslEdit.text,
            format: fmt,
            themeMode: themeMode,
            isDark: Theme.uiIsDark,
            bgHex: String(Theme.uiBg),
            scale: exportScale,
            gen: renderGen,
            outPath: outP
        };
        exportProc.copyMode = !!copyToClipboard;
        exportProc.pendingStdin = JSON.stringify(opts);
        exportProc.command = [renderHelper, "--render-diagram-stdin"];
        exportProc.running = false;
        exportProc.running = true;
    }

    function fitPreview() {
        fitMode = true;
        zoomLevel = 1.0;
        panX = 0;
        panY = 0;
    }

    function jumpToErrorLine(lineNum) {
        const ln = Math.max(1, Number(lineNum) || 0);
        if (ln <= 0) return;
        const txt = dslEdit.text || "";
        const lines = txt.split("\n");
        const targetIdx = Math.min(lines.length - 1, ln - 1);
        let startPos = 0;
        for (let i = 0; i < targetIdx; i++) startPos += lines[i].length + 1;
        const endPos = startPos + (lines[targetIdx] ? lines[targetIdx].length : 0);
        dslEdit.forceActiveFocus();
        dslEdit.select(startPos, endPos);
        const r = dslEdit.positionToRectangle(startPos);
        if (r && dslFlick.contentHeight > dslFlick.height) {
            dslFlick.contentY = Math.max(0, Math.min(dslFlick.contentHeight - dslFlick.height, r.y - dslFlick.height * 0.35));
        }
        showStatus("Переход к строке " + ln, false);
    }

    Connections {
        target: StudioRouter
        function onSaveActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "DiagramEditor") diagRoot.saveSourceFile();
        }
        function onUndoActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "DiagramEditor") dslEdit.undo();
        }
        function onRedoActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "DiagramEditor") dslEdit.redo();
        }
        function onStudioActionRequested(actionId) {
            if (StudioRouter.activeStudioId !== "DiagramEditor") return;
            if (actionId === "fit") diagRoot.fitPreview();
        }
    }

    Process {
        id: renderProc
        property int expectedGen: 0
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: { write(pendingStdin); pendingStdin = ""; stdinEnabled = false; }
        onRunningChanged: if (!running) stdinEnabled = true
        stdout: StdioCollector {
            onStreamFinished: {
                // Ignore stale render results strictly by generation counter
                if (renderProc.expectedGen !== diagRoot.renderGen) return;
                diagRoot.rendering = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.gen !== undefined && res.gen !== diagRoot.renderGen) return;
                    if (!res.ok) {
                        diagRoot.renderError = res.error || "Ошибка синтаксиса";
                        diagRoot.renderErrorLine = res.errorLine || 0;
                        return;
                    }
                    diagRoot.renderError = "";
                    diagRoot.renderErrorLine = 0;
                    diagRoot.lastElapsedMs = res.elapsedMs || 0;
                    diagRoot.lastGoodPath = res.outPath || "";
                    diagRoot.lastGoodUrl = "file://" + res.outPath + "?g=" + diagRoot.renderGen;
                } catch (e) {
                    diagRoot.renderError = "Ошибка разбора ответа рендера";
                }
            }
        }
    }

    Process {
        id: saveSrcProc
        property string targetPath: ""
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: { write(pendingStdin); pendingStdin = ""; stdinEnabled = false; }
        onRunningChanged: if (!running) stdinEnabled = true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) {
                        diagRoot.savedText = dslEdit.text;
                        StudioRouter.activeDirty = false;
                        if (StudioRouter.activePath === "" && res.path) {
                            StudioRouter.activePath = res.path;
                            StudioRouter.recordRecent("DiagramEditor", res.path);
                        }
                        diagRoot.showStatus("Сохранено: " + StudioRouter.shortenPath(res.path || saveSrcProc.targetPath), false);
                    } else {
                        diagRoot.showStatus(res.error || "Ошибка сохранения", true);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: exportProc
        property bool copyMode: false
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: { write(pendingStdin); pendingStdin = ""; stdinEnabled = false; }
        onRunningChanged: if (!running) stdinEnabled = true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        diagRoot.showStatus(res.error || "Ошибка экспорта", true);
                        return;
                    }
                    if (exportProc.copyMode) {
                        copyPngProc.command = [diagRoot.renderHelper, "--copy-png", res.outPath];
                        copyPngProc.running = false;
                        copyPngProc.running = true;
                    } else {
                        diagRoot.showStatus("Экспортировано: " + StudioRouter.shortenPath(res.outPath), false);
                    }
                } catch (e) {
                    diagRoot.showStatus("Ошибка экспорта", true);
                }
            }
        }
    }

    Process {
        id: copyPngProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) diagRoot.showStatus("PNG скопирован в буфер (wl-copy)", false);
                    else diagRoot.showStatus(res.error || "Ошибка wl-copy", true);
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // MAIN UI LAYOUT (Toolbar + Draggable Split Pane + Status Strip)
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // 1. Top Engine, Templates & Export Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            color: Qt.alpha(Theme.uiCard, 0.68)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                spacing: 6

                // Engine switcher pills with individual availability dot (iOS sliding pill)
                StudioSegmentedBar_UX {
                    trackHeight: 26
                    fontSize: 10
                    items: [
                        { value: "mermaid",  label: "Mermaid",  showDot: true, dotColor: StudioDepsService.has("mmdc") ? Theme.uiSuccess : Qt.alpha(Theme.uiTextDim, 0.45) },
                        { value: "graphviz", label: "Graphviz", showDot: true, dotColor: StudioDepsService.has("dot") ? Theme.uiSuccess : Qt.alpha(Theme.uiTextDim, 0.45) },
                        { value: "plantuml", label: "PlantUML", showDot: true, dotColor: StudioDepsService.has("plantuml") ? Theme.uiSuccess : Qt.alpha(Theme.uiTextDim, 0.45) }
                    ]
                    currentValue: diagRoot.engine
                    onSelected: (v) => diagRoot.engine = v
                }

                // Graphviz layout sub-selector (dot / neato / fdp / circo)
                StudioSegmentedBar_UX {
                    visible: diagRoot.engine === "graphviz"
                    trackHeight: 26
                    fontSize: 10
                    mono: true
                    itemHPad: 7
                    items: [
                        { value: "dot", label: "dot" },
                        { value: "neato", label: "neato" },
                        { value: "fdp", label: "fdp" },
                        { value: "circo", label: "circo" }
                    ]
                    currentValue: diagRoot.gvLayout
                    onSelected: (v) => diagRoot.gvLayout = v
                }

                // Background mode cycler
                StudioButton_UX {
                    implicitHeight: 26; fontSize: 10
                    label: "Фон: " + (diagRoot.themeMode === "theme" ? "Тема" : (diagRoot.themeMode === "transparent" ? "Прозр." : "Светл."))
                    onTriggered: {
                        if (diagRoot.themeMode === "theme") diagRoot.themeMode = "transparent";
                        else if (diagRoot.themeMode === "transparent") diagRoot.themeMode = "light";
                        else diagRoot.themeMode = "theme";
                    }
                }

                Item { Layout.fillWidth: true }

                // Apply back to CodeEditor button (when launched from Context Pill)
                StudioButton_UX {
                    implicitHeight: 26; fontSize: 10
                    visible: diagRoot.fromCodeEditor
                    label: "✓ Применить в CodeEditor"
                    primary: true
                    onTriggered: StudioRouter.applyBlockBack(dslEdit.text)
                }

                // Scale selector for PNG (1x / 2x / 3x)
                StudioButton_UX {
                    implicitHeight: 26; hPad: 8; fontSize: 10
                    label: diagRoot.exportScale + "x"
                    mono: true
                    onTriggered: diagRoot.exportScale = (diagRoot.exportScale % 3) + 1
                }

                StudioButton_UX { implicitHeight: 26; hPad: 8; fontSize: 10; label: "SVG"; onTriggered: diagRoot.exportDiagram("svg", false) }
                StudioButton_UX { implicitHeight: 26; hPad: 8; fontSize: 10; label: "PNG"; onTriggered: diagRoot.exportDiagram("png", false) }
                StudioButton_UX { implicitHeight: 26; fontSize: 10; icon: "\uf0c5"; label: "Копир. PNG"; onTriggered: diagRoot.exportDiagram("png", true) }
            }
        }

        // 2. Quick Templates Strip
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            color: Qt.alpha(Theme.uiBg, 0.45)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                spacing: 5

                Text {
                    text: "ШАБЛОНЫ:"
                    textFormat: Text.PlainText
                    color: Theme.uiTextDim
                    font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
                }

                Repeater {
                    model: diagRoot.templates
                    delegate: StudioButton_UX {
                        required property var modelData
                        implicitHeight: 24; hPad: 7; fontSize: 10
                        label: modelData.label
                        onTriggered: {
                            diagRoot.engine = modelData.engine;
                            dslEdit.text = modelData.code;
                            StudioRouter.activeDirty = (dslEdit.text !== diagRoot.savedText);
                            renderDebounce.restart();
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                StudioButton_UX {
                    implicitHeight: 24; hPad: 8; fontSize: 10
                    label: "Fit"
                    primary: diagRoot.fitMode
                    onTriggered: diagRoot.fitPreview()
                }
                StudioButton_UX {
                    implicitHeight: 24; hPad: 8; fontSize: 10
                    label: "100%"
                    primary: !diagRoot.fitMode && Math.abs(diagRoot.zoomLevel - 1.0) < 0.05
                    onTriggered: { diagRoot.fitMode = false; diagRoot.zoomLevel = 1.0; diagRoot.panX = 0; diagRoot.panY = 0; }
                }
                Text {
                    text: Math.round(diagRoot.zoomLevel * 100) + "%"
                    textFormat: Text.PlainText
                    color: Theme.uiTextDim
                    font.family: Theme.uiFontMono; font.pixelSize: 10
                }
            }
        }

        // 3. Draggable Split Pane (Left: DSL Editor | Right: Zoom/Pan Preview)
        Item {
            id: splitArea
            Layout.fillWidth: true
            Layout.fillHeight: true

            readonly property int leftW: Math.max(220, Math.min(width - 260, Math.round(width * diagRoot.splitRatio)))

            // LEFT PANE: DSL Code Editor
            Rectangle {
                id: editorPane
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: splitArea.leftW
                color: Qt.alpha(Theme.uiBg, 0.72)
                clip: true

                Flickable {
                    id: dslFlick
                    anchors.fill: parent
                    anchors.margins: 10
                    contentWidth: Math.max(width, dslEdit.paintedWidth + 24)
                    contentHeight: Math.max(height, dslEdit.paintedHeight + 36)
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }

                    TextEdit {
                        id: dslEdit
                        width: Math.max(dslFlick.width - 12, paintedWidth + 24)
                        height: Math.max(dslFlick.height - 12, paintedHeight + 24)
                        textFormat: TextEdit.PlainText
                        color: Theme.uiText
                        selectionColor: Qt.alpha(Theme.uiAccent, 0.34)
                        selectedTextColor: Theme.uiText
                        selectByMouse: true
                        font.family: EditorService.fontFamily
                        font.pixelSize: diagRoot.monoSize
                        tabStopDistance: Math.max(16, Math.round(diagRoot.monoSize * 0.62 * EditorService.tabWidth))
                        onTextChanged: {
                            if (diagRoot._syncingText) return;
                            StudioRouter.activeDirty = (text !== diagRoot.savedText);
                            renderDebounce.restart();
                        }
                    }

                    // Reuse CodeEditor's optional KDE SyntaxHighlighter bridge safely
                    Loader {
                        id: dslSyntaxLoader
                        active: StudioRouter.visible && StudioRouter.activeStudioId === "DiagramEditor"
                        source: Qt.resolvedUrl("../CodeEditor/SyntaxHighlighterBridge_UX.qml")
                        onLoaded: {
                            if (item) {
                                item.targetEdit = dslEdit;
                                item.isDark = Theme.uiIsDark;
                                item.themeName = EditorService.syntaxTheme;
                            }
                        }
                    }
                    Binding {
                        target: dslSyntaxLoader.item
                        property: "fileName"
                        value: diagRoot.engine === "graphviz" ? "diagram.dot" : (diagRoot.engine === "plantuml" ? "diagram.puml" : "diagram.mmd")
                        when: dslSyntaxLoader.item !== null
                    }
                    Binding {
                        target: dslSyntaxLoader.item
                        property: "isDark"
                        value: Theme.uiIsDark
                        when: dslSyntaxLoader.item !== null
                    }
                }
            }

            // CENTER DRAGGABLE SPLITTER
            Rectangle {
                id: splitter
                x: splitArea.leftW
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 6
                z: 20
                color: splitM.containsMouse || splitM.pressed ? Qt.alpha(Theme.uiAccent, 0.55) : Qt.alpha(Theme.uiBorder, 0.9)

                MouseArea {
                    id: splitM
                    anchors.fill: parent
                    anchors.leftMargin: -3; anchors.rightMargin: -3
                    hoverEnabled: true
                    cursorShape: Qt.SplitHCursor
                    onPositionChanged: (mouse) => {
                        if (!pressed) return;
                        let pt = mapToItem(splitArea, mouse.x, 0);
                        diagRoot.splitRatio = Math.max(0.24, Math.min(0.76, pt.x / Math.max(1, splitArea.width)));
                    }
                }
            }

            // RIGHT PANE: Preview Canvas (Checkerboard / Theme / Light) + Zoom & Pan + StudioDepCard
            Rectangle {
                id: previewPane
                anchors.left: splitter.right
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                color: diagRoot.themeMode === "light"
                       ? "#f8f9fb"
                       : (diagRoot.themeMode === "transparent" ? (Theme.uiIsDark ? "#121318" : "#e5e7eb") : Theme.uiBg)
                clip: true

                // Lazy GPU-cached checkerboard for transparent mode
                Loader {
                    active: diagRoot.themeMode === "transparent"
                    anchors.fill: parent
                    sourceComponent: Canvas {
                        renderStrategy: Canvas.Cooperative
                        layer.enabled: true
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const sz = 14;
                            ctx.fillStyle = Theme.uiIsDark ? "rgba(255,255,255,0.05)" : "rgba(0,0,0,0.06)";
                            for (let y = 0; y < height; y += sz) {
                                for (let x = ((y / sz) % 2 === 0 ? 0 : sz); x < width; x += sz * 2) {
                                    ctx.fillRect(x, y, sz, sz);
                                }
                            }
                        }
                    }
                }

                // Missing engine card (graceful degradation — DSL editor stays fully functional!)
                ColumnLayout {
                    visible: !diagRoot.engineAvailable
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 36, 480)
                    spacing: 10
                    z: 15

                    StudioDepCard {
                        studioId: "DiagramEditor"
                        engineId: diagRoot.engine
                    }
                }

                // Interactive Zoom & Pan Container
                Item {
                    visible: diagRoot.engineAvailable && diagRoot.lastGoodUrl !== ""
                    anchors.fill: parent

                    Image {
                        id: previewImg
                        anchors.centerIn: parent
                        source: diagRoot.lastGoodUrl
                        cache: false
                        asynchronous: true
                        smooth: true
                        fillMode: Image.PreserveAspectFit
                        width: diagRoot.fitMode ? Math.max(64, previewPane.width - 36) : implicitWidth
                        height: diagRoot.fitMode ? Math.max(64, previewPane.height - 36) : implicitHeight
                        scale: diagRoot.fitMode ? 1.0 : diagRoot.zoomLevel
                        transform: Translate { x: Math.round(diagRoot.panX); y: Math.round(diagRoot.panY) }
                        // Dim previous good render when a syntax error occurs instead of flickering blank
                        opacity: diagRoot.renderError !== "" ? 0.42 : (status === Image.Ready ? 1.0 : 0.0)
                        Behavior on opacity { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 150 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real lastX: 0
                        property real lastY: 0
                        onPressed: (mouse) => { lastX = mouse.x; lastY = mouse.y; }
                        onPositionChanged: (mouse) => {
                            if (!pressed) return;
                            diagRoot.panX += (mouse.x - lastX);
                            diagRoot.panY += (mouse.y - lastY);
                            lastX = mouse.x; lastY = mouse.y;
                        }
                        onWheel: (wheel) => {
                            if (wheel.modifiers & Qt.ControlModifier) {
                                diagRoot.fitMode = false;
                                let delta = wheel.angleDelta.y > 0 ? 1.15 : 0.87;
                                diagRoot.zoomLevel = Math.max(0.25, Math.min(4.0, diagRoot.zoomLevel * delta));
                                wheel.accepted = true;
                            }
                        }
                        onDoubleClicked: diagRoot.fitPreview()
                    }
                }

                // Subtle rendering badge
                Rectangle {
                    visible: diagRoot.rendering && diagRoot.engineAvailable
                    anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 10
                    width: rendTxt.implicitWidth + 14; height: 22; radius: Theme.uiRad(6)
                    color: Qt.alpha(Theme.uiCard, 0.9)
                    border.width: 1; border.color: Theme.uiAccent
                    Text { id: rendTxt; anchors.centerIn: parent; text: "Рендер..."; color: Theme.uiAccent; font.family: Theme.uiFontMono; font.pixelSize: 10 }
                }
            }
        }

        // 4. Bottom Syntax Error / Telemetry Strip
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            color: diagRoot.renderError !== "" ? Qt.alpha(Theme.uiDanger, 0.16) : Qt.alpha(Theme.uiCard, 0.86)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 1; color: diagRoot.renderError !== "" ? Theme.uiDanger : Theme.uiBorder }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12; anchors.rightMargin: 12
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: {
                        if (diagRoot.renderError !== "") {
                            let ln = diagRoot.renderErrorLine > 0 ? (" [строка " + diagRoot.renderErrorLine + " · клик для перехода]") : "";
                            return "Синтаксис" + ln + ": " + diagRoot.renderError + " (показан последний удачный рендер)";
                        }
                        if (diagRoot.statusMsg !== "") return diagRoot.statusMsg;
                        if (!diagRoot.engineAvailable) return "Режим редактирования DSL · Установите " + diagRoot.engine + " для живого рендера";
                        return diagRoot.engine.toUpperCase() + " · " + diagRoot.lastElapsedMs + " мс · Двойной клик — Fit, Ctrl+Колесо — зум";
                    }
                    textFormat: Text.PlainText
                    color: diagRoot.renderError !== ""
                           ? Theme.uiDanger
                           : (diagRoot.statusMsg !== "" ? (diagRoot.statusIsErr ? Theme.uiDanger : Theme.uiSuccess) : Theme.uiTextDim)
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: diagRoot.renderError !== "" && diagRoot.renderErrorLine > 0
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: diagRoot.jumpToErrorLine(diagRoot.renderErrorLine)
            }
        }
    }
}
