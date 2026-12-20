// =========================================================================
// [Studio] FORMULA EDITOR — Visual LaTeX & Typst Formula Constructor
// - Independent LaTeX | Typst engine switcher with graceful StudioDepCard
// - 4-tab visual insertion palette (inserts at cursor into first argument)
// - Live preview (debounce + generation counter), Checker/Dark/Light bg,
//   White/Black/Theme.uiAccent ink color, DPI/PPI selector
// - 1-click export: Copy Code ($/$$/raw), Copy Transparent PNG (wl-copy),
//   Save SVG/PNG, Apply back to CodeEditor (Context Pill)
// - Persisted History (last 20) & Favorites (~/.config/quickshell/config/formula_library.json)
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: fmRoot
    anchors.fill: parent

    readonly property string renderScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_render.py"
    readonly property string libPath: Quickshell.env("HOME") + "/.config/quickshell/config/formula_library.json"
    readonly property string activePath: StudioRouter.activePath
    readonly property bool fromCodeEditor: !!(StudioRouter.activePayload && StudioRouter.activePayload.fromCodeEditor)

    // --- Engine & Visual Controls ---
    property string engine: "typst"      // "typst" | "latex"
    property string previewBg: "checker" // "checker" | "dark" | "light"
    property string inkMode: "accent"    // "white" | "black" | "accent"
    property int renderDpi: 240          // 144 | 240 | 320 | 480
    property int paletteTab: 0           // 0=Basic, 1=Calculus, 2=Matrices, 3=Greek&Logic
    property int sideTab: 0              // 0=History, 1=Favorites

    // --- Render & Buffer State ---
    property string savedCode: ""
    property bool _syncing: false
    property int renderGen: 0
    property bool rendering: false
    property string lastGoodUrl: ""
    property real lastElapsedMs: 0
    property string renderError: ""
    property string statusMsg: ""
    property bool statusIsErr: false

    // --- History (20) & Favorites ---
    property var historyList: []   // [{ engine, code, ts }]
    property var favoritesList: [] // [{ engine, code, name }]
    property bool _libLoaded: false

    readonly property bool engineAvailable: {
        if (engine === "typst") return StudioDepsService.has("typst");
        if (engine === "latex") return StudioDepsService.hasAny(["latex", "pdflatex"]) && StudioDepsService.has("dvisvgm");
        return false;
    }

    readonly property string inkHex: {
        if (inkMode === "white") return "#ffffff";
        if (inkMode === "black") return "#101114";
        let c = Theme.uiAccent;
        function h2(v) {
            let n = Math.max(0, Math.min(255, Math.round(v * 255))).toString(16);
            return n.length < 2 ? ("0" + n) : n;
        }
        return "#" + h2(c.r) + h2(c.g) + h2(c.b);
    }

    // Symbol palettes: § marks exact cursor placement after insertion!
    readonly property var paletteTabs: [
        {
            name: "Обычные",
            items: [
                { disp: "a/b",  tex: "\\frac{§}{}",        typ: "(§)/()" },
                { disp: "√x",   tex: "\\sqrt{§}",          typ: "sqrt(§)" },
                { disp: "ⁿ√x",  tex: "\\sqrt[n]{§}",       typ: "root(n, §)" },
                { disp: "xⁿ",   tex: "^{§}",               typ: "^(§)" },
                { disp: "xₙ",   tex: "_{§}",               typ: "_(§)" },
                { disp: "|x|",  tex: "\\left|§\\right|",   typ: "abs(§)" },
                { disp: "(…)",  tex: "\\left(§\\right)",   typ: "(§)" },
                { disp: "[…]",  tex: "\\left[§\\right]",   typ: "[§]" },
                { disp: "·",    tex: "\\cdot ",            typ: "dot.op " },
                { disp: "±",    tex: "\\pm ",              typ: "plus.minus " }
            ]
        },
        {
            name: "Матанализ",
            items: [
                { disp: "∑",     tex: "\\sum_{i=1}^{n} §",             typ: "sum_(i=1)^n §" },
                { disp: "∏",     tex: "\\prod_{i=1}^{n} §",            typ: "product_(i=1)^n §" },
                { disp: "lim",   tex: "\\lim_{x \\to \\infty} §",      typ: "lim_(x -> oo) §" },
                { disp: "∫ᵃᵇ",   tex: "\\int_{a}^{b} § \\, dx",        typ: "integral_a^b § dif x" },
                { disp: "∫",     tex: "\\int § \\, dx",                typ: "integral § dif x" },
                { disp: "∬",     tex: "\\iint_{D} § \\, dA",           typ: "integral.double_D § dif A" },
                { disp: "d/dx",  tex: "\\frac{d}{dx}\\left(§\\right)", typ: "(dif)/(dif x) (§)" },
                { disp: "∂/∂x",  tex: "\\frac{\\partial §}{\\partial x}", typ: "(diff §)/(diff x)" }
            ]
        },
        {
            name: "Линал / Матрицы",
            items: [
                { disp: "2×2 ( )", tex: "\\begin{pmatrix} § & b \\\\ c & d \\end{pmatrix}",                           typ: "mat(§, b; c, d)" },
                { disp: "3×3 ( )", tex: "\\begin{pmatrix} § & 0 & 0 \\\\ 0 & 1 & 0 \\\\ 0 & 0 & 1 \\end{pmatrix}",     typ: "mat(§, 0, 0; 0, 1, 0; 0, 0, 1)" },
                { disp: "[M]",     tex: "\\begin{bmatrix} § & b \\\\ c & d \\end{bmatrix}",                           typ: "mat(delim: \"[\", §, b; c, d)" },
                { disp: "|M|",     tex: "\\begin{vmatrix} § & b \\\\ c & d \\end{vmatrix}",                           typ: "mat(delim: \"|\", §, b; c, d)" },
                { disp: "cases",   tex: "\\begin{cases} §, & x \\ge 0 \\\\ -x, & x < 0 \\end{cases}",                  typ: "cases(§ \"if\" x >= 0, -x \"if\" x < 0)" },
                { disp: "v⃗",      tex: "\\vec{§}",                                                                    typ: "arrow(§)" },
                { disp: "‖v‖",     tex: "\\left\\|§\\right\\|",                                                        typ: "norm(§)" },
                { disp: "Aᵀ",      tex: "^{\\top}",                                                                    typ: "^tack.b" }
            ]
        },
        {
            name: "Греческий и логика",
            items: [
                { disp: "α", tex: "\\alpha ",   typ: "alpha " },
                { disp: "β", tex: "\\beta ",    typ: "beta " },
                { disp: "γ", tex: "\\gamma ",   typ: "gamma " },
                { disp: "δ", tex: "\\delta ",   typ: "delta " },
                { disp: "ε", tex: "\\varepsilon ", typ: "epsilon " },
                { disp: "θ", tex: "\\theta ",   typ: "theta " },
                { disp: "λ", tex: "\\lambda ",  typ: "lambda " },
                { disp: "μ", tex: "\\mu ",      typ: "mu " },
                { disp: "π", tex: "\\pi ",      typ: "pi " },
                { disp: "σ", tex: "\\sigma ",   typ: "sigma " },
                { disp: "φ", tex: "\\varphi ",  typ: "phi " },
                { disp: "ω", tex: "\\omega ",   typ: "omega " },
                { disp: "Δ", tex: "\\Delta ",   typ: "Delta " },
                { disp: "Σ", tex: "\\Sigma ",   typ: "Sigma " },
                { disp: "Ω", tex: "\\Omega ",   typ: "Omega " },
                { disp: "∀", tex: "\\forall ",  typ: "forall " },
                { disp: "∃", tex: "\\exists ",  typ: "exists " },
                { disp: "∈", tex: "\\in ",      typ: "in " },
                { disp: "⇒", tex: "\\Rightarrow ", typ: "=> " },
                { disp: "⇔", tex: "\\Leftrightarrow ", typ: "<=> " },
                { disp: "≤", tex: "\\le ",      typ: "<= " },
                { disp: "≥", tex: "\\ge ",      typ: ">= " },
                { disp: "≈", tex: "\\approx ",  typ: "approx " },
                { disp: "≠", tex: "\\ne ",      typ: "!= " },
                { disp: "∞", tex: "\\infty ",   typ: "oo " },
                { disp: "∇", tex: "\\nabla ",   typ: "nabla " },
                { disp: "∂", tex: "\\partial ", typ: "diff " }
            ]
        }
    ]

    function showStatus(msg, isErr) {
        statusMsg = msg || "";
        statusIsErr = !!isErr;
        if (msg) statusTimer.restart();
    }

    Timer {
        id: statusTimer
        interval: 3400
        repeat: false
        onTriggered: { fmRoot.statusMsg = ""; fmRoot.statusIsErr = false; }
    }

    Timer {
        id: renderDebounce
        interval: 350
        repeat: false
        onTriggered: fmRoot.triggerRender()
    }

    // Insert snippet directly at cursor position, landing inside first empty arg (§)
    function insertSnippet(item) {
        if (!item) return;
        let tpl = (engine === "typst") ? item.typ : item.tex;
        let markerIdx = tpl.indexOf("§");
        let clean = markerIdx >= 0 ? (tpl.slice(0, markerIdx) + tpl.slice(markerIdx + 1)) : tpl;
        let pos = formulaEdit.cursorPosition;
        let txt = formulaEdit.text || "";
        let selS = Math.min(formulaEdit.selectionStart, formulaEdit.selectionEnd);
        let selE = Math.max(formulaEdit.selectionStart, formulaEdit.selectionEnd);
        let nextTxt = txt.slice(0, selS) + clean + txt.slice(selE);
        formulaEdit.text = nextTxt;
        formulaEdit.cursorPosition = selS + (markerIdx >= 0 ? markerIdx : clean.length);
        formulaEdit.forceActiveFocus();
    }

    function setFormulaCode(code, eng) {
        _syncing = true;
        if (eng === "latex" || eng === "typst") engine = eng;
        formulaEdit.text = code;
        savedCode = code;
        StudioRouter.activeDirty = false;
        _syncing = false;
        renderDebounce.restart();
    }

    function initFromRouter() {
        lastGoodUrl = "";
        renderError = "";
        let payload = StudioRouter.activePayload || {};
        if (payload.fromCodeEditor) {
            setFormulaCode(String(payload.blockText || ""), payload.lang === "typst" ? "typst" : "latex");
            return;
        }
        if (activePath !== "") {
            let low = activePath.toLowerCase();
            if (low.endsWith(".tex")) engine = "latex";
            else if (low.endsWith(".typ")) engine = "typst";
            srcFileView.reload();
        } else {
            let defEng = StudioDepsService.has("typst") ? "typst" : (StudioDepsService.has("latex") && StudioDepsService.has("dvisvgm") ? "latex" : "typst");
            let sample = defEng === "typst"
                ? "integral_0^oo e^(-x^2) dif x = sqrt(pi)/2"
                : "\\int_{0}^{\\infty} e^{-x^2} \\, dx = \\frac{\\sqrt{\\pi}}{2}";
            setFormulaCode(sample, defEng);
        }
    }

    onActivePathChanged: initFromRouter()
    Component.onCompleted: {
        libFileView.reload();
        initFromRouter();
    }

    onEngineChanged: { renderError = ""; renderDebounce.restart(); }
    onInkModeChanged: renderDebounce.restart()
    onRenderDpiChanged: renderDebounce.restart()

    FileView {
        id: srcFileView
        path: (!fmRoot.fromCodeEditor && fmRoot.activePath !== "") ? fmRoot.activePath : ""
        blockLoading: false
        onLoaded: {
            let raw = (text() || "").trim();
            if (fmRoot.activePath.toLowerCase().endsWith(".math.json")) {
                try {
                    let obj = JSON.parse(raw || "{}");
                    fmRoot.setFormulaCode(String(obj.code || ""), obj.engine === "latex" ? "latex" : "typst");
                    return;
                } catch (e) {}
            }
            fmRoot.setFormulaCode(raw, fmRoot.engine);
        }
    }

    FileView {
        id: libFileView
        path: fmRoot.libPath
        blockLoading: false
        onLoaded: {
            try {
                let d = JSON.parse((text() || "").trim() || "{}");
                if (Array.isArray(d.history)) fmRoot.historyList = d.history.slice(0, 20);
                if (Array.isArray(d.favorites)) fmRoot.favoritesList = d.favorites;
            } catch (e) {}
            fmRoot._libLoaded = true;
        }
        onLoadFailed: {
            fmRoot._libLoaded = true;
            fmRoot.favoritesList = [
                { name: "Гауссов интеграл", engine: "latex", code: "\\int_{-\\infty}^{\\infty} e^{-x^2}\\,dx = \\sqrt{\\pi}" },
                { name: "Эйлер (Typst)", engine: "typst", code: "e^(i pi) + 1 = 0" },
                { name: "Квадратное ур-е", engine: "latex", code: "x = \\frac{-b \\pm \\sqrt{b^2 - 4ac}}{2a}" }
            ];
        }
    }

    function persistLibrary() {
        let payload = JSON.stringify({
            history: historyList.slice(0, 20),
            favorites: favoritesList
        }, null, 2);
        libSaveProc.command = ["python3", renderScript, "--write-text", libPath, payload];
        libSaveProc.running = false;
        libSaveProc.running = true;
    }

    function recordHistory(code, eng) {
        let c = String(code || "").trim();
        if (!c) return;
        let next = [{ engine: eng, code: c, ts: Date.now() }];
        for (let i = 0; i < historyList.length; i++) {
            if (historyList[i] && historyList[i].code !== c) next.push(historyList[i]);
            if (next.length >= 20) break;
        }
        historyList = next;
        persistLibrary();
    }

    function addFavorite() {
        let c = (formulaEdit.text || "").trim();
        if (!c) return;
        for (let i = 0; i < favoritesList.length; i++) {
            if (favoritesList[i].code === c && favoritesList[i].engine === engine) {
                showStatus("Уже в избранном", false);
                return;
            }
        }
        let next = favoritesList.slice();
        next.unshift({ name: c.slice(0, 24), engine: engine, code: c });
        favoritesList = next;
        persistLibrary();
        showStatus("Добавлено в избранное ★", false);
    }

    function triggerRender() {
        if (!engineAvailable) {
            rendering = false;
            return;
        }
        let code = (formulaEdit.text || "").trim();
        if (!code) return;
        renderGen++;
        let myGen = renderGen;
        rendering = true;
        let opts = {
            engine: engine,
            code: code,
            format: "svg",
            colorHex: inkHex,
            dpi: renderDpi,
            gen: myGen
        };
        renderProc.expectedGen = myGen;
        renderProc.command = ["python3", renderScript, "--render-formula", JSON.stringify(opts)];
        renderProc.running = false;
        renderProc.running = true;
    }

    function copyFormulaCode(wrapMode) {
        let c = (formulaEdit.text || "").trim();
        if (!c) return;
        let out = c;
        if (wrapMode === "inline") out = "$" + c + "$";
        else if (wrapMode === "block") out = "$$\n" + c + "\n$$";
        recordHistory(c, engine);
        Quickshell.execDetached(["wl-copy", "--", out]);
        showStatus("Скопировано (" + wrapMode + ")", false);
    }

    function exportFormula(fmt, copyClipboard) {
        let c = (formulaEdit.text || "").trim();
        if (!c) return;
        recordHistory(c, engine);
        if (!engineAvailable) {
            showStatus("Установите Typst или LaTeX для экспорта графики", true);
            return;
        }
        let outP = copyClipboard
            ? (Quickshell.env("HOME") + "/.cache/devx-studio/render-tmp/clip_formula_" + Date.now() + ".png")
            : (Quickshell.env("HOME") + "/Downloads/formula_" + Date.now() + "." + fmt);
        let opts = {
            engine: engine,
            code: c,
            format: fmt,
            colorHex: inkHex,
            dpi: renderDpi,
            gen: renderGen,
            outPath: outP
        };
        exportProc.copyMode = !!copyClipboard;
        exportProc.command = ["python3", renderScript, "--render-formula", JSON.stringify(opts)];
        exportProc.running = false;
        exportProc.running = true;
    }

    function saveFormulaFile() {
        let c = (formulaEdit.text || "").trim();
        if (fromCodeEditor) {
            recordHistory(c, engine);
            StudioRouter.applyBlockBack(c);
            return;
        }
        recordHistory(c, engine);
        let targetP = activePath;
        let payload = c;
        if (!targetP || targetP.toLowerCase().endsWith(".math.json")) {
            if (!targetP) targetP = Quickshell.env("HOME") + "/Documents/formula_" + Date.now() + ".math.json";
            payload = JSON.stringify({ engine: engine, code: c, updatedAt: Date.now() }, null, 2) + "\n";
        }
        saveFileProc.command = ["python3", renderScript, "--write-text", targetP, payload];
        saveFileProc.running = false;
        saveFileProc.running = true;
    }

    Connections {
        target: StudioRouter
        function onSaveActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "FormulaEditor") fmRoot.saveFormulaFile();
        }
        function onUndoActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "FormulaEditor") formulaEdit.undo();
        }
        function onRedoActiveStudioRequested() {
            if (StudioRouter.activeStudioId === "FormulaEditor") formulaEdit.redo();
        }
    }

    Process {
        id: renderProc
        property int expectedGen: 0
        stdout: StdioCollector {
            onStreamFinished: {
                if (renderProc.expectedGen !== fmRoot.renderGen) return;
                fmRoot.rendering = false;
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.gen !== undefined && res.gen !== fmRoot.renderGen) return;
                    if (!res.ok) {
                        fmRoot.renderError = res.error || "Ошибка синтаксиса формулы";
                        return;
                    }
                    fmRoot.renderError = "";
                    fmRoot.lastElapsedMs = res.elapsedMs || 0;
                    fmRoot.lastGoodUrl = "file://" + res.outPath + "?g=" + fmRoot.renderGen;
                } catch (e) {
                    fmRoot.renderError = "Ошибка разбора ответа рендера";
                }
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
                        fmRoot.showStatus(res.error || "Ошибка рендера", true);
                        return;
                    }
                    if (exportProc.copyMode) {
                        copyPngProc.command = ["python3", fmRoot.renderScript, "--copy-png", res.outPath];
                        copyPngProc.running = false;
                        copyPngProc.running = true;
                    } else {
                        fmRoot.showStatus("Сохранено: " + StudioRouter.shortenPath(res.outPath), false);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: copyPngProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) fmRoot.showStatus("Прозрачный PNG скопирован в буфер (wl-copy)", false);
                    else fmRoot.showStatus(res.error || "Ошибка wl-copy", true);
                } catch (e) {}
            }
        }
    }

    Process {
        id: saveFileProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok) {
                        fmRoot.savedCode = formulaEdit.text;
                        StudioRouter.activeDirty = false;
                        if (StudioRouter.activePath === "" && res.path) {
                            StudioRouter.activePath = res.path;
                            StudioRouter.recordRecent("FormulaEditor", res.path);
                        }
                        fmRoot.showStatus("Сохранено: " + StudioRouter.shortenPath(res.path), false);
                    }
                } catch (e) {}
            }
        }
    }

    Process { id: libSaveProc }

    // =========================================================================
    // MAIN UI LAYOUT
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // 1. Top Engine, Appearance & Export Strip
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            color: Qt.alpha(Theme.uiCard, 0.68)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                spacing: 6

                // Engine Switcher: Typst | LaTeX
                Repeater {
                    model: [
                        { id: "typst", label: "Typst", ok: StudioDepsService.has("typst") },
                        { id: "latex", label: "LaTeX", ok: StudioDepsService.hasAny(["latex", "pdflatex"]) && StudioDepsService.has("dvisvgm") }
                    ]
                    delegate: Rectangle {
                        id: fEng
                        required property var modelData
                        readonly property bool isCur: fmRoot.engine === modelData.id
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: feRow.implicitWidth + 14
                        radius: Theme.uiRad(6)
                        color: isCur ? Qt.alpha(Theme.uiAccent, 0.22) : Qt.alpha(Theme.uiText, 0.05)
                        border.width: 1; border.color: isCur ? Theme.uiAccent : Theme.uiBorder

                        Row {
                            id: feRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                color: fEng.modelData.ok ? Theme.uiSuccess : Theme.uiTextDim
                                opacity: fEng.modelData.ok ? 1.0 : 0.45
                            }
                            Text {
                                text: fEng.modelData.label
                                color: fEng.isCur ? Theme.uiAccent : Theme.uiText
                                font.family: Theme.uiFontDisplay; font.pixelSize: 10; font.bold: fEng.isCur
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: fmRoot.engine = fEng.modelData.id
                        }
                    }
                }

                // Preview Background Cycler
                FmBtn {
                    label: "Фон: " + (fmRoot.previewBg === "checker" ? "Шахматка" : (fmRoot.previewBg === "dark" ? "Тёмный" : "Светлый"))
                    onTriggered: {
                        if (fmRoot.previewBg === "checker") fmRoot.previewBg = "dark";
                        else if (fmRoot.previewBg === "dark") fmRoot.previewBg = "light";
                        else fmRoot.previewBg = "checker";
                    }
                }

                // Ink Color Cycler
                FmBtn {
                    label: "Цвет: " + (fmRoot.inkMode === "white" ? "Белый" : (fmRoot.inkMode === "black" ? "Чёрный" : "Акцент"))
                    onTriggered: {
                        if (fmRoot.inkMode === "accent") fmRoot.inkMode = "white";
                        else if (fmRoot.inkMode === "white") fmRoot.inkMode = "black";
                        else fmRoot.inkMode = "accent";
                    }
                }

                // DPI Cycler
                FmBtn {
                    label: fmRoot.renderDpi + " DPI"
                    mono: true
                    onTriggered: {
                        const dpis = [144, 240, 320, 480];
                        fmRoot.renderDpi = dpis[(dpis.indexOf(fmRoot.renderDpi) + 1) % dpis.length];
                    }
                }

                Item { Layout.fillWidth: true }

                FmBtn {
                    visible: fmRoot.fromCodeEditor
                    label: "✓ Применить в CodeEditor"
                    primary: true
                    onTriggered: fmRoot.saveFormulaFile()
                }
                FmBtn { label: "★"; onTriggered: fmRoot.addFavorite() }
                FmBtn { label: "Raw"; mono: true; onTriggered: fmRoot.copyFormulaCode("raw") }
                FmBtn { label: "$…$"; mono: true; onTriggered: fmRoot.copyFormulaCode("inline") }
                FmBtn { label: "$$…$$"; mono: true; onTriggered: fmRoot.copyFormulaCode("block") }
                FmBtn { label: "PNG → Буфер"; primary: !fmRoot.fromCodeEditor; onTriggered: fmRoot.exportFormula("png", true) }
                FmBtn { label: "SVG"; onTriggered: fmRoot.exportFormula("svg", false) }
                FmBtn { label: "PNG"; onTriggered: fmRoot.exportFormula("png", false) }
            }
        }

        // 2. Visual Symbol & Construct Palette (4 Tabs)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 82
            color: Qt.alpha(Theme.uiBg, 0.52)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: fmRoot.paletteTabs
                        delegate: FmBtn {
                            required property var modelData
                            required property int index
                            label: modelData.name
                            primary: fmRoot.paletteTab === index
                            onTriggered: fmRoot.paletteTab = index
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "Клик вставляет конструкцию в курсор"
                        color: Theme.uiTextDim
                        font.family: Theme.uiFontDisplay; font.pixelSize: 10
                    }
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: symRow.implicitWidth + 8
                    contentHeight: height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: symRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Repeater {
                            model: fmRoot.paletteTabs[fmRoot.paletteTab].items
                            delegate: Rectangle {
                                id: symChip
                                required property var modelData
                                height: 28
                                width: Math.max(30, symTxt.implicitWidth + 14)
                                radius: Theme.uiRad(6)
                                color: symM.containsMouse ? Theme.uiAccent : Qt.alpha(Theme.uiCard, 0.9)
                                border.width: 1; border.color: symM.containsMouse ? Theme.uiAccent : Theme.uiBorder
                                Text {
                                    id: symTxt
                                    anchors.centerIn: parent
                                    text: symChip.modelData.disp
                                    color: symM.containsMouse ? Theme.uiOnAccent : Theme.uiText
                                    font.family: Theme.uiFontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                MouseArea {
                                    id: symM
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: fmRoot.insertSnippet(symChip.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // 3. Main Body (Left: Preview + Code Input | Right: History & Favorites)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Left Column: Live Render Preview + Formula Code Editor
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Preview Stage
                Rectangle {
                    id: stage
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: fmRoot.previewBg === "dark" ? "#0f1117" : (fmRoot.previewBg === "light" ? "#f8f9fb" : (Theme.uiIsDark ? "#13151b" : "#e5e7eb"))
                    clip: true

                    // Checkerboard background
                    Canvas {
                        visible: fmRoot.previewBg === "checker"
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

                    // Graceful StudioDepCard when neither Typst nor LaTeX is installed
                    ColumnLayout {
                        visible: !fmRoot.engineAvailable
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 36, 480)
                        z: 10
                        StudioDepCard {
                            studioId: "FormulaEditor"
                            engineId: fmRoot.engine
                        }
                    }

                    Image {
                        visible: fmRoot.engineAvailable && fmRoot.lastGoodUrl !== ""
                        anchors.centerIn: parent
                        source: fmRoot.lastGoodUrl
                        cache: false
                        asynchronous: true
                        smooth: true
                        fillMode: Image.PreserveAspectFit
                        width: Math.min(parent.width - 48, Math.max(implicitWidth, 120))
                        height: Math.min(parent.height - 48, Math.max(implicitHeight, 64))
                        opacity: fmRoot.renderError !== "" ? 0.42 : (status === Image.Ready ? 1.0 : 0.0)
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.uiBorder }

                // Code Editor Box
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 150
                    color: Qt.alpha(Theme.uiBg, 0.85)
                    clip: true

                    Flickable {
                        anchors.fill: parent
                        anchors.margins: 10
                        contentHeight: Math.max(height, formulaEdit.paintedHeight + 24)
                        clip: true

                        TextEdit {
                            id: formulaEdit
                            width: parent.width
                            height: Math.max(parent.height, paintedHeight + 16)
                            color: Theme.uiText
                            selectionColor: Qt.alpha(Theme.uiAccent, 0.35)
                            selectByMouse: true
                            wrapMode: TextEdit.Wrap
                            font.family: EditorService.fontFamily
                            font.pixelSize: Math.max(12, Math.round(EditorService.fontSize + 1))
                            onTextChanged: {
                                if (fmRoot._syncing) return;
                                StudioRouter.activeDirty = (text !== fmRoot.savedCode);
                                renderDebounce.restart();
                            }
                        }
                    }
                }
            }

            // Right Panel: History (last 20) & Favorites
            Rectangle {
                Layout.preferredWidth: 260
                Layout.fillHeight: true
                color: Qt.alpha(Theme.uiCard, 0.78)
                Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: Theme.uiBorder }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        FmBtn { Layout.fillWidth: true; label: "История (" + fmRoot.historyList.length + ")"; primary: fmRoot.sideTab === 0; onTriggered: fmRoot.sideTab = 0 }
                        FmBtn { Layout.fillWidth: true; label: "★ (" + fmRoot.favoritesList.length + ")"; primary: fmRoot.sideTab === 1; onTriggered: fmRoot.sideTab = 1 }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 5
                        model: fmRoot.sideTab === 0 ? fmRoot.historyList : fmRoot.favoritesList
                        delegate: Rectangle {
                            id: libCard
                            required property var modelData
                            required property int index
                            width: ListView.view.width
                            height: 46
                            radius: Theme.uiRad(7)
                            color: libM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.14) : Qt.alpha(Theme.uiBg, 0.55)
                            border.width: 1; border.color: libM.containsMouse ? Theme.uiAccent : Theme.uiBorder

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 2
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: (libCard.modelData.engine || "tex").toUpperCase()
                                        color: Theme.uiAccent
                                        font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: libCard.modelData.name || ""
                                        color: Theme.uiTextDim
                                        font.family: Theme.uiFontDisplay; font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: fmRoot.sideTab === 1
                                        text: "×"
                                        color: Theme.uiDanger
                                        font.family: Theme.uiFontMono; font.pixelSize: 11
                                        MouseArea {
                                            anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                let next = fmRoot.favoritesList.slice();
                                                next.splice(libCard.index, 1);
                                                fmRoot.favoritesList = next;
                                                fmRoot.persistLibrary();
                                            }
                                        }
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: libCard.modelData.code || ""
                                    color: Theme.uiText
                                    font.family: Theme.uiFontMono; font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: libM
                                anchors.fill: parent
                                anchors.rightMargin: fmRoot.sideTab === 1 ? 18 : 0
                                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: fmRoot.setFormulaCode(libCard.modelData.code || "", libCard.modelData.engine || fmRoot.engine)
                            }
                        }
                    }
                }
            }
        }

        // 4. Bottom Status / Error Strip
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            color: fmRoot.renderError !== "" ? Qt.alpha(Theme.uiDanger, 0.16) : Qt.alpha(Theme.uiCard, 0.86)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; height: 1; color: fmRoot.renderError !== "" ? Theme.uiDanger : Theme.uiBorder }

            Text {
                anchors.fill: parent
                anchors.leftMargin: 12; anchors.rightMargin: 12
                verticalAlignment: Text.AlignVCenter
                text: {
                    if (fmRoot.renderError !== "") return "Ошибка: " + fmRoot.renderError;
                    if (fmRoot.statusMsg !== "") return fmRoot.statusMsg;
                    if (!fmRoot.engineAvailable) return "Конструктор активен · Копирование кода ($/$$/raw) работает без рендерера; для SVG/PNG поставьте typst";
                    return fmRoot.engine.toUpperCase() + " · " + fmRoot.lastElapsedMs + " мс · " + fmRoot.renderDpi + " DPI";
                }
                color: fmRoot.renderError !== ""
                       ? Theme.uiDanger
                       : (fmRoot.statusMsg !== "" ? (fmRoot.statusIsErr ? Theme.uiDanger : Theme.uiSuccess) : Theme.uiTextDim)
                font.family: Theme.uiFontMono; font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
    }

    component FmBtn: Rectangle {
        id: fb
        property string label: ""
        property bool primary: false
        property bool mono: false
        signal triggered()

        Layout.preferredHeight: 24
        Layout.preferredWidth: fbTxt.implicitWidth + 12
        radius: Theme.uiRad(5)
        color: primary
               ? (fbM.containsMouse ? Qt.lighter(Theme.uiAccent, 1.08) : Theme.uiAccent)
               : (fbM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.16) : Qt.alpha(Theme.uiText, 0.06))
        border.width: 1
        border.color: primary ? Theme.uiAccent : (fbM.containsMouse ? Theme.uiAccent : Theme.uiBorder)

        Text {
            id: fbTxt
            anchors.centerIn: parent
            text: fb.label
            color: fb.primary ? Theme.uiOnAccent : Theme.uiText
            font.family: fb.mono ? Theme.uiFontMono : Theme.uiFontDisplay
            font.pixelSize: 10
            font.bold: fb.primary
        }
        MouseArea {
            id: fbM
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: fb.triggered()
        }
    }
}
