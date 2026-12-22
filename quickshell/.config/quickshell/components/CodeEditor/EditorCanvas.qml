// =========================================================================
// [UX] EDITOR CANVAS — Flickable + TextEdit + Virtualized Line Gutter
// Features:
// - Optional org.kde.syntaxhighlighting via safe dynamic Loader
// - Auto-indent on Enter, Spaces-for-Tab (2/4), Shift+Tab unindent, Ctrl+/ comments
// - Active line highlight, smooth scroll to line, cursor/scroll preservation on resize
// =========================================================================
import QtQuick
import QtQuick.Controls
import "../../theme"
import "../../services"

Item {
    id: canvasRoot

    required property var editor

    property int cursorLine: 1
    property int cursorCol: 1
    property int totalLines: 1
    property bool _syncingFromBuffer: false
    property bool _syntaxLoadedOnce: false
    property var contextBlock: null

    Timer {
        id: ctxDetectTimer
        interval: 180
        repeat: false
        onTriggered: canvasRoot.detectContextBlock()
    }

    Timer {
        id: cursorStateTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (!canvasRoot._syncingFromBuffer) {
                EditorService.updateActiveCursorState(codeEdit.cursorPosition, flick.contentY);
            }
        }
    }

    readonly property int monoSize: Math.max(9, Math.min(28, Math.round(EditorService.fontSize)))
    readonly property int gutterW: Math.max(44, String(totalLines).length * Math.round(monoSize * 0.68) + 22)
    readonly property real approxLineH: Math.max(16, Math.round(codeEdit.font.pixelSize * 1.42))

    function focusEdit() {
        codeEdit.forceActiveFocus();
    }

    function syncFromActiveTab() {
        let t = EditorService.activeTab;
        if (!t || t.blockedReason !== "") {
            _syncingFromBuffer = true;
            codeEdit.text = "";
            totalLines = 1;
            cursorLine = 1;
            cursorCol = 1;
            _syncingFromBuffer = false;
            return;
        }
        _syncingFromBuffer = true;
        codeEdit.text = t.content || "";
        let clampedPos = Math.max(0, Math.min(codeEdit.text.length, t.cursorPos || 0));
        codeEdit.cursorPosition = clampedPos;
        updateLineMetrics(true);
        let targetY = t.scrollY || 0;
        let targetTab = t;
        Qt.callLater(() => {
            if (EditorService.activeTab !== targetTab) return;
            _syncingFromBuffer = true;
            flick.contentY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), targetY));
            _syncingFromBuffer = false;
        });
        _syncingFromBuffer = false;
    }

    function updateLineMetrics(recountTotal) {
        let txt = codeEdit.text || "";
        if (recountTotal !== false) {
            let lines = 1;
            for (let i = 0; i < txt.length; i++) {
                if (txt.charCodeAt(i) === 10) lines++;
            }
            totalLines = Math.max(1, lines);
        }

        let pos = Math.max(0, Math.min(txt.length, codeEdit.cursorPosition));
        let ln = 1;
        let lastNl = -1;
        for (let i = 0; i < pos; i++) {
            if (txt.charCodeAt(i) === 10) {
                ln++;
                lastNl = i;
            }
        }
        cursorLine = ln;
        cursorCol = pos - lastNl;
        ctxDetectTimer.restart();
    }

    // Detect fenced mermaid/plantuml/dot blocks or $$...$$ / $...$ math under cursor
    function detectContextBlock() {
        let txt = codeEdit.text || "";
        let pos = Math.max(0, Math.min(txt.length, codeEdit.cursorPosition));
        if (txt.length === 0) { contextBlock = null; return; }

        // 1. Check fenced code block (```mermaid / ```plantuml / ```dot / ```graphviz)
        let searchStart = Math.max(0, pos - 8000);
        let before = txt.slice(searchStart, pos);
        let fenceRe = /(?:^|\n)```(mermaid|plantuml|dot|graphviz)[ \t]*\n/gi;
        let lastOpen = null;
        let m;
        while ((m = fenceRe.exec(before)) !== null) {
            lastOpen = { lang: m[1].toLowerCase(), bodyStart: searchStart + m.index + m[0].length };
        }
        if (lastOpen !== null) {
            let between = txt.slice(lastOpen.bodyStart, pos);
            if (!/(?:^|\n)```(?:[ \t]*\n|[ \t]*$)/.test(between)) {
                let after = txt.slice(pos, Math.min(txt.length, pos + 8000));
                let closeM = /(?:^|\n)```(?=[ \t]*(?:\n|$))/.exec(after);
                if (closeM) {
                    let bodyEnd = pos + closeM.index;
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

        // 2. Check block math $$...$$
        let mStart = Math.max(0, pos - 2000);
        let mEnd = Math.min(txt.length, pos + 2000);
        let win = txt.slice(mStart, mEnd);
        let relPos = pos - mStart;
        let ddRe = /\$\$([\s\S]*?)\$\$/g;
        while ((m = ddRe.exec(win)) !== null) {
            let s = m.index;
            let e = m.index + m[0].length;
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

        // 3. Check inline math $...$ on the current line (no lookbehind for full QML V4 compatibility)
        let lineStart = txt.lastIndexOf("\n", Math.max(0, pos - 1)) + 1;
        let lineEnd = txt.indexOf("\n", pos);
        if (lineEnd === -1) lineEnd = txt.length;
        let line = txt.slice(lineStart, lineEnd);
        let relLinePos = pos - lineStart;
        let idx = 0;
        while (idx < line.length) {
            let openPos = line.indexOf("$", idx);
            if (openPos === -1) break;
            if (openPos > 0 && line.charAt(openPos - 1) === "\\") { idx = openPos + 1; continue; }
            if (openPos + 1 < line.length && line.charAt(openPos + 1) === "$") { idx = openPos + 2; continue; }
            let closePos = -1;
            for (let k = openPos + 1; k < line.length && k - openPos <= 300; k++) {
                if (line.charAt(k) === "$" && line.charAt(k - 1) !== "\\") {
                    closePos = k;
                    break;
                }
            }
            if (closePos === -1) break;
            if (relLinePos >= openPos && relLinePos <= closePos) {
                let inner = line.slice(openPos + 1, closePos).trim();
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

        contextBlock = null;
    }

    function applyStudioBlockPatch(newText, startIdx, endIdx) {
        let txt = codeEdit.text || "";
        if (startIdx < 0 || endIdx < startIdx || endIdx > txt.length) return;
        let savedY = flick.contentY;
        let nextTxt = txt.slice(0, startIdx) + String(newText || "") + txt.slice(endIdx);
        codeEdit.text = nextTxt;
        codeEdit.cursorPosition = Math.min(nextTxt.length, startIdx + String(newText || "").length);
        flick.contentY = savedY;
        EditorService.updateActiveContent(nextTxt);
        updateLineMetrics();
    }

    function gotoLine(lineNumber) {
        let target = Math.max(1, Math.min(totalLines, parseInt(lineNumber) || 1));
        let txt = codeEdit.text || "";
        let cur = 1;
        let pos = 0;
        while (cur < target && pos < txt.length) {
            let nl = txt.indexOf("\n", pos);
            if (nl === -1) break;
            pos = nl + 1;
            cur++;
        }
        codeEdit.cursorPosition = pos;
        updateLineMetrics();
        // Smooth scroll keeping target line comfortably in upper third
        let rect = codeEdit.positionToRectangle(pos);
        let destY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), rect.y - flick.height * 0.28));
        scrollJumpAnim.to = destY;
        scrollJumpAnim.restart();
        codeEdit.forceActiveFocus();
    }

    function findMatch(query, forward) {
        let q = String(query || "");
        if (!q) return { total: 0, current: 0 };
        let txt = codeEdit.text || "";
        let lowTxt = txt.toLowerCase();
        let lowQ = q.toLowerCase();

        let hits = [];
        let idx = 0;
        while (true) {
            let found = lowTxt.indexOf(lowQ, idx);
            if (found === -1) break;
            hits.push(found);
            idx = found + Math.max(1, lowQ.length);
        }
        if (hits.length === 0) return { total: 0, current: 0 };

        let curPos = codeEdit.cursorPosition;
        let pickIdx = 0;
        if (forward) {
            pickIdx = 0;
            for (let i = 0; i < hits.length; i++) {
                if (hits[i] > codeEdit.selectionStart) { pickIdx = i; break; }
            }
        } else {
            pickIdx = hits.length - 1;
            for (let i = hits.length - 1; i >= 0; i--) {
                if (hits[i] < codeEdit.selectionStart) { pickIdx = i; break; }
            }
        }

        let start = hits[pickIdx];
        codeEdit.select(start, start + q.length);
        let rect = codeEdit.positionToRectangle(start);
        let destY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), rect.y - flick.height * 0.35));
        scrollJumpAnim.to = destY;
        scrollJumpAnim.restart();
        updateLineMetrics();
        return { total: hits.length, current: pickIdx + 1 };
    }

    function countMatches(query) {
        let q = String(query || "").toLowerCase();
        if (!q) return 0;
        let lowTxt = (codeEdit.text || "").toLowerCase();
        let count = 0;
        let idx = 0;
        while (true) {
            let found = lowTxt.indexOf(q, idx);
            if (found === -1) break;
            count++;
            idx = found + Math.max(1, q.length);
        }
        return count;
    }

    // Smart Ctrl+/ line or selection comment toggle
    function toggleComment() {
        let t = EditorService.activeTab;
        if (!t || t.blockedReason !== "") return;
        let lang = t.manualLanguage || t.language || "Normal";
        let cfg = EditorService.commentPrefixForLang(lang);
        let pre = cfg.pre;
        let suf = cfg.suf;
        let preTrim = pre.trim();

        let txt = codeEdit.text || "";
        let selS = Math.min(codeEdit.selectionStart, codeEdit.selectionEnd);
        let selE = Math.max(codeEdit.selectionStart, codeEdit.selectionEnd);
        let lineStart = txt.lastIndexOf("\n", Math.max(0, selS - 1)) + 1;
        let lineEnd = txt.indexOf("\n", selE);
        if (lineEnd === -1) lineEnd = txt.length;

        let block = txt.slice(lineStart, lineEnd);
        let lines = block.split("\n");

        let allCommented = true;
        for (let i = 0; i < lines.length; i++) {
            let tr = lines[i].trim();
            if (tr === "") continue;
            if (!tr.startsWith(preTrim)) { allCommented = false; break; }
        }

        let outLines = [];
        for (let i = 0; i < lines.length; i++) {
            let line = lines[i];
            if (line.trim() === "") {
                outLines.push(line);
                continue;
            }
            let leadLen = line.length - line.trimStart().length;
            let lead = line.slice(0, leadLen);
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

        let replaced = outLines.join("\n");
        let newText = txt.slice(0, lineStart) + replaced + txt.slice(lineEnd);
        let savedY = flick.contentY;
        codeEdit.text = newText;
        codeEdit.cursorPosition = Math.min(newText.length, lineStart + replaced.length);
        flick.contentY = savedY;
        EditorService.updateActiveContent(newText);
        updateLineMetrics();
    }

    function insertIndentSpaces(unindent) {
        let spaces = "";
        for (let i = 0; i < EditorService.tabWidth; i++) spaces += " ";
        let txt = codeEdit.text || "";
        if (!unindent && codeEdit.selectionStart === codeEdit.selectionEnd) {
            codeEdit.insert(codeEdit.cursorPosition, spaces);
            return;
        }
        let selS = Math.min(codeEdit.selectionStart, codeEdit.selectionEnd);
        let selE = Math.max(codeEdit.selectionStart, codeEdit.selectionEnd);
        let lineStart = txt.lastIndexOf("\n", Math.max(0, selS - 1)) + 1;
        let lineEnd = txt.indexOf("\n", selE);
        if (lineEnd === -1) lineEnd = txt.length;

        let lines = txt.slice(lineStart, lineEnd).split("\n");
        for (let i = 0; i < lines.length; i++) {
            if (unindent) {
                if (lines[i].startsWith(spaces)) lines[i] = lines[i].slice(spaces.length);
                else if (lines[i].startsWith("\t")) lines[i] = lines[i].slice(1);
                else lines[i] = lines[i].replace(/^ {1,4}/, "");
            } else {
                lines[i] = spaces + lines[i];
            }
        }
        let replaced = lines.join("\n");
        let savedY = flick.contentY;
        codeEdit.text = txt.slice(0, lineStart) + replaced + txt.slice(lineEnd);
        codeEdit.cursorPosition = Math.min(codeEdit.text.length, lineStart + replaced.length);
        flick.contentY = savedY;
        EditorService.updateActiveContent(codeEdit.text);
        updateLineMetrics();
    }

    function insertAutoIndentedNewline() {
        let txt = codeEdit.text || "";
        let pos = codeEdit.cursorPosition;
        let lineStart = txt.lastIndexOf("\n", Math.max(0, pos - 1)) + 1;
        let curLine = txt.slice(lineStart, pos);
        let m = curLine.match(/^[ \t]*/);
        let indent = m ? m[0] : "";
        let trimmed = curLine.trimEnd();
        if (trimmed.endsWith("{") || trimmed.endsWith(":") || trimmed.endsWith("[") || trimmed.endsWith("(")) {
            for (let i = 0; i < EditorService.tabWidth; i++) indent += " ";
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
                let ln = EditorService.pendingGotoLine;
                EditorService.pendingGotoLine = 0;
                Qt.callLater(() => canvasRoot.gotoLine(ln));
            }
        }
        function onFocusEditorRequested() {
            Qt.callLater(() => canvasRoot.focusEdit());
        }
    }

    NumberAnimation {
        id: scrollJumpAnim
        target: flick
        property: "contentY"
        duration: 180
        easing.type: Easing.OutCubic
    }

    // --- Line Number Gutter (viewport-virtualized: renders ONLY visible lines!) ---
    Rectangle {
        id: gutterBg
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: canvasRoot.gutterW
        color: editor.cGutterBg
        clip: true

        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 1
            color: editor.cBorder
        }

        // Synchronized line numbers container (fixed pool, zero delegate churn)
        Item {
            readonly property real lh: Math.max(14, codeEdit.cursorRectangle.height > 6 ? codeEdit.cursorRectangle.height : canvasRoot.approxLineH)
            readonly property int firstVis: Math.max(0, Math.floor((flick.contentY - 12) / lh) - 2)
            readonly property int poolCount: Math.max(0, Math.ceil(gutterBg.height / lh) + 6)

            anchors.fill: parent
            clip: true

            Repeater {
                model: parent.poolCount
                delegate: Text {
                    required property int index
                    readonly property int lineNum: parent.firstVis + index + 1
                    readonly property bool isCur: lineNum === canvasRoot.cursorLine
                    visible: lineNum <= canvasRoot.totalLines
                    x: 4
                    y: Math.round(12 + (lineNum - 1) * parent.lh - flick.contentY)
                    width: gutterBg.width - 14
                    height: Math.round(parent.lh)
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignRight
                    text: String(lineNum)
                    color: isCur ? editor.cAccent : editor.cTextDim
                    opacity: isCur ? 1.0 : 0.56
                    font.family: EditorService.fontFamily
                    font.pixelSize: Math.max(9, Math.round(canvasRoot.monoSize - 1))
                    font.bold: isCur
                }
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
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: EditorService.wordWrap ? width : Math.max(width, codeEdit.paintedWidth + 40)
        contentHeight: Math.max(height, codeEdit.paintedHeight + 48)

        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        ScrollBar.horizontal: ScrollBar { policy: EditorService.wordWrap ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded }

        onContentYChanged: {
            if (!canvasRoot._syncingFromBuffer) {
                cursorStateTimer.restart();
            }
        }

        // Soft Active Line Highlight
        Rectangle {
            visible: codeEdit.text.length > 0 || codeEdit.activeFocus
            x: 0
            y: Math.round(12 + codeEdit.cursorRectangle.y)
            width: Math.max(flick.width, flick.contentWidth)
            height: Math.max(16, Math.round(codeEdit.cursorRectangle.height))
            color: editor.cActiveLineBg

            // Left accent tick for Tactical HUD / DevX styles
            Rectangle {
                visible: EditorService.stylePreset === "hud" || EditorService.stylePreset === "devx"
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 2
                color: editor.cAccent
                opacity: 0.85
            }
        }

        TextEdit {
            id: codeEdit
            x: 12
            y: 12
            width: EditorService.wordWrap ? Math.max(120, flick.width - 28) : Math.max(flick.width - 28, paintedWidth + 32)
            height: Math.max(flick.height - 24, paintedHeight + 24)
            color: editor.cText
            selectionColor: Qt.alpha(editor.cAccent, editor.isDark ? 0.34 : 0.28)
            selectedTextColor: editor.cText
            selectByMouse: true
            persistentSelection: true
            wrapMode: EditorService.wordWrap ? TextEdit.WrapAtWordBoundaryOrAnywhere : TextEdit.NoWrap
            font.family: EditorService.fontFamily
            font.pixelSize: canvasRoot.monoSize
            tabStopDistance: Math.max(16, Math.round(canvasRoot.monoSize * 0.62 * EditorService.tabWidth))
            readOnly: false

            onTextChanged: {
                if (canvasRoot._syncingFromBuffer) return;
                EditorService.updateActiveContent(text);
                canvasRoot.updateLineMetrics(true);
            }

            onCursorPositionChanged: {
                if (canvasRoot._syncingFromBuffer) return;
                canvasRoot.updateLineMetrics(false);
                cursorStateTimer.restart();
            }

            onCursorRectangleChanged: {
                if (canvasRoot._syncingFromBuffer) return;
                let cy = 12 + cursorRectangle.y;
                let ch = cursorRectangle.height;
                if (cy < flick.contentY + 16) {
                    flick.contentY = Math.max(0, cy - 16);
                } else if (cy + ch > flick.contentY + flick.height - 20) {
                    flick.contentY = Math.min(Math.max(0, flick.contentHeight - flick.height), cy + ch - flick.height + 24);
                }
                if (!EditorService.wordWrap) {
                    let cx = 12 + cursorRectangle.x;
                    if (cx < flick.contentX + 20) {
                        flick.contentX = Math.max(0, cx - 20);
                    } else if (cx > flick.contentX + flick.width - 28) {
                        flick.contentX = Math.max(0, cx - flick.width + 44);
                    }
                }
            }

            Keys.onPressed: (ev) => {
                const ctrl = Boolean(ev.modifiers & Qt.ControlModifier);
                const shift = Boolean(ev.modifiers & Qt.ShiftModifier);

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
                } else if (ctrl && (ev.key === Qt.Key_S || ev.key === 0x044b || ev.key === 0x042b)) {
                    editor.saveAllDirtyTabs();
                    ev.accepted = true;
                } else if (ctrl && (ev.key === Qt.Key_F || ev.key === 0x0430 || ev.key === 0x0410)) {
                    editor.openSearchBar();
                    ev.accepted = true;
                } else if (ctrl && (ev.key === Qt.Key_G || ev.key === 0x043f || ev.key === 0x041f)) {
                    editor.openGotoBar();
                    ev.accepted = true;
                } else if (ctrl && (ev.key === Qt.Key_W || ev.key === 0x0446 || ev.key === 0x0426)) {
                    editor.requestCloseTab(EditorService.activeTabIndex);
                    ev.accepted = true;
                } else if (ctrl && ev.key === Qt.Key_Tab) {
                    if (shift) EditorService.prevTab();
                    else EditorService.nextTab();
                    ev.accepted = true;
                } else if (ctrl && ev.key === Qt.Key_Backtab) {
                    EditorService.prevTab();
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
                } else if ((ctrl && shift && ev.key === Qt.Key_M) || ev.key === Qt.Key_F11) {
                    if (ev.key === Qt.Key_F11) EditorService.toggleMaxMode();
                    else EditorService.cycleSizeMode();
                    ev.accepted = true;
                } else if (ev.key === Qt.Key_Escape) {
                    editor.handleEscape();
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
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 10
        anchors.rightMargin: 18
        z: 30
        visible: opacity > 0.01
        opacity: canvasRoot.contextBlock !== null ? 1.0 : 0.0
        height: 28
        width: ctxPillRow.implicitWidth + 18
        radius: editor.rSmall
        color: ctxPillM.containsMouse ? editor.cAccent : editor.cBarBg
        border.width: 1
        border.color: editor.cAccent

        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 110 } }

        Row {
            id: ctxPillRow
            anchors.centerIn: parent
            spacing: 6
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: canvasRoot.contextBlock ? (canvasRoot.contextBlock.icon || "\uf08e") : ""
                color: ctxPillM.containsMouse ? Theme.uiOnAccent : editor.cAccent
                font.family: Theme.uiFontMono
                font.pixelSize: 11
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: canvasRoot.contextBlock ? (canvasRoot.contextBlock.label || "") : ""
                color: ctxPillM.containsMouse ? Theme.uiOnAccent : editor.cText
                font.family: Theme.uiFontDisplay
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }
        }

        MouseArea {
            id: ctxPillM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                let blk = canvasRoot.contextBlock;
                if (!blk) return;
                StudioRouter.openBlockFromCodeEditor(
                    blk.studioId,
                    blk.text,
                    blk.lang,
                    blk.startIdx,
                    blk.endIdx,
                    { x: editor.frameX, y: editor.frameY, width: editor.frameW, height: editor.frameH }
                );
            }
        }
    }

    // --- Safe Dynamic Syntax Highlighter Loader (org.kde.syntaxhighlighting) ---
    // Kept alive after first async load so reopening the editor is instantaneous.
    Connections {
        target: EditorService
        function onVisibleChanged() {
            if (EditorService.visible && !canvasRoot._syntaxLoadedOnce) {
                canvasRoot._syntaxLoadedOnce = true;
            }
        }
    }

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
        onLoaded: {
            if (item) {
                item.targetEdit = codeEdit;
            }
        }
    }

    Binding {
        target: syntaxLoader.item
        property: "targetEdit"
        value: codeEdit
        when: syntaxLoader.item !== null
    }
    Binding {
        target: syntaxLoader.item
        property: "fileName"
        value: EditorService.activeTab ? (EditorService.activeTab.name || "") : ""
        when: syntaxLoader.item !== null
    }
    Binding {
        target: syntaxLoader.item
        property: "manualLanguage"
        value: EditorService.activeTab ? (EditorService.activeTab.manualLanguage || EditorService.activeTab.language || "") : ""
        when: syntaxLoader.item !== null
    }
    Binding {
        target: syntaxLoader.item
        property: "themeName"
        value: EditorService.syntaxTheme
        when: syntaxLoader.item !== null
    }
    Binding {
        target: syntaxLoader.item
        property: "isDark"
        value: editor.isDark
        when: syntaxLoader.item !== null
    }
}
