pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    // Standalone Runeforge Clipboard — NO Theme singleton import!
    readonly property string fontPixel: "Silkscreen"
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string clipDir: homeDir + "/.local/share/quickshell/clipboard"
    readonly property string compDir: homeDir + "/.config/quickshell/components/Clipboard"
    readonly property string daemonBin: compDir + "/clip_daemon"
    readonly property string ocrBin: compDir + "/ocr_helper"
    readonly property string statePath: clipDir + "/pixel_clipboard_state.json"

    readonly property var hotkeyHints: ["←→ scrub", "↵ copy", "ctrl+↵ png", "alt+p pin", "del ripple", "esc close"]
    readonly property var viewModeList: ["timeline", "dopesheet", "skillweb"]

    property var allItems: []
    property string searchQuery: ""
    property int activeTab: 0 // 0: main, 1: pin, 2: text, 3: img, 4: ocr
    property int selectedIndex: 0
    property string viewMode: "skillweb" // "timeline" | "dopesheet" | "skillweb"
    property int webSeed: 1

    property string activeOcrMode: "text"
    property string ocrDraftText: ""
    property string ocrEngineLabel: ""
    property bool ocrRunning: false
    property string ocrForItemId: ""

    property string textDraft: ""
    property string textForItemId: ""

    property bool confirmClearPending: false
    property string lastHotkey: ""

    function pad2(n: int): string {
        const v = Math.max(0, Math.floor(n));
        return v < 10 ? "0" + v : "" + v;
    }

    function reweaveWeb(): void {
        webSeed = webSeed + 1;
    }

    function flashHotkey(tag: string): void {
        lastHotkey = tag;
        hotkeyFlashTimer.restart();
    }

    Timer { id: hotkeyFlashTimer; interval: 260; onTriggered: root.lastHotkey = "" }
    Timer { id: confirmClearTimer; interval: 2500; onTriggered: root.confirmClearPending = false }
    Timer { id: reloadTimer; interval: 220; onTriggered: historyFile.reload() }

    readonly property string normQuery: searchQuery.trim().toLowerCase().replace(/ё/g, "е")

    readonly property var poolCounts: {
        const total = allItems.length;
        let pin = 0, txt = 0, img = 0, ocr = 0;
        for (let i = 0; i < total; i++) {
            const it = allItems[i];
            if (it.pinned) pin++;
            if (it.type === "image") {
                img++;
                if ((it.ocrText || "") !== "" || (it.ocrLatex || "") !== "") ocr++;
            } else {
                txt++;
                if (it.type === "ocr") ocr++;
            }
        }
        return [total, pin, txt, img, ocr];
    }

    function enrichItems(rawArr: var): var {
        if (!Array.isArray(rawArr)) return [];
        for (let i = 0; i < rawArr.length; i++) {
            const it = rawArr[i];
            if (!it || typeof it !== "object") continue;
            const c = String(it.content || "");
            const head = c.length > 180 ? c.slice(0, 180) : c;
            it._preview = head.replace(/\s+/g, " ").trim();
            const sub = String(it.subtype || "txt");
            it._subLower = sub.toLowerCase();
            it._subUpper = sub.toUpperCase().replace("OCR_", "");
            it._isUrl = (it._subLower === "url") || head.trim().startsWith("http://") || head.trim().startsWith("https://");
            it._hay = (c.slice(0, 4096) + " " + (it.ocrText || "") + " " + (it.ocrLatex || "") + " " + sub).toLowerCase().replace(/ё/g, "е");
        }
        return rawArr;
    }

    readonly property var filteredItems: {
        if (activeTab === 0 && normQuery === "") return allItems;

        let reqPin = (activeTab === 1);
        let reqType = "";
        if (activeTab === 2) reqType = "text";
        else if (activeTab === 3) reqType = "image";
        else if (activeTab === 4) reqType = "ocr";
        else if (activeTab === 5) reqType = "ocr_or_url";
        let reqUrl = false;

        const tokens = [];
        if (normQuery !== "") {
            const rawTokens = normQuery.split(/\s+/);
            for (let t = 0; t < rawTokens.length; t++) {
                const tok = rawTokens[t];
                if (tok === "#pin") reqPin = true;
                else if (tok === "#img" || tok === "#image") reqType = "image";
                else if (tok === "#ocr" || tok === "#tex") reqType = "ocr";
                else if (tok === "#url" || tok === "#link") reqUrl = true;
                else if (tok !== "") tokens.push(tok);
            }
        }

        const out = [];
        for (let i = 0; i < allItems.length; i++) {
            const it = allItems[i];
            if (reqPin && !it.pinned) continue;
            if (reqType === "text" && it.type !== "text" && it.type !== "ocr") continue;
            if (reqType === "image" && it.type !== "image") continue;
            if (reqType === "ocr") {
                const hasImageOcr = (it.type === "image") && ((it.ocrText || "") !== "" || (it.ocrLatex || "") !== "");
                if (it.type !== "ocr" && !hasImageOcr) continue;
            }
            if (reqType === "ocr_or_url") {
                const hasImageOcr = (it.type === "image") && ((it.ocrText || "") !== "" || (it.ocrLatex || "") !== "");
                if (it.type !== "ocr" && !hasImageOcr && !it._isUrl) continue;
            }
            if (reqUrl && !it._isUrl) continue;

            let matchedAll = true;
            const hay = it._hay || "";
            for (let k = 0; k < tokens.length; k++) {
                if (hay.indexOf(tokens[k]) === -1) { matchedAll = false; break; }
            }
            if (matchedAll) out.push(it);
        }
        return out;
    }

    readonly property var curItem: (filteredItems.length > 0 && selectedIndex >= 0 && selectedIndex < filteredItems.length)
                                   ? filteredItems[selectedIndex] : null

    readonly property string liveTimecode: {
        const totalFrames = selectedIndex * 18;
        const ff = totalFrames % 24;
        const totalSec = Math.floor(totalFrames / 24);
        const ss = totalSec % 60;
        const mm = Math.floor(totalSec / 60) % 60;
        return "TC 00:" + pad2(mm) + ":" + pad2(ss) + ":" + pad2(ff);
    }

    onSearchQueryChanged: {
        selectedIndex = 0;
        syncInspectorForCurrent();
    }
    onActiveTabChanged: {
        selectedIndex = 0;
        syncInspectorForCurrent();
    }
    onSelectedIndexChanged: {
        if (viewMode === "timeline" && timelineLoader.item) {
            const tl = timelineLoader.item as ClipboardTimeline_UX;
            if (tl && tl.listRef && filteredItems.length > 0) tl.listRef.positionViewAtIndex(selectedIndex, ListView.Contain);
        } else if (viewMode === "dopesheet" && dopesheetLoader.item) {
            const ds = dopesheetLoader.item as ClipboardDopesheet_UX;
            if (ds && ds.listRef && filteredItems.length > 0) ds.listRef.positionViewAtIndex(selectedIndex, ListView.Contain);
        }
        syncInspectorForCurrent();
    }
    onCurItemChanged: syncInspectorForCurrent()

    function selectById(itemId: string): void {
        for (let i = 0; i < filteredItems.length; i++) {
            if (String(filteredItems[i].id) === itemId) {
                selectedIndex = i;
                return;
            }
        }
    }

    function syncInspectorForCurrent(): void {
        if (!curItem) {
            ocrForItemId = ""; ocrDraftText = ""; ocrEngineLabel = "";
            textForItemId = ""; textDraft = "";
            return;
        }
        if (curItem.type === "image") {
            textForItemId = ""; textDraft = "";
            if (ocrForItemId !== curItem.id) {
                ocrForItemId = curItem.id;
                if ((curItem.ocrLatex || "") !== "" && (curItem.ocrText || "") === "") {
                    activeOcrMode = "latex"; ocrDraftText = curItem.ocrLatex; ocrEngineLabel = "CACHED LATEX";
                } else if ((curItem.ocrText || "") !== "") {
                    activeOcrMode = "text"; ocrDraftText = curItem.ocrText; ocrEngineLabel = "CACHED TEXT";
                } else {
                    ocrDraftText = ""; ocrEngineLabel = "";
                }
            }
        } else {
            ocrForItemId = ""; ocrDraftText = ""; ocrEngineLabel = "";
            if (textForItemId !== curItem.id) {
                textForItemId = curItem.id;
                textDraft = curItem.content || "";
            }
        }
    }

    function applyTextTransform(kind: string): void {
        if (!curItem || curItem.type === "image") return;
        let s = textDraft;
        if (kind === "trim") s = s.trim().replace(/\n\s*\n+/g, "\n");
        else if (kind === "oneline") s = s.replace(/\s*\n+\s*/g, " ").replace(/[ \t]{2,}/g, " ").trim();
        else if (kind === "case") s = /[a-zа-яё]/.test(s) ? s.toUpperCase() : s.toLowerCase();
        else if (kind === "tex") {
            const tr = s.trim();
            s = (tr.startsWith("$$") && tr.endsWith("$$") && tr.length >= 4) ? tr.slice(2, -2).trim() : ("$$\n" + tr + "\n$$");
        }
        textDraft = s;
    }

    function setViewMode(mode: string): void {
        if (mode !== "timeline" && mode !== "dopesheet" && mode !== "skillweb") return;
        viewMode = mode;
        Quickshell.execDetached([daemonBin, "--set-view-mode", statePath, mode]);
        Qt.callLater(() => {
            if (root.filteredItems.length === 0) return;
            if (root.viewMode === "timeline" && timelineLoader.item) {
                const tl = timelineLoader.item as ClipboardTimeline_UX;
                if (tl && tl.listRef) tl.listRef.positionViewAtIndex(root.selectedIndex, ListView.Contain);
            } else if (root.viewMode === "dopesheet" && dopesheetLoader.item) {
                const ds = dopesheetLoader.item as ClipboardDopesheet_UX;
                if (ds && ds.listRef) ds.listRef.positionViewAtIndex(root.selectedIndex, ListView.Contain);
            }
        });
    }

    function moveSelection(delta: int): void {
        if (filteredItems.length === 0) return;
        selectedIndex = Math.max(0, Math.min(filteredItems.length - 1, selectedIndex + delta));
    }

    function runOcr(mode: string): void {
        if (!curItem || curItem.type !== "image" || !curItem.imagePath) return;
        if (ocrProc.running) return;
        activeOcrMode = mode;
        ocrForItemId = curItem.id;
        ocrProc._reqItemId = String(curItem.id);
        ocrRunning = true;
        ocrEngineLabel = mode === "latex" ? "SCANNING LATEX..." : "SCANNING TEXT...";
        ocrProc.command = [ocrBin, "--image", curItem.imagePath, "--mode", mode, "--id", curItem.id];
        ocrProc.running = true;
    }

    function copyAndSaveOcr(): void {
        if (!curItem || curItem.type !== "image") return;
        const txt = ocrDraftText.trim();
        if (txt === "") return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        Quickshell.execDetached([daemonBin, "--save-ocr", activeOcrMode, txt, curItem.id]);
        Qt.quit();
    }

    function activateCurrentItem(forceRawImage: bool): void {
        if (!curItem) return;
        if (curItem.type === "image") {
            if (!forceRawImage && ocrDraftText.trim() !== "") {
                copyAndSaveOcr();
                return;
            }
            if (curItem.imagePath) Quickshell.execDetached([daemonBin, "--copy-image", curItem.imagePath]);
            Qt.quit();
            return;
        }
        const finalTxt = textDraft !== "" ? textDraft : (curItem.content || "");
        Quickshell.execDetached(["wl-copy", "--", finalTxt]);
        Qt.quit();
    }

    function togglePinItem(item: var): void {
        if (!item) return;
        Quickshell.execDetached([daemonBin, "--pin", item.id]);
        reloadTimer.restart();
    }

    function deleteHistoryItem(item: var): void {
        if (!item) return;
        Quickshell.execDetached([daemonBin, "--delete", item.id]);
        reloadTimer.restart();
    }

    function requestClearUnpinned(): void {
        if (!confirmClearPending) {
            confirmClearPending = true;
            confirmClearTimer.restart();
            return;
        }
        confirmClearPending = false;
        confirmClearTimer.stop();
        Quickshell.execDetached([daemonBin, "--clear"]);
        reloadTimer.restart();
    }

    Component.onCompleted: captureNowProc.running = true
    Component.onDestruction: {
        reloadTimer.stop();
        confirmClearTimer.stop();
        hotkeyFlashTimer.stop();
        if (captureNowProc.running) captureNowProc.running = false;
        if (ocrProc.running) ocrProc.running = false;
    }

    Process {
        id: captureNowProc
        command: [root.daemonBin, "--capture-now"]
        onExited: historyFile.reload()
    }

    Process {
        id: ocrProc
        property string _reqItemId: ""
        onRunningChanged: if (!running) root.ocrRunning = false
        stdout: StdioCollector {
            onStreamFinished: {
                root.ocrRunning = false;
                const reqId = ocrProc._reqItemId;
                const curId = root.curItem ? String(root.curItem.id) : "";
                if (reqId !== "" && curId === reqId) {
                    try {
                        const res = JSON.parse((text || "").trim() || "{}");
                        root.ocrDraftText = res.result || "";
                        root.ocrEngineLabel = (res.engine || "OCR").toUpperCase();
                    } catch (e) {
                        root.ocrEngineLabel = "OCR ERROR";
                    }
                }
                historyFile.reload();
            }
        }
    }

    FileView {
        id: stateFile
        path: root.statePath
        blockLoading: false
        onLoaded: {
            try {
                const d = JSON.parse((text() || "").trim() || "{}");
                if (d.viewMode === "timeline" || d.viewMode === "dopesheet" || d.viewMode === "skillweb") {
                    root.viewMode = d.viewMode;
                }
            } catch (e) {}
        }
    }

    FileView {
        id: historyFile
        path: root.clipDir + "/history.json"
        blockLoading: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            reloadTimer.stop();
            try {
                const d = JSON.parse((text() || "").trim() || "[]");
                root.allItems = root.enrichItems(d);
                if (root.selectedIndex >= root.filteredItems.length) {
                    root.selectedIndex = Math.max(0, root.filteredItems.length - 1);
                }
                root.syncInspectorForCurrent();
            } catch (e) {
                root.allItems = [];
            }
        }
    }

    PanelWindow {
        id: clipWin
        visible: true
        WlrLayershell.namespace: "quickshell-clipboard"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "#b80d0805"

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            onClicked: Qt.quit()
        }

        FocusScope {
            id: mainScope
            anchors.fill: parent
            focus: true
            Component.onCompleted: searchField.forceActiveFocus()

            Keys.onPressed: (ev) => {
                const typingInSearch = searchField.activeFocus;
                if (ev.key === Qt.Key_Escape) {
                    ev.accepted = true;
                    root.flashHotkey("esc close");
                    Qt.quit();
                    return;
                }
                if ((ev.modifiers & Qt.AltModifier) && ev.key === Qt.Key_P) {
                    ev.accepted = true;
                    root.flashHotkey("alt+p pin");
                    if (root.curItem) root.togglePinItem(root.curItem);
                    return;
                }
                if ((ev.modifiers & Qt.AltModifier) && ev.key === Qt.Key_V) {
                    ev.accepted = true;
                    if (root.viewMode === "skillweb") root.setViewMode("timeline");
                    else if (root.viewMode === "timeline") root.setViewMode("dopesheet");
                    else root.setViewMode("skillweb");
                    return;
                }
                if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                    if (ev.modifiers & Qt.ControlModifier) {
                        ev.accepted = true;
                        root.flashHotkey("ctrl+↵ png");
                        root.activateCurrentItem(true);
                        return;
                    }
                    ev.accepted = true;
                    root.flashHotkey("↵ copy");
                    root.activateCurrentItem(false);
                    return;
                }
                if (!typingInSearch) return;
                if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Up) {
                    ev.accepted = true;
                    root.flashHotkey("←→ scrub");
                    root.moveSelection(-1);
                } else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Down) {
                    ev.accepted = true;
                    root.flashHotkey("←→ scrub");
                    root.moveSelection(1);
                } else if (ev.key === Qt.Key_Delete && searchField.text === "") {
                    ev.accepted = true;
                    root.flashHotkey("del ripple");
                    if (root.curItem) root.deleteHistoryItem(root.curItem);
                }
            }

            Rectangle {
                id: rfWindow
                readonly property real designW: 1200
                readonly property real designH: 740
                readonly property real fitScale: Math.max(0.45, Math.min((parent.width - 28) / designW, (parent.height - 28) / designH, 1.0))

                anchors.centerIn: parent
                width: designW
                height: designH
                scale: fitScale
                transformOrigin: Item.Center
                color: "#261a12"
                border.width: 2
                border.color: "#0d0805"

                // Inner brass frame bevel
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    color: "transparent"
                    border.width: 2
                    border.color: "#6e4f23"
                    z: 20
                }

                // Consume background clicks inside window
                MouseArea { anchors.fill: parent; hoverEnabled: false }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 2
                    spacing: 0

                    // === TOP BAR (52px) ===
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        color: "#291c13"

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 22
                            color: "#312116"
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 2
                            color: "#6e4f23"
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            // MAIN pool pill (sage)
                            Rectangle {
                                Layout.preferredWidth: Math.round(mainPillTxt.implicitWidth + 24)
                                Layout.preferredHeight: 32
                                color: root.activeTab === 0 ? "#649c4f" : "#4b753b"
                                border.width: 2
                                border.color: "#140c07"

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.margins: 2
                                    height: 1
                                    color: "#9be084"
                                }
                                Text {
                                    id: mainPillTxt
                                    anchors.centerIn: parent
                                    text: "MAIN · " + root.poolCounts[0]
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: root.fontPixel
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: "#10210b"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.activeTab = 0; searchField.forceActiveFocus(); }
                                }
                            }

                            // PIN pill (parchment)
                            Rectangle {
                                Layout.preferredWidth: Math.round(pinPillTxt.implicitWidth + 20)
                                Layout.preferredHeight: 32
                                color: root.activeTab === 1 ? "#f0b64d" : "#f3e8d0"
                                border.width: 2
                                border.color: "#140c07"
                                Text {
                                    id: pinPillTxt
                                    anchors.centerIn: parent
                                    text: "PIN · " + root.pad2(root.poolCounts[1])
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: root.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: "#271b16"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.activeTab = (root.activeTab === 1 ? 0 : 1); searchField.forceActiveFocus(); }
                                }
                            }

                            // Search box
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                color: "#140e0a"
                                border.width: 2
                                border.color: searchField.activeFocus ? "#f0b64d" : "#6e4f23"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Text {
                                        text: "⌕"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fontMono
                                        font.pixelSize: 14
                                        color: "#c8943e"
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: searchField.text === ""
                                            text: "Search skill web or #pin #img #ocr #url..."
                                            textFormat: Text.PlainText
                                            renderType: Text.QtRendering
                                            font.family: root.fontMono
                                            font.pixelSize: 11
                                            color: "#856f59"
                                        }

                                        TextInput {
                                            id: searchField
                                            anchors.fill: parent
                                            verticalAlignment: TextInput.AlignVCenter
                                            color: "#f3e8d0"
                                            selectionColor: "#c8943e"
                                            selectedTextColor: "#140e0a"
                                            font.family: root.fontMono
                                            font.pixelSize: 11
                                            renderType: Text.QtRendering
                                            clip: true
                                            onTextChanged: root.searchQuery = text
                                        }
                                    }
                                }
                            }

                            // TC badge
                            Rectangle {
                                Layout.preferredWidth: Math.round(tcTxt.implicitWidth + 18)
                                Layout.preferredHeight: 32
                                color: "#142416"
                                border.width: 2
                                border.color: "#649c4f"
                                Text {
                                    id: tcTxt
                                    anchors.centerIn: parent
                                    text: root.liveTimecode
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: root.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: "#9be084"
                                }
                            }

                            // Stat filter chips
                            Repeater {
                                model: [
                                    { label: "TEXT · ", tab: 2, countIdx: 2, pad: false },
                                    { label: "IMG · ",  tab: 3, countIdx: 3, pad: false },
                                    { label: "OCR · ",  tab: 4, countIdx: 4, pad: true }
                                ]
                                Rectangle {
                                    id: statChip
                                    required property var modelData
                                    readonly property bool active: root.activeTab === modelData.tab
                                    Layout.preferredWidth: Math.round(scTxt.implicitWidth + 18)
                                    Layout.preferredHeight: 32
                                    color: active ? "#f0b64d" : "#eadbc0"
                                    border.width: 2
                                    border.color: "#140c07"

                                    Text {
                                        id: scTxt
                                        anchors.centerIn: parent
                                        text: statChip.modelData.label + (statChip.modelData.pad
                                              ? root.pad2(root.poolCounts[statChip.modelData.countIdx])
                                              : root.poolCounts[statChip.modelData.countIdx])
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: "#271b16"
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.activeTab = (root.activeTab === statChip.modelData.tab ? 0 : statChip.modelData.tab);
                                            searchField.forceActiveFocus();
                                        }
                                    }
                                }
                            }

                            // Reweave icon button
                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                color: editM.containsMouse ? "#f0b64d" : "#eadbc0"
                                border.width: 2
                                border.color: "#140c07"
                                Text {
                                    anchors.centerIn: parent
                                    text: "↻"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: root.fontMono
                                    font.pixelSize: 15
                                    font.bold: true
                                    color: "#271b16"
                                }
                                MouseArea {
                                    id: editM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.reweaveWeb()
                                }
                            }

                            // Close button (crimson)
                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                color: closeM.containsMouse ? "#cc533d" : "#b34532"
                                border.width: 2
                                border.color: "#140c07"
                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: root.fontPixel
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: "#f3e8d0"
                                }
                                MouseArea {
                                    id: closeM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Qt.quit()
                                }
                            }
                        }
                    }

                    // === MAIN SPLIT: LEFT VIEW + RIGHT 410px INSPECTOR ===
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: 10
                        spacing: 10

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Loader {
                                id: skillWebLoader
                                anchors.fill: parent
                                active: root.viewMode === "skillweb"
                                visible: active
                                sourceComponent: Component {
                                    ClipboardSkillWeb_UX { host: root }
                                }
                            }

                            Loader {
                                id: dopesheetLoader
                                anchors.fill: parent
                                active: root.viewMode === "dopesheet"
                                visible: active
                                sourceComponent: Component {
                                    ClipboardDopesheet_UX { host: root; searchInput: searchField }
                                }
                            }

                            Loader {
                                id: timelineLoader
                                anchors.fill: parent
                                active: root.viewMode === "timeline"
                                visible: active
                                sourceComponent: Component {
                                    ClipboardTimeline_UX { host: root; searchInput: searchField }
                                }
                            }
                        }

                        ClipboardInspector_UI {
                            Layout.preferredWidth: 410
                            Layout.fillHeight: true
                            host: root
                            searchInput: searchField
                        }
                    }

                    // === BOTTOM BAR (36px) ===
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        color: "#1b120c"

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 2
                            color: "#6e4f23"
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            Row {
                                spacing: 12
                                Repeater {
                                    model: root.hotkeyHints
                                    Text {
                                        required property string modelData
                                        readonly property bool lit: root.lastHotkey === modelData
                                        text: modelData
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fontMono
                                        font.pixelSize: 10
                                        font.bold: lit
                                        color: lit ? "#f0b64d" : "#a89275"
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Row {
                                spacing: 5

                                Repeater {
                                    model: [
                                        { id: "timeline",  label: "TIMELINE" },
                                        { id: "dopesheet", label: "DOPESHEET" },
                                        { id: "skillweb",  label: "SKILL WEB" }
                                    ]
                                    Rectangle {
                                        id: modeBtn
                                        required property var modelData
                                        readonly property bool active: root.viewMode === modelData.id
                                        width: Math.round(mbTxt.implicitWidth + 18)
                                        height: 24
                                        color: active ? "#649c4f" : "#38271b"
                                        border.width: 1
                                        border.color: active ? "#f3e8d0" : "#6e4f23"

                                        Text {
                                            id: mbTxt
                                            anchors.centerIn: parent
                                            text: modeBtn.modelData.label
                                            textFormat: Text.PlainText
                                            renderType: Text.QtRendering
                                            font.family: root.fontMono
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: modeBtn.active ? "#0e1f09" : "#cbb894"
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.setViewMode(modeBtn.modelData.id);
                                                searchField.forceActiveFocus();
                                            }
                                        }
                                    }
                                }

                                // 2-click armed CLEAR button
                                Rectangle {
                                    width: Math.round(clrTxt.implicitWidth + 18)
                                    height: 24
                                    color: root.confirmClearPending ? "#b34532" : "#38271b"
                                    border.width: 1
                                    border.color: "#b34532"

                                    Text {
                                        id: clrTxt
                                        anchors.centerIn: parent
                                        text: root.confirmClearPending ? "CONFIRM?" : "CLEAR"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.confirmClearPending ? "#f3e8d0" : "#f3a195"
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.requestClearUnpinned()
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
