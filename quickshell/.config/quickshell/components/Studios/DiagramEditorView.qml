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

    readonly property string renderScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_render.py"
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
        if (activePath !== "") {
            srcFileView.reload();
        } else {
            let defTpl = engine === "graphviz" ? templates[5] : (engine === "plantuml" ? templates[6] : templates[0]);
            setEditorText(defTpl.code);
        }
    }

    onActivePathChanged: initFromRouter()
    Component.onCompleted: initFromRouter()

    onEngineChanged: { renderError = ""; renderDebounce.restart(); }
    onGvLayoutChanged: { if (engine === "graphviz") renderDebounce.restart(); }
    onThemeModeChanged: renderDebounce.restart()

    FileView {
        id: srcFileView
        path: (!diagRoot.fromCodeEditor && diagRoot.activePath !== "") ? diagRoot.activePath : ""
        blockLoading: false
        onLoaded: diagRoot.setEditorText(text() || "")
    }

    // --- Live Render with Generation Counter ---
    function triggerRender() {
        if (!engineAvailable) {
            rendering = false;
            return;
        }
        let code = dslEdit.text || "";
        if (!code.trim()) return;
        renderGen++;
        let myGen = renderGen;
        rendering = true;
        let opts = {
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
        renderProc.command = ["python3", renderScript, "--render-diagram", JSON.stringify(opts)];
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
            let ext = engine === "graphviz" ? ".dot" : (engine === "plantuml" ? ".puml" : ".mmd");
            targetPath = Quickshell.env("HOME") + "/Documents/diagram_" + Date.now() + ext;
        }
        saveSrcProc.targetPath = targetPath;
        saveSrcProc.command = ["python3", renderScript, "--write-text", targetPath, dslEdit.text];
        saveSrcProc.running = false;
        saveSrcProc.running = true;
    }

    function exportDiagram(fmt, copyToClipboard) {
        if (!engineAvailable) {
            showStatus("Установите движок " + engine + " для экспорта", true);
            return;
        }
        let baseName = activePath ? StudioRouter.baseName(activePath).replace(/\.[^.]+$/, "") : ("diagram_" + engine);
        let parentDir = activePath ? activePath.slice(0, activePath.lastIndexOf("/")) : (Quickshell.env("HOME") + "/Downloads");
        let outP = copyToClipboard
            ? (Quickshell.env("HOME") + "/.cache/devx-studio/render-tmp/clip_diagram_" + Date.now() + ".png")
            : (parentDir + "/" + baseName + (fmt === "png" ? ("_" + exportScale + "x.png") : ".svg"));
        let opts = {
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
        exportProc.command = ["python3", renderScript, "--render-diagram", JSON.stringify(opts)];
        exportProc.running = false;
        exportProc.running = true;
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
    }

    Process {
        id: renderProc
        property int expectedGen: 0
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
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        diagRoot.showStatus(res.error || "Ошибка экспорта", true);
                        return;
                    }
                    if (exportProc.copyMode) {
                        copyPngProc.command = ["python3", diagRoot.renderScript, "--copy-png", res.outPath];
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

                // Engine switcher pills with individual availability dot
                Repeater {
                    model: [
                        { id: "mermaid",  label: "Mermaid",  ok: StudioDepsService.has("mmdc") },
                        { id: "graphviz", label: "Graphviz", ok: StudioDepsService.has("dot") },
                        { id: "plantuml", label: "PlantUML", ok: StudioDepsService.has("plantuml") }
                    ]
                    delegate: Rectangle {
                        id: engBtn
                        required property var modelData
                        readonly property bool isCur: diagRoot.engine === modelData.id
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: engRow.implicitWidth + 14
                        radius: Theme.uiRad(6)
                        color: isCur ? Qt.alpha(Theme.uiAccent, 0.22) : (engM.containsMouse ? Qt.alpha(Theme.uiText, 0.08) : Qt.alpha(Theme.uiText, 0.04))
                        border.width: 1
                        border.color: isCur ? Theme.uiAccent : Theme.uiBorder

                        Row {
                            id: engRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                width: 6; height: 6; radius: 3
                                anchors.verticalCenter: parent.verticalCenter
                                color: engBtn.modelData.ok ? Theme.uiSuccess : Theme.uiTextDim
                                opacity: engBtn.modelData.ok ? 1.0 : 0.45
                            }
                            Text {
                                text: engBtn.modelData.label
                                color: engBtn.isCur ? Theme.uiAccent : Theme.uiText
                                font.family: Theme.uiFontDisplay
                                font.pixelSize: 10
                                font.bold: engBtn.isCur
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            id: engM
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: diagRoot.engine = engBtn.modelData.id
                        }
                    }
                }

                // Graphviz layout sub-selector (dot / neato / fdp / circo)
                Row {
                    visible: diagRoot.engine === "graphviz"
                    spacing: 3
                    Layout.alignment: Qt.AlignVCenter
                    Repeater {
                        model: ["dot", "neato", "fdp", "circo"]
                        delegate: DiagBtn {
                            required property string modelData
                            label: modelData
                            mono: true
                            primary: diagRoot.gvLayout === modelData
                            onTriggered: diagRoot.gvLayout = modelData
                        }
                    }
                }

                // Background mode cycler
                DiagBtn {
                    label: "Фон: " + (diagRoot.themeMode === "theme" ? "Тема" : (diagRoot.themeMode === "transparent" ? "Прозр." : "Светл."))
                    onTriggered: {
                        if (diagRoot.themeMode === "theme") diagRoot.themeMode = "transparent";
                        else if (diagRoot.themeMode === "transparent") diagRoot.themeMode = "light";
                        else diagRoot.themeMode = "theme";
                    }
                }

                Item { Layout.fillWidth: true }

                // Apply back to CodeEditor button (when launched from Context Pill)
                DiagBtn {
                    visible: diagRoot.fromCodeEditor
                    label: "✓ Применить в CodeEditor"
                    primary: true
                    onTriggered: StudioRouter.applyBlockBack(dslEdit.text)
                }

                // Scale selector for PNG (1x / 2x / 3x)
                DiagBtn {
                    label: diagRoot.exportScale + "x"
                    mono: true
                    onTriggered: diagRoot.exportScale = (diagRoot.exportScale % 3) + 1
                }

                DiagBtn { label: "SVG"; onTriggered: diagRoot.exportDiagram("svg", false) }
                DiagBtn { label: "PNG"; onTriggered: diagRoot.exportDiagram("png", false) }
                DiagBtn { label: "\uf0c5 Копир. PNG"; mono: false; onTriggered: diagRoot.exportDiagram("png", true) }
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
                    color: Theme.uiTextDim
                    font.family: Theme.uiFontMono; font.pixelSize: 9; font.bold: true
                }

                Repeater {
                    model: diagRoot.templates
                    delegate: DiagBtn {
                        required property var modelData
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
                DiagBtn {
                    label: "Fit"
                    primary: diagRoot.fitMode
                    onTriggered: { diagRoot.fitMode = true; diagRoot.zoomLevel = 1.0; diagRoot.panX = 0; diagRoot.panY = 0; }
                }
                DiagBtn {
                    label: "100%"
                    primary: !diagRoot.fitMode && Math.abs(diagRoot.zoomLevel - 1.0) < 0.05
                    onTriggered: { diagRoot.fitMode = false; diagRoot.zoomLevel = 1.0; diagRoot.panX = 0; diagRoot.panY = 0; }
                }
                Text {
                    text: Math.round(diagRoot.zoomLevel * 100) + "%"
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

                // Subtle checkerboard for transparent mode
                Canvas {
                    visible: diagRoot.themeMode === "transparent"
                    anchors.fill: parent
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        let sz = 14;
                        ctx.fillStyle = Theme.uiIsDark ? "rgba(255,255,255,0.05)" : "rgba(0,0,0,0.06)";
                        for (let y = 0; y < height; y += sz) {
                            for (let x = ((y / sz) % 2 === 0 ? 0 : sz); x < width; x += sz * 2) {
                                ctx.fillRect(x, y, sz, sz);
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
                        anchors.horizontalCenterOffset: diagRoot.panX
                        anchors.verticalCenterOffset: diagRoot.panY
                        source: diagRoot.lastGoodUrl
                        cache: false
                        asynchronous: true
                        smooth: true
                        fillMode: Image.PreserveAspectFit
                        width: diagRoot.fitMode ? Math.max(64, previewPane.width - 36) : implicitWidth
                        height: diagRoot.fitMode ? Math.max(64, previewPane.height - 36) : implicitHeight
                        scale: diagRoot.fitMode ? 1.0 : diagRoot.zoomLevel
                        // Dim previous good render when a syntax error occurs instead of flickering blank
                        opacity: diagRoot.renderError !== "" ? 0.42 : (status === Image.Ready ? 1.0 : 0.0)
                        Behavior on opacity { NumberAnimation { duration: 150 } }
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
                            let ln = diagRoot.renderErrorLine > 0 ? (" [строка " + diagRoot.renderErrorLine + "]") : "";
                            return "Синтаксис" + ln + ": " + diagRoot.renderError + " (показан последний удачный рендер)";
                        }
                        if (diagRoot.statusMsg !== "") return diagRoot.statusMsg;
                        if (!diagRoot.engineAvailable) return "Режим редактирования DSL · Установите " + diagRoot.engine + " для живого рендера";
                        return diagRoot.engine.toUpperCase() + " · " + diagRoot.lastElapsedMs + " мс · Ctrl+Колесо — зум, перетаскивание — панорама";
                    }
                    color: diagRoot.renderError !== ""
                           ? Theme.uiDanger
                           : (diagRoot.statusMsg !== "" ? (diagRoot.statusIsErr ? Theme.uiDanger : Theme.uiSuccess) : Theme.uiTextDim)
                    font.family: Theme.uiFontMono
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }
        }
    }

    component DiagBtn: Rectangle {
        id: db
        property string label: ""
        property bool primary: false
        property bool mono: false
        signal triggered()

        Layout.preferredHeight: 24
        Layout.preferredWidth: dbTxt.implicitWidth + 12
        radius: Theme.uiRad(5)
        color: primary
               ? (dbM.containsMouse ? Qt.lighter(Theme.uiAccent, 1.08) : Theme.uiAccent)
               : (dbM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.16) : Qt.alpha(Theme.uiText, 0.06))
        border.width: 1
        border.color: primary ? Theme.uiAccent : (dbM.containsMouse ? Theme.uiAccent : Theme.uiBorder)

        Text {
            id: dbTxt
            anchors.centerIn: parent
            text: db.label
            color: db.primary ? Theme.uiOnAccent : Theme.uiText
            font.family: db.mono ? Theme.uiFontMono : Theme.uiFontDisplay
            font.pixelSize: 10
            font.bold: db.primary
        }
        MouseArea {
            id: dbM
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: db.triggered()
        }
    }
}
