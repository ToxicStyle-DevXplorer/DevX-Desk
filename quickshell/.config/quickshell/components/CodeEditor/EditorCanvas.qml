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
        updateLineMetrics();
        flick.contentY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), t.scrollY || 0));
        _syncingFromBuffer = false;
    }

    function updateLineMetrics() {
        let txt = codeEdit.text || "";
        let lines = 1;
        for (let i = 0; i < txt.length; i++) {
            if (txt.charCodeAt(i) === 10) lines++;
        }
        totalLines = Math.max(1, lines);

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

        // Synchronized line numbers container
        Item {
            readonly property real lh: Math.max(14, codeEdit.cursorRectangle.height > 6 ? codeEdit.cursorRectangle.height : canvasRoot.approxLineH)
            readonly property int firstVis: Math.max(0, Math.floor((flick.contentY - 12) / lh) - 2)
            readonly property int visCount: Math.min(canvasRoot.totalLines - firstVis, Math.ceil(gutterBg.height / lh) + 6)

            anchors.fill: parent
            clip: true

            Repeater {
                model: Math.max(0, parent.visCount)
                delegate: Text {
                    required property int index
                    readonly property int lineNum: parent.firstVis + index + 1
                    readonly property bool isCur: lineNum === canvasRoot.cursorLine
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
                EditorService.updateActiveCursorState(codeEdit.cursorPosition, contentY);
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
                canvasRoot.updateLineMetrics();
            }

            onCursorPositionChanged: {
                if (canvasRoot._syncingFromBuffer) return;
                canvasRoot.updateLineMetrics();
                EditorService.updateActiveCursorState(cursorPosition, flick.contentY);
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
                } else if (ctrl && ev.key === Qt.Key_S) {
                    EditorService.saveActiveTab();
                    ev.accepted = true;
                } else if (ctrl && ev.key === Qt.Key_F) {
                    editor.openSearchBar();
                    ev.accepted = true;
                } else if (ctrl && ev.key === Qt.Key_G) {
                    editor.openGotoBar();
                    ev.accepted = true;
                } else if (ctrl && ev.key === Qt.Key_W) {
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

    // --- Safe Dynamic Syntax Highlighter Loader (org.kde.syntaxhighlighting) ---
    Loader {
        id: syntaxLoader
        active: EditorService.visible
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
