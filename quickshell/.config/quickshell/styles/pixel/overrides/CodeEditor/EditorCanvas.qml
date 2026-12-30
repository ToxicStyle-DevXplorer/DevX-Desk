pragma ComponentBehavior: Bound
// =========================================================================
// [UX] EDITOR CANVAS — Flickable + TextEdit + Virtualized Line Gutter
// Features:
// - Optional org.kde.syntaxhighlighting via safe dynamic Loader
// - Auto-indent on Enter, Spaces-for-Tab (2/4), Shift+Tab unindent, Ctrl+/ comments
// - Active line highlight, smooth scroll to line, cursor/scroll preservation on resize
// =========================================================================
import QtQuick
import QtQuick.Controls
import "../../../../theme"
import "../../../../services"

Item {
    id: canvasRoot
    clip: true

    required property var editor

    property int cursorLine: 1
    property int cursorCol: 1
    property int totalLines: 1
    property bool _syncingFromBuffer: false
    property bool _syntaxLoadedOnce: false
    property bool _contentDirtyPending: false
    property bool _pendingRecountTotal: false
    property int _textRev: 0
    property string _cachedLowText: ""
    property int _cachedLowRev: -1
    property string _cachedQuery: ""
    property var _cachedHits: []
    property int _cachedHitsRev: -1
    property var contextBlock: null

    // Precompiled regex constants (avoid recompilation on every cursor move)
    readonly property var _reFenceOpen: /(?:^|\n)```(mermaid|plantuml|dot|graphviz)[ \t]*\n/gi
    readonly property var _reFenceCloseLine: /(?:^|\n)```(?:[ \t]*\n|[ \t]*$)/
    readonly property var _reFenceCloseAhead: /(?:^|\n)```(?=[ \t]*(?:\n|$))/
    readonly property var _reBlockMath: /\$\$([\s\S]*?)\$\$/g

    readonly property int monoSize: Math.max(9, Math.min(28, Math.round(EditorService.fontSize)))
    readonly property int gutterW: Math.max(58, String(totalLines).length * Math.round(monoSize * 0.72) + 32)
    readonly property real approxLineH: Math.max(16, Math.round(codeEdit.font.pixelSize * 1.42))

    Timer {
        id: ctxDetectTimer
        interval: 180
        repeat: false
        onTriggered: {
            if (EditorService.visible) canvasRoot.detectContextBlock();
        }
    }

    Timer {
        id: cursorStateTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (!canvasRoot._syncingFromBuffer && EditorService.visible) {
                EditorService.updateActiveCursorState(codeEdit.cursorPosition, flick.contentY);
            }
        }
    }

    Timer {
        id: metricsTimer
        interval: 18
        repeat: false
        onTriggered: {
            const recount = canvasRoot._pendingRecountTotal;
            canvasRoot._pendingRecountTotal = false;
            canvasRoot.updateLineMetrics(recount);
        }
    }

    Timer {
        id: contentSyncTimer
        interval: 140
        repeat: false
        onTriggered: canvasRoot.flushPendingContent()
    }

    function invalidateSearchCache(): void {
        _cachedLowText = "";
        _cachedLowRev = -1;
        _cachedQuery = "";
        _cachedHits = [];
        _cachedHitsRev = -1;
    }

    function flushPendingContent(): void {
        contentSyncTimer.stop();
        if (!_contentDirtyPending) return;
        _contentDirtyPending = false;
        if (!_syncingFromBuffer) {
            EditorService.updateActiveContent(codeEdit.text);
        }
    }

    function selectedShortText(): string {
        const s = codeEdit.selectedText || "";
        if (s.length > 0 && s.length < 80 && s.indexOf("\n") === -1) return s;
        return "";
    }

    function focusEdit(): void {
        codeEdit.forceActiveFocus();
    }

    function _countNewlinesFast(txt: string, limit: int): int {
        let count = 0;
        let idx = 0;
        while (idx < limit) {
            const nl = txt.indexOf("\n", idx);
            if (nl === -1 || nl >= limit) break;
            count++;
            idx = nl + 1;
        }
        return count;
    }

    function syncFromActiveTab(): void {
        contentSyncTimer.stop();
        metricsTimer.stop();
        _contentDirtyPending = false;
        _pendingRecountTotal = false;
        _textRev++;
        invalidateSearchCache();

        const t = EditorService.activeTab;
        if (!t || t.blockedReason !== "") {
            _syncingFromBuffer = true;
            codeEdit.text = "";
            totalLines = 1;
            cursorLine = 1;
            cursorCol = 1;
            contextBlock = null;
            _syncingFromBuffer = false;
            return;
        }
        _syncingFromBuffer = true;
        codeEdit.text = t.content || "";
        const clampedPos = Math.max(0, Math.min(codeEdit.text.length, t.cursorPos || 0));
        codeEdit.cursorPosition = clampedPos;
        updateLineMetrics(true);
        const targetY = t.scrollY || 0;
        const targetTab = t;
        Qt.callLater(() => {
            if (EditorService.activeTab !== targetTab) return;
            _syncingFromBuffer = true;
            flick.contentY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), targetY));
            _syncingFromBuffer = false;
        });
        _syncingFromBuffer = false;
    }

    function updateLineMetrics(recountTotal: bool): void {
        const txt = codeEdit.text || "";
        if (recountTotal) {
            if (!EditorService.wordWrap) {
                totalLines = Math.max(1, codeEdit.lineCount);
            } else {
                totalLines = Math.max(1, 1 + _countNewlinesFast(txt, txt.length));
            }
        }

        const pos = Math.max(0, Math.min(txt.length, codeEdit.cursorPosition));
        let ln = 1;
        let lastNl = -1;
        let idx = 0;
        while (idx < pos) {
            const nl = txt.indexOf("\n", idx);
            if (nl === -1 || nl >= pos) break;
            ln++;
            lastNl = nl;
            idx = nl + 1;
        }
        cursorLine = ln;
        cursorCol = pos - lastNl;
        if (EditorService.visible) {
            ctxDetectTimer.restart();
        }
    }

    function _scheduleLineMetrics(recountTotal: bool): void {
        if (recountTotal) _pendingRecountTotal = true;
        if (!metricsTimer.running) metricsTimer.start();
    }

    // Detect fenced mermaid/plantuml/dot blocks or $$...$$ / $...$ math under cursor
    function detectContextBlock(): void {
        if (!EditorService.visible) return;
        const txt = codeEdit.text || "";
        if (txt.length === 0) { contextBlock = null; return; }

        // Ultra-fast early exit when document has neither code fences nor math delimiters
        const hasFence = txt.indexOf("```") !== -1;
        const hasDollar = txt.indexOf("$") !== -1;
        if (!hasFence && !hasDollar) {
            if (contextBlock !== null) contextBlock = null;
            return;
        }

        const pos = Math.max(0, Math.min(txt.length, codeEdit.cursorPosition));

        // 1. Check fenced code block (```mermaid / ```plantuml / ```dot / ```graphviz)
        if (hasFence) {
            const searchStart = Math.max(0, pos - 8000);
            const before = txt.slice(searchStart, pos);
            if (before.indexOf("```") !== -1) {
                const fenceRe = _reFenceOpen;
                fenceRe.lastIndex = 0;
                let lastOpen = null;
                let m;
                while ((m = fenceRe.exec(before)) !== null) {
                    lastOpen = { lang: m[1].toLowerCase(), bodyStart: searchStart + m.index + m[0].length };
                }
                if (lastOpen !== null) {
                    const between = txt.slice(lastOpen.bodyStart, pos);
                    if (!_reFenceCloseLine.test(between)) {
                        const after = txt.slice(pos, Math.min(txt.length, pos + 8000));
                        const closeM = _reFenceCloseAhead.exec(after);
                        if (closeM) {
                            const bodyEnd = pos + closeM.index;
                            if (bodyEnd >= lastOpen.bodyStart) {
                                contextBlock = {
                                    studioId: "DiagramEditor",
                                    label: "Открыть в DiagramEditor",
                                    icon: "\uf542",
                                    lang: lastOpen.lang,
                                    text: txt.slice(lastOpen.bodyStart, bodyEnd),
                                    startIdx: lastOpen.bodyStart,
                                    endIdx: bodyEnd
                                };
                                return;
                            }
                        }
                    }
                }
            }
        }

        // 2. Check block math $$...$$ and inline math $...$
        if (hasDollar) {
            const mStart = Math.max(0, pos - 2000);
            const mEnd = Math.min(txt.length, pos + 2000);
            const win = txt.slice(mStart, mEnd);
            if (win.indexOf("$$") !== -1) {
                const relPos = pos - mStart;
                const ddRe = _reBlockMath;
                ddRe.lastIndex = 0;
                let m;
                while ((m = ddRe.exec(win)) !== null) {
                    const s = m.index;
                    const e = m.index + m[0].length;
                    if (relPos >= s && relPos <= e && m[1].trim().length > 0) {
                        contextBlock = {
                            studioId: "FormulaEditor",
                            label: "Править в FormulaEditor",
                            icon: "\uf661",
                            lang: "latex",
                            text: m[1].trim(),
                            startIdx: mStart + s + 2,
                            endIdx: mStart + e - 2
                        };
                        return;
                    }
                }
            }

            // 3. Check inline math $...$ on the current line (no lookbehind for full QML V4 compatibility)
            const lineStart = txt.lastIndexOf("\n", Math.max(0, pos - 1)) + 1;
            let lineEnd = txt.indexOf("\n", pos);
            if (lineEnd === -1) lineEnd = txt.length;
            const line = txt.slice(lineStart, lineEnd);
            if (line.indexOf("$") !== -1) {
                const relLinePos = pos - lineStart;
                let idx = 0;
                while (idx < line.length) {
                    const openPos = line.indexOf("$", idx);
                    if (openPos === -1) break;
                    if (openPos > 0 && line.charCodeAt(openPos - 1) === 92) { idx = openPos + 1; continue; }
                    if (openPos + 1 < line.length && line.charCodeAt(openPos + 1) === 36) { idx = openPos + 2; continue; }
                    let closePos = -1;
                    const maxK = Math.min(line.length, openPos + 301);
                    for (let k = openPos + 1; k < maxK; k++) {
                        if (line.charCodeAt(k) === 36 && line.charCodeAt(k - 1) !== 92) {
                            closePos = k;
                            break;
                        }
                    }
                    if (closePos === -1) break;
                    if (relLinePos >= openPos && relLinePos <= closePos) {
                        const inner = line.slice(openPos + 1, closePos).trim();
                        if (inner.length > 0) {
                            contextBlock = {
                                studioId: "FormulaEditor",
                                label: "Править в FormulaEditor",
                                icon: "\uf661",
                                lang: "latex",
                                text: inner,
                                startIdx: lineStart + openPos + 1,
                                endIdx: lineStart + closePos
                            };
                            return;
                        }
                    }
                    idx = closePos + 1;
                }
            }
        }

        contextBlock = null;
    }

    function applyStudioBlockPatch(newText: string, startIdx: int, endIdx: int): void {
        flushPendingContent();
        const txt = codeEdit.text || "";
        if (startIdx < 0 || endIdx < startIdx || endIdx > txt.length) return;
        const savedY = flick.contentY;
        const patch = String(newText || "");
        const nextTxt = String(txt.slice(0, startIdx) + patch + txt.slice(endIdx));
        _syncingFromBuffer = true;
        codeEdit.text = nextTxt;
        codeEdit.cursorPosition = Math.min(nextTxt.length, startIdx + patch.length);
        flick.contentY = savedY;
        _syncingFromBuffer = false;
        _textRev++;
        invalidateSearchCache();
        EditorService.updateActiveContent(nextTxt);
        updateLineMetrics(true);
    }

    function gotoLine(lineNumber: int): void {
        const target = Math.max(1, Math.min(totalLines, lineNumber || 1));
        const txt = codeEdit.text || "";
        let cur = 1;
        let pos = 0;
        while (cur < target && pos < txt.length) {
            const nl = txt.indexOf("\n", pos);
            if (nl === -1) break;
            pos = nl + 1;
            cur++;
        }
        codeEdit.cursorPosition = pos;
        updateLineMetrics(false);
        const rect = codeEdit.positionToRectangle(pos);
        const destY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), rect.y - flick.height * 0.28));
        scrollJumpAnim.to = destY;
        scrollJumpAnim.restart();
        codeEdit.forceActiveFocus();
    }

    function _getLowText(): string {
        if (_cachedLowRev !== _textRev) {
            _cachedLowText = (codeEdit.text || "").toLowerCase();
            _cachedLowRev = _textRev;
        }
        return _cachedLowText;
    }

    function _getHits(lowQ: string): var {
        if (_cachedHitsRev === _textRev && _cachedQuery === lowQ) {
            return _cachedHits;
        }
        const lowTxt = _getLowText();
        const hits = [];
        const step = Math.max(1, lowQ.length);
        let idx = 0;
        while (true) {
            const found = lowTxt.indexOf(lowQ, idx);
            if (found === -1) break;
            hits.push(found);
            idx = found + step;
        }
        _cachedHits = hits;
        _cachedQuery = lowQ;
        _cachedHitsRev = _textRev;
        return hits;
    }

    function findMatch(query: string, forward: bool): var {
        const q = String(query || "");
        if (!q) return { total: 0, current: 0 };
        const hits = _getHits(q.toLowerCase());
        if (hits.length === 0) return { total: 0, current: 0 };

        const selStart = codeEdit.selectionStart;
        let pickIdx = 0;
        if (forward) {
            pickIdx = 0;
            for (let i = 0; i < hits.length; i++) {
                if (hits[i] > selStart) { pickIdx = i; break; }
            }
        } else {
            pickIdx = hits.length - 1;
            for (let i = hits.length - 1; i >= 0; i--) {
                if (hits[i] < selStart) { pickIdx = i; break; }
            }
        }

        const start = hits[pickIdx];
        codeEdit.select(start, start + q.length);
        const rect = codeEdit.positionToRectangle(start);
        const destY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), rect.y - flick.height * 0.35));
        scrollJumpAnim.to = destY;
        scrollJumpAnim.restart();
        updateLineMetrics(false);
        return { total: hits.length, current: pickIdx + 1 };
    }

    function countMatches(query: string): int {
        const q = String(query || "").toLowerCase();
        if (!q) return 0;
        return _getHits(q).length;
    }

    // Smart Ctrl+/ line or selection comment toggle
    function toggleComment(): void {
        const t = EditorService.activeTab;
        if (!t || t.blockedReason !== "") return;
        flushPendingContent();
        const lang = t.manualLanguage || t.language || "Normal";
        const cfg = EditorService.commentPrefixForLang(lang);
        const pre = cfg.pre;
        const suf = cfg.suf;
        const preTrim = pre.trim();
        if (preTrim === "") return;

        const txt = codeEdit.text || "";
        const selS = Math.min(codeEdit.selectionStart, codeEdit.selectionEnd);
        const selE = Math.max(codeEdit.selectionStart, codeEdit.selectionEnd);
        const lineStart = txt.lastIndexOf("\n", Math.max(0, selS - 1)) + 1;
        let lineEnd = txt.indexOf("\n", selE);
        if (lineEnd === -1) lineEnd = txt.length;

        const lines = txt.slice(lineStart, lineEnd).split("\n");
        let allCommented = true;
        for (let i = 0; i < lines.length; i++) {
            const tr = lines[i].trim();
            if (tr === "") continue;
            if (!tr.startsWith(preTrim)) { allCommented = false; break; }
        }

        const outLines = [];
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line.trim() === "") {
                outLines.push(line);
                continue;
            }
            const leadLen = line.length - line.trimStart().length;
            const lead = line.slice(0, leadLen);
            let body = line.slice(leadLen);
            if (allCommented) {
                if (body.startsWith(pre)) body = body.slice(pre.length);
                else if (body.startsWith(preTrim)) body = body.slice(preTrim.length);
                if (suf !== "" && body.endsWith(suf)) body = body.slice(0, body.length - suf.length);
                outLines.push(lead + body);
            } else {
                outLines.push(lead + pre + body + suf);
            }
        }

        const replaced = outLines.join("\n");
        const newText = String(txt.slice(0, lineStart) + replaced + txt.slice(lineEnd));
        const savedY = flick.contentY;
        _syncingFromBuffer = true;
        codeEdit.text = newText;
        codeEdit.cursorPosition = Math.min(newText.length, lineStart + replaced.length);
        flick.contentY = savedY;
        _syncingFromBuffer = false;
        _textRev++;
        invalidateSearchCache();
        EditorService.updateActiveContent(newText);
        updateLineMetrics(false);
    }

    function insertIndentSpaces(unindent: bool): void {
        const spaces = " ".repeat(Math.max(1, EditorService.tabWidth));
        const txt = codeEdit.text || "";
        if (!unindent && codeEdit.selectionStart === codeEdit.selectionEnd) {
            codeEdit.insert(codeEdit.cursorPosition, spaces);
            return;
        }
        flushPendingContent();
        const selS = Math.min(codeEdit.selectionStart, codeEdit.selectionEnd);
        const selE = Math.max(codeEdit.selectionStart, codeEdit.selectionEnd);
        const lineStart = txt.lastIndexOf("\n", Math.max(0, selS - 1)) + 1;
        let lineEnd = txt.indexOf("\n", selE);
        if (lineEnd === -1) lineEnd = txt.length;

        const lines = txt.slice(lineStart, lineEnd).split("\n");
        for (let i = 0; i < lines.length; i++) {
            if (unindent) {
                if (lines[i].startsWith(spaces)) lines[i] = lines[i].slice(spaces.length);
                else if (lines[i].startsWith("\t")) lines[i] = lines[i].slice(1);
                else lines[i] = lines[i].replace(/^ {1,4}/, "");
            } else {
                lines[i] = spaces + lines[i];
            }
        }
        const replaced = lines.join("\n");
        const newText = String(txt.slice(0, lineStart) + replaced + txt.slice(lineEnd));
        const savedY = flick.contentY;
        _syncingFromBuffer = true;
        codeEdit.text = newText;
        codeEdit.cursorPosition = Math.min(newText.length, lineStart + replaced.length);
        flick.contentY = savedY;
        _syncingFromBuffer = false;
        _textRev++;
        invalidateSearchCache();
        EditorService.updateActiveContent(newText);
        updateLineMetrics(false);
    }

    function insertAutoIndentedNewline(): void {
        const txt = codeEdit.text || "";
        const pos = codeEdit.cursorPosition;
        const lineStart = txt.lastIndexOf("\n", Math.max(0, pos - 1)) + 1;
        const curLine = txt.slice(lineStart, pos);
        let wsEnd = 0;
        while (wsEnd < curLine.length) {
            const cc = curLine.charCodeAt(wsEnd);
            if (cc === 32 || cc === 9) wsEnd++;
            else break;
        }
        let indent = curLine.slice(0, wsEnd);
        const trimmed = curLine.trimEnd();
        if (trimmed.length > 0) {
            const lastChar = trimmed.charCodeAt(trimmed.length - 1);
            // '{' = 123, ':' = 58, '[' = 91, '(' = 40
            if (lastChar === 123 || lastChar === 58 || lastChar === 91 || lastChar === 40) {
                indent += " ".repeat(Math.max(1, EditorService.tabWidth));
            }
        }
        codeEdit.insert(pos, "\n" + indent);
    }

    // Reload buffer whenever active tab changes or reloads from disk
    Connections {
        target: EditorService
        function onBufferVersionChanged() {
            canvasRoot.syncFromActiveTab();
        }
        function onPendingGotoSeqChanged() {
            if (EditorService.pendingGotoLine > 0) {
                const ln = EditorService.pendingGotoLine;
                EditorService.pendingGotoLine = 0;
                Qt.callLater(() => canvasRoot.gotoLine(ln));
            }
        }
        function onFocusEditorRequested() {
            Qt.callLater(() => canvasRoot.focusEdit());
        }
        function onVisibleChanged() {
            if (EditorService.visible) {
                if (!canvasRoot._syntaxLoadedOnce) canvasRoot._syntaxLoadedOnce = true;
            } else {
                canvasRoot.flushPendingContent();
                ctxDetectTimer.stop();
                cursorStateTimer.stop();
                metricsTimer.stop();
                scrollJumpAnim.stop();
            }
        }
    }

    NumberAnimation {
        id: scrollJumpAnim
        target: flick
        property: "contentY"
        duration: Theme.uiPerfMode ? 0 : 180
        easing.type: Easing.OutCubic
    }

        // Line Number Gutter (viewport-virtualized + single GPU Translate!)
    Rectangle {
        id: gutterBg
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: canvasRoot.gutterW
        color: "#101924"
        clip: true
        z: 5

        // Blueprint minor grid inside gutter
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 2
            color: "#23374C"
        }

        // Subtle left inset shadow
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 3
            color: "#0A111A"
        }

        // Fixed delegate pool shifted by one GPU Translate (0 per-pixel delegate y recalculations)
        Item {
            id: gutterPool
            readonly property real lh: Math.max(14, codeEdit.cursorRectangle.height > 6 ? codeEdit.cursorRectangle.height : canvasRoot.approxLineH)
            readonly property int firstVis: Math.max(0, Math.floor((flick.contentY - 12) / lh) - 2)
            readonly property int poolCount: Math.max(0, Math.ceil(gutterBg.height / lh) + 6)
            readonly property int gutterFontPx: Math.max(9, Math.round(canvasRoot.monoSize - 1))

            x: 0
            y: 0
            width: gutterBg.width
            height: Math.round(poolCount * lh)
            transform: Translate {
                y: Math.round(12 + gutterPool.firstVis * gutterPool.lh - flick.contentY)
            }

            Repeater {
                model: gutterPool.poolCount
                delegate: Item {
                    id: gutterRow
                    required property int index
                    readonly property int lineNum: gutterPool.firstVis + index + 1
                    readonly property bool isCur: lineNum === canvasRoot.cursorLine
                    visible: lineNum <= canvasRoot.totalLines
                    x: 0
                    y: Math.round(index * gutterPool.lh)
                    width: gutterBg.width
                    height: Math.round(gutterPool.lh)

                    // Glowing golden pixel 4-point star next to active line (matches line 18!)
                    Text {
                        visible: gutterRow.isCur
                        anchors.left: parent.left
                        anchors.leftMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        text: "✦"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: "#FFE08A"
                        font.family: Theme.uiFontMono
                        font.pixelSize: 12
                        font.bold: true
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 11
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        text: gutterRow.lineNum < 10 ? ("0" + gutterRow.lineNum) : String(gutterRow.lineNum)
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        color: gutterRow.isCur ? "#FFE08A" : "#5B7490"
                        opacity: gutterRow.isCur ? 1.0 : 0.85
                        font.family: EditorService.fontFamily
                        font.pixelSize: gutterPool.gutterFontPx
                        font.bold: gutterRow.isCur
                    }
                }
            }
        }
    }

    // --- Deep Blueprint Background Grid behind Flickable ---
    Rectangle {
        id: blueprintBg
        anchors.left: gutterBg.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        color: "#131D29"
        z: 0

        Canvas {
            id: blueprintGridCanvas
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                if (width <= 0 || height <= 0) return;
                const ctx = getContext("2d");
                if (!ctx) return;
                ctx.imageSmoothingEnabled = false;
                ctx.clearRect(0, 0, width, height);

                const W = Math.round(width);
                const H = Math.round(height);

                // Minor 16px blueprint grid
                ctx.fillStyle = "#1B2A3A";
                for (let x = 0; x < W; x += 16) ctx.fillRect(x, 0, 1, H);
                for (let y = 0; y < H; y += 16) ctx.fillRect(0, y, W, 1);

                // Major 64px blueprint grid
                ctx.fillStyle = "#22364A";
                for (let x = 0; x < W; x += 64) ctx.fillRect(x, 0, 1, H);
                for (let y = 0; y < H; y += 64) ctx.fillRect(0, y, W, 1);

                // Subtle top & bottom inner recessed shadow
                ctx.fillStyle = "rgba(8, 12, 18, 0.45)";
                ctx.fillRect(0, 0, W, 3);
                ctx.fillRect(0, H - 3, W, 3);
            }
        }
    }

    // --- Main Scrollable Code Area ---
    Flickable {
        id: flick
        anchors.left: gutterBg.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        z: 2
        clip: true
        pixelAligned: true
        interactive: contentHeight > height || (!EditorService.wordWrap && contentWidth > width)
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: EditorService.wordWrap ? width : Math.max(width, codeEdit.implicitWidth + 44)
        contentHeight: Math.max(height, codeEdit.paintedHeight + 48)

        ScrollBar.vertical: ScrollBar {
            id: vScroll
            policy: ScrollBar.AsNeeded
            contentItem: Rectangle {
                implicitWidth: 6
                radius: 1
                color: vScroll.pressed ? "#F5C754" : "#8C6130"
                border.width: 1
                border.color: "#1E120A"
            }
            background: Rectangle {
                implicitWidth: 8
                color: "#0D151F"
            }
        }
        ScrollBar.horizontal: ScrollBar {
            id: hScroll
            policy: EditorService.wordWrap ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded
            contentItem: Rectangle {
                implicitHeight: 6
                radius: 1
                color: hScroll.pressed ? "#F5C754" : "#8C6130"
                border.width: 1
                border.color: "#1E120A"
            }
            background: Rectangle {
                implicitHeight: 8
                color: "#0D151F"
            }
        }

        onContentYChanged: {
            if (!canvasRoot._syncingFromBuffer) {
                cursorStateTimer.restart();
            }
        }

        // Warm Golden Active Line Highlight Bar (GPU Translate)
        Rectangle {
            visible: codeEdit.length > 0 || codeEdit.activeFocus
            x: 0
            y: 0
            width: Math.max(flick.width, flick.contentWidth)
            height: Math.max(16, Math.round(codeEdit.cursorRectangle.height))
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#42D9A040" }
                GradientStop { position: 0.45; color: "#26D9A040" }
                GradientStop { position: 1.0; color: "#0CD9A040" }
            }
            transform: Translate {
                y: Math.round(12 + codeEdit.cursorRectangle.y)
            }

            // Crisp top/bottom hairline golden glow on active line
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: "#55F5C754"
            }
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: "#38F5C754"
            }

            // Left solid gold accent bar
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 3
                color: "#F5C754"
            }
        }

        TextEdit {
            id: codeEdit
            x: 14
            y: 12
            width: EditorService.wordWrap ? Math.max(120, flick.width - 28) : Math.max(flick.width - 28, implicitWidth + 32)
            height: Math.max(flick.height - 24, paintedHeight + 24)
            textFormat: TextEdit.PlainText
            renderType: Text.QtRendering
            color: "#E4DFD3"
            selectionColor: "#4CE8B84B"
            selectedTextColor: "#FFF2D0"
            selectByMouse: true
            persistentSelection: true
            wrapMode: EditorService.wordWrap ? TextEdit.WrapAtWordBoundaryOrAnywhere : TextEdit.NoWrap
            font.family: EditorService.fontFamily
            font.pixelSize: canvasRoot.monoSize
            tabStopDistance: Math.max(16, Math.round(canvasRoot.monoSize * 0.62 * EditorService.tabWidth))
            readOnly: false

            onTextChanged: {
                if (canvasRoot._syncingFromBuffer) return;
                canvasRoot._textRev++;
                canvasRoot.invalidateSearchCache();
                const t = EditorService.activeTab;
                if (t && !t.isDirty) {
                    // Immediate first-edit sync so Modified dot appears with 0 lag
                    canvasRoot._contentDirtyPending = false;
                    contentSyncTimer.stop();
                    EditorService.updateActiveContent(text);
                } else {
                    canvasRoot._contentDirtyPending = true;
                    contentSyncTimer.restart();
                }
                canvasRoot._scheduleLineMetrics(true);
            }

            onCursorPositionChanged: {
                if (canvasRoot._syncingFromBuffer) return;
                canvasRoot._scheduleLineMetrics(false);
                cursorStateTimer.restart();
            }

            onCursorRectangleChanged: {
                if (canvasRoot._syncingFromBuffer) return;
                const cy = 12 + cursorRectangle.y;
                const ch = cursorRectangle.height;
                if (cy < flick.contentY + 16) {
                    flick.contentY = Math.max(0, cy - 16);
                } else if (cy + ch > flick.contentY + flick.height - 20) {
                    flick.contentY = Math.min(Math.max(0, flick.contentHeight - flick.height), cy + ch - flick.height + 24);
                }
                if (!EditorService.wordWrap) {
                    const cx = 12 + cursorRectangle.x;
                    if (cx < flick.contentX + 20) {
                        flick.contentX = Math.max(0, cx - 20);
                    } else if (cx > flick.contentX + flick.width - 28) {
                        flick.contentX = Math.max(0, cx - flick.width + 44);
                    }
                }
            }

            Keys.onPressed: (ev) => {
                const ctrl = Boolean(ev.modifiers & Qt.ControlModifier);

                if (ev.key === Qt.Key_Tab && !ctrl) {
                    canvasRoot.insertIndentSpaces(false);
                    ev.accepted = true;
                } else if (ev.key === Qt.Key_Backtab && !ctrl) {
                    canvasRoot.insertIndentSpaces(true);
                    ev.accepted = true;
                } else if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) && !ctrl) {
                    canvasRoot.insertAutoIndentedNewline();
                    ev.accepted = true;
                } else if (ctrl && ev.key === Qt.Key_Slash) {
                    canvasRoot.toggleComment();
                    ev.accepted = true;
                } else if (ctrl && (ev.key === Qt.Key_Equal || ev.key === Qt.Key_Plus)) {
                    EditorService.fontSize = Math.min(28, Math.round(EditorService.fontSize) + 1);
                    ev.accepted = true;
                } else if (ctrl && ev.key === Qt.Key_Minus) {
                    EditorService.fontSize = Math.max(9, Math.round(EditorService.fontSize) - 1);
                    ev.accepted = true;
                } else if (ctrl && ev.key === Qt.Key_0) {
                    EditorService.fontSize = 13;
                    ev.accepted = true;
                } else if (canvasRoot.editor.handleGlobalShortcut(ev)) {
                    ev.accepted = true;
                }
            }
        }
    }

    Connections {
        target: StudioRouter
        function onApplyCodeEditorBlockRequested(newText, startIdx, endIdx) {
            canvasRoot.applyStudioBlockPatch(newText, startIdx, endIdx);
        }
    }

    // Floating Context Pill («Открыть в DiagramEditor» / «Править в FormulaEditor»)
    Rectangle {
        id: studioContextPill
        readonly property var blk: canvasRoot.contextBlock
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 10
        anchors.rightMargin: 18
        z: 30
        visible: opacity > 0.01
        opacity: blk !== null ? 1.0 : 0.0
        height: 28
        width: Math.round(ctxPillRow.implicitWidth + 18)
        radius: 2
        color: ctxPillM.containsMouse ? "#694624" : "#382012"
        border.width: 2
        border.color: ctxPillM.containsMouse ? "#FFE08A" : "#C99955"

        Behavior on opacity { enabled: !Theme.uiPerfMode; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on color { enabled: !Theme.uiPerfMode; ColorAnimation { duration: 110 } }

        Row {
            id: ctxPillRow
            anchors.centerIn: parent
            spacing: 6
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: studioContextPill.blk ? (studioContextPill.blk.icon || "\uf08e") : ""
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: ctxPillM.containsMouse ? "#FFE08A" : "#F5C754"
                font.family: Theme.uiFontMono
                font.pixelSize: 11
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: studioContextPill.blk ? (studioContextPill.blk.label || "") : ""
                textFormat: Text.PlainText
                renderType: Text.QtRendering
                color: "#FFF2D0"
                font.family: canvasRoot.editor.forgeFont
                font.pixelSize: 10
                font.bold: true
            }
        }

        MouseArea {
            id: ctxPillM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                const blk = studioContextPill.blk;
                if (!blk) return;
                canvasRoot.flushPendingContent();
                StudioRouter.openBlockFromCodeEditor(
                    blk.studioId,
                    blk.text,
                    blk.lang,
                    blk.startIdx,
                    blk.endIdx,
                    { x: canvasRoot.editor.frameX, y: canvasRoot.editor.frameY, width: canvasRoot.editor.frameW, height: canvasRoot.editor.frameH }
                );
            }
        }
    }

    // --- Safe Dynamic Syntax Highlighter Loader (org.kde.syntaxhighlighting) ---
    // Kept alive after first async load so reopening the editor is instantaneous.
    Loader {
        id: syntaxLoader
        asynchronous: true
        active: canvasRoot._syntaxLoadedOnce || EditorService.visible
        source: Qt.resolvedUrl("SyntaxHighlighterBridge_UX.qml")
        onStatusChanged: {
            if (status === Loader.Error) {
                EditorService.syntaxHighlightingAvailable = false;
            }
        }
    }

    readonly property bool _syntaxReady: syntaxLoader.status === Loader.Ready && syntaxLoader.item !== null

    Binding {
        target: syntaxLoader.item
        property: "targetEdit"
        value: codeEdit
        when: canvasRoot._syntaxReady
    }
    Binding {
        target: syntaxLoader.item
        property: "fileName"
        value: EditorService.activeTab ? (EditorService.activeTab.name || "") : ""
        when: canvasRoot._syntaxReady
    }
    Binding {
        target: syntaxLoader.item
        property: "manualLanguage"
        value: EditorService.activeTab ? (EditorService.activeTab.manualLanguage || EditorService.activeTab.language || "") : ""
        when: canvasRoot._syntaxReady
    }
    Binding {
        target: syntaxLoader.item
        property: "themeName"
        value: EditorService.syntaxTheme
        when: canvasRoot._syntaxReady
    }
    Binding {
        target: syntaxLoader.item
        property: "isDark"
        value: true
        when: canvasRoot._syntaxReady
    }

    Component.onDestruction: {
        flushPendingContent();
        ctxDetectTimer.stop();
        cursorStateTimer.stop();
        metricsTimer.stop();
        scrollJumpAnim.stop();
    }
}
