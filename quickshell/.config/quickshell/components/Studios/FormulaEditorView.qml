pragma ComponentBehavior: Bound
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
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: fmRoot
    anchors.fill: parent

    readonly property string renderHelper: Quickshell.env("HOME") + "/.config/quickshell/scripts/studio_render_helper"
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
    property bool favPromptOpen: false
    property string favNameDraft: ""
    property string libSearchQuery: ""

    readonly property var filteredSideList: {
        const src = sideTab === 0 ? (historyList || []) : (favoritesList || []);
        const q = libSearchQuery.trim().toLowerCase();
        if (q === "") return src;
        const out = [];
        for (let i = 0; i < src.length; i++) {
            const it = src[i];
            if (!it) continue;
            const hay = ((it.name || "") + " " + (it.code || "") + " " + (it.engine || "")).toLowerCase();
            if (hay.indexOf(q) !== -1) out.push(it);
        }
        return out;
    }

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
            const low = activePath.toLowerCase();
            if (low.endsWith(".tex")) engine = "latex";
            else if (low.endsWith(".typ")) engine = "typst";
        } else {
            const defEng = StudioDepsService.has("typst") ? "typst" : (StudioDepsService.has("latex") && StudioDepsService.has("dvisvgm") ? "latex" : "typst");
            const sample = defEng === "typst"
                ? "integral_0^oo e^(-x^2) dif x = sqrt(pi)/2"
                : "\\int_{0}^{\\infty} e^{-x^2} \\, dx = \\frac{\\sqrt{\\pi}}{2}";
            setFormulaCode(sample, defEng);
        }
    }

    onActivePathChanged: initFromRouter()
    Component.onCompleted: initFromRouter()
    Component.onDestruction: {
        statusTimer.stop();
        renderDebounce.stop();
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
        if (!_libLoaded) return;
        const payload = JSON.stringify({
            history: historyList.slice(0, 20),
            favorites: favoritesList
        }, null, 2);
        libSaveProc.pendingStdin = payload;
        libSaveProc.command = [renderHelper, "--write-text-stdin", libPath];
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

    function openFavoritePrompt() {
        let c = (formulaEdit.text || "").trim();
        if (!c) return;
        // Prefill with existing name if already favorited
        let existingName = "";
        for (let i = 0; i < favoritesList.length; i++) {
            if (favoritesList[i].code === c && favoritesList[i].engine === engine) {
                existingName = favoritesList[i].name || "";
                break;
            }
        }
        favNameDraft = existingName;
        favPromptOpen = true;
    }

    function commitFavorite(customName) {
        let c = (formulaEdit.text || "").trim();
        favPromptOpen = false;
        if (!c) return;
        let nm = String(customName || "").trim() || c.slice(0, 24);
        let next = favoritesList.slice();
        for (let i = 0; i < next.length; i++) {
            if (next[i].code === c && next[i].engine === engine) {
                next[i] = Object.assign({}, next[i], { name: nm });
                favoritesList = next;
                persistLibrary();
                showStatus("Обновлено название избранного: " + nm, false);
                return;
            }
        }
        next.unshift({ name: nm, engine: engine, code: c });
        favoritesList = next;
        sideTab = 1;
        persistLibrary();
        showStatus("Добавлено в избранное ★: " + nm, false);
    }

    function removeFavoriteItem(item) {
        if (!item) return;
        favoritesList = favoritesList.filter(f => !(f.code === item.code && f.engine === item.engine && f.name === item.name));
        persistLibrary();
    }

    function clearHistory() {
        if (historyList.length === 0) return;
        historyList = [];
        persistLibrary();
        showStatus("История формул очищена", false);
    }

    function triggerRender() {
        if (!engineAvailable) {
            rendering = false;
            return;
        }
        const code = (formulaEdit.text || "").trim();
        if (!code) return;
        renderGen++;
        const myGen = renderGen;
        rendering = true;
        const opts = {
            engine: engine,
            code: code,
            format: "svg",
            colorHex: inkHex,
            dpi: renderDpi,
            gen: myGen
        };
        renderProc.expectedGen = myGen;
        renderProc.pendingStdin = JSON.stringify(opts);
        renderProc.command = [renderHelper, "--render-formula-stdin"];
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
        exportProc.pendingStdin = JSON.stringify(opts);
        exportProc.command = [renderHelper, "--render-formula-stdin"];
        exportProc.running = false;
        exportProc.running = true;
    }

    function saveFormulaFile() {
        const c = (formulaEdit.text || "").trim();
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
        saveFileProc.pendingStdin = payload;
        saveFileProc.command = [renderHelper, "--write-text-stdin", targetP];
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
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: { write(pendingStdin); pendingStdin = ""; stdinEnabled = false; }
        onRunningChanged: if (!running) stdinEnabled = true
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
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: { write(pendingStdin); pendingStdin = ""; stdinEnabled = false; }
        onRunningChanged: if (!running) stdinEnabled = true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse((text || "").trim() || "{}");
                    if (!res.ok) {
                        fmRoot.showStatus(res.error || "Ошибка рендера", true);
                        return;
                    }
                    if (exportProc.copyMode) {
                        copyPngProc.command = [fmRoot.renderHelper, "--copy-png", res.outPath];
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
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: { write(pendingStdin); pendingStdin = ""; stdinEnabled = false; }
        onRunningChanged: if (!running) stdinEnabled = true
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

    Process {
        id: libSaveProc
        property string pendingStdin: ""
        stdinEnabled: true
        onStarted: { write(pendingStdin); pendingStdin = ""; stdinEnabled = false; }
        onRunningChanged: if (!running) stdinEnabled = true
    }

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

                // Engine Switcher: Typst | LaTeX (iOS sliding pill)
                StudioSegmentedBar_UX {
                    trackHeight: 26
                    fontSize: 10
                    items: [
                        { value: "typst", label: "Typst", showDot: true, dotColor: StudioDepsService.has("typst") ? Theme.uiSuccess : Qt.alpha(Theme.uiTextDim, 0.45) },
                        { value: "latex", label: "LaTeX", showDot: true, dotColor: (StudioDepsService.hasAny(["latex", "pdflatex"]) && StudioDepsService.has("dvisvgm")) ? Theme.uiSuccess : Qt.alpha(Theme.uiTextDim, 0.45) }
                    ]
                    currentValue: fmRoot.engine
                    onSelected: (v) => fmRoot.engine = v
                }

                // Preview Background Cycler
                StudioButton_UX {
                    implicitHeight: 26; fontSize: 10
                    label: "Фон: " + (fmRoot.previewBg === "checker" ? "Шахматка" : (fmRoot.previewBg === "dark" ? "Тёмный" : "Светлый"))
                    onTriggered: {
                        if (fmRoot.previewBg === "checker") fmRoot.previewBg = "dark";
                        else if (fmRoot.previewBg === "dark") fmRoot.previewBg = "light";
                        else fmRoot.previewBg = "checker";
                    }
                }

                // Ink Color Cycler
                StudioButton_UX {
                    implicitHeight: 26; fontSize: 10
                    label: "Цвет: " + (fmRoot.inkMode === "white" ? "Белый" : (fmRoot.inkMode === "black" ? "Чёрный" : "Акцент"))
                    onTriggered: {
                        if (fmRoot.inkMode === "accent") fmRoot.inkMode = "white";
                        else if (fmRoot.inkMode === "white") fmRoot.inkMode = "black";
                        else fmRoot.inkMode = "accent";
                    }
                }

                // DPI Cycler
                StudioButton_UX {
                    implicitHeight: 26; hPad: 8; fontSize: 10
                    label: fmRoot.renderDpi + " DPI"
                    mono: true
                    onTriggered: {
                        const dpis = [144, 240, 320, 480];
                        fmRoot.renderDpi = dpis[(dpis.indexOf(fmRoot.renderDpi) + 1) % dpis.length];
                    }
                }

                Item { Layout.fillWidth: true }

                StudioButton_UX {
                    implicitHeight: 26; fontSize: 10
                    visible: fmRoot.fromCodeEditor
                    label: "✓ Применить в CodeEditor"
                    primary: true
                    onTriggered: fmRoot.saveFormulaFile()
                }
                StudioButton_UX { implicitHeight: 26; hPad: 8; fontSize: 10; active: fmRoot.favPromptOpen; label: "★"; onTriggered: fmRoot.openFavoritePrompt() }
                StudioButton_UX { implicitHeight: 26; hPad: 7; fontSize: 10; label: "Raw"; mono: true; onTriggered: fmRoot.copyFormulaCode("raw") }
                StudioButton_UX { implicitHeight: 26; hPad: 7; fontSize: 10; label: "$…$"; mono: true; onTriggered: fmRoot.copyFormulaCode("inline") }
                StudioButton_UX { implicitHeight: 26; hPad: 7; fontSize: 10; label: "$$…$$"; mono: true; onTriggered: fmRoot.copyFormulaCode("block") }
                StudioButton_UX { implicitHeight: 26; fontSize: 10; label: "PNG → Буфер"; primary: !fmRoot.fromCodeEditor; onTriggered: fmRoot.exportFormula("png", true) }
                StudioButton_UX { implicitHeight: 26; hPad: 7; fontSize: 10; label: "SVG"; onTriggered: fmRoot.exportFormula("svg", false) }
                StudioButton_UX { implicitHeight: 26; hPad: 7; fontSize: 10; label: "PNG"; onTriggered: fmRoot.exportFormula("png", false) }
            }
        }

        // 1b. Lazy Inline Named-Favorite Prompt Bar
        Loader {
            active: fmRoot.favPromptOpen
            visible: active
            Layout.fillWidth: true
            Layout.preferredHeight: active ? 38 : 0
            sourceComponent: Rectangle {
                color: Qt.alpha(Theme.uiAccent, 0.12)
                Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiAccent }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10; anchors.rightMargin: 10
                    spacing: 8
                    Text {
                        text: "★ Название формулы:"
                        textFormat: Text.PlainText
                        color: Theme.uiAccent
                        font.family: Theme.uiFontDisplay; font.pixelSize: 11; font.bold: true
                    }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 26
                        radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiBg, 0.9)
                        border.width: 1; border.color: Theme.uiAccent
                        TextInput {
                            id: favNameIn
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            text: fmRoot.favNameDraft
                            color: Theme.uiText; font.family: Theme.uiFontDisplay; font.pixelSize: 11
                            selectByMouse: true; clip: true
                            Component.onCompleted: { forceActiveFocus(); selectAll(); }
                            onAccepted: fmRoot.commitFavorite(text)
                            Keys.onEscapePressed: fmRoot.favPromptOpen = false
                            Text {
                                visible: favNameIn.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Например: Интеграл Гаусса, Теорема Байеса…"
                                textFormat: Text.PlainText
                                color: Theme.uiTextDim; opacity: 0.6; font.family: Theme.uiFontDisplay; font.pixelSize: 10
                            }
                        }
                    }
                    StudioButton_UX { implicitHeight: 24; fontSize: 10; primary: true; label: "Сохранить ★"; onTriggered: fmRoot.commitFavorite(favNameIn.text) }
                    StudioButton_UX { implicitHeight: 24; hPad: 8; fontSize: 10; label: "Отмена"; onTriggered: fmRoot.favPromptOpen = false }
                }
            }
        }

        // 2. Visual Symbol & Construct Palette (4 Tabs)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 84
            color: Qt.alpha(Theme.uiBg, 0.52)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: Theme.uiBorder }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    StudioSegmentedBar_UX {
                        trackHeight: 26
                        fontSize: 10
                        items: [
                            { value: "0", label: "Обычные" },
                            { value: "1", label: "Матанализ" },
                            { value: "2", label: "Линал / Матрицы" },
                            { value: "3", label: "Греческий и логика" }
                        ]
                        currentValue: String(fmRoot.paletteTab)
                        onSelected: (v) => fmRoot.paletteTab = Number(v)
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "Клик вставляет конструкцию в курсор"
                        textFormat: Text.PlainText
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

                    // Lazy GPU-cached checkerboard background
                    Loader {
                        active: fmRoot.previewBg === "checker"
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
                            textFormat: TextEdit.PlainText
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

                    StudioSegmentedBar_UX {
                        Layout.fillWidth: true
                        trackHeight: 28
                        fontSize: 10
                        items: [
                            { value: "0", label: "История (" + fmRoot.historyList.length + ")" },
                            { value: "1", label: "★ (" + fmRoot.favoritesList.length + ")" }
                        ]
                        currentValue: String(fmRoot.sideTab)
                        onSelected: (v) => fmRoot.sideTab = Number(v)
                    }

                    // Search / Filter + Clear History
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 26
                            radius: Theme.uiRad(6); color: Qt.alpha(Theme.uiBg, 0.78)
                            border.width: 1; border.color: libSearchIn.activeFocus ? Theme.uiAccent : Theme.uiBorder
                            TextInput {
                                id: libSearchIn
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                text: fmRoot.libSearchQuery
                                onTextEdited: fmRoot.libSearchQuery = text
                                color: Theme.uiText; font.family: Theme.uiFontMono; font.pixelSize: 10
                                selectByMouse: true; clip: true
                                Text {
                                    visible: libSearchIn.text === ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "\uf002 Фильтр..."
                                    textFormat: Text.PlainText
                                    color: Theme.uiTextDim; opacity: 0.6; font.family: Theme.uiFontMono; font.pixelSize: 10
                                }
                            }
                        }
                        StudioButton_UX {
                            visible: fmRoot.sideTab === 0 && fmRoot.historyList.length > 0
                            compact: true; danger: true; hPad: 6
                            label: "\uf1f8"
                            mono: true
                            onTriggered: fmRoot.clearHistory()
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        reuseItems: true
                        pixelAligned: true
                        boundsBehavior: Flickable.StopAtBounds
                        spacing: 5
                        model: fmRoot.filteredSideList
                        delegate: Rectangle {
                            id: libCard
                            required property var modelData
                            required property int index
                            width: ListView.view ? ListView.view.width : 240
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
                                        textFormat: Text.PlainText
                                        color: Theme.uiAccent
                                        font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: libCard.modelData.name || ""
                                        textFormat: Text.PlainText
                                        color: Theme.uiTextDim
                                        font.family: Theme.uiFontDisplay; font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: fmRoot.sideTab === 1
                                        text: "×"
                                        textFormat: Text.PlainText
                                        color: Theme.uiDanger
                                        font.family: Theme.uiFontMono; font.pixelSize: 11
                                        MouseArea {
                                            anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor
                                            onClicked: fmRoot.removeFavoriteItem(libCard.modelData)
                                        }
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: libCard.modelData.code || ""
                                    textFormat: Text.PlainText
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
}
