pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../Shared"

PanelWindow {
    id: root

    // IPC: quickshell ipc call agentdrawer toggle | open | close
    // Stays loaded in shell.qml after first open so session history persists while hidden (0 timers/procs when closed)
    property bool overlayVisible: false
    property bool animShown: false
    property bool showGit: true
    property bool showDiff: false
    property bool showConfig: false

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/agent_helper").toString().replace(/^file:\/\//, "")
    )
    readonly property string cfgFilePath: (Quickshell.env("HOME") || "") + "/.config/quickshell/devx-agent.json"
    readonly property string defaultRepoPath: (Quickshell.env("HOME") || "") + "/Projects/DevX-Desk"

    // Cached Theme tokens & alpha colors (with per-component override)
    property var sty: Theme.resolveStyle("agent-drawer")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "agent-drawer") root.sty = Theme.resolveStyle("agent-drawer");
        }
    }
    readonly property bool isDark: sty.isDark
    readonly property color cBg: sty.bg
    readonly property color cCard: sty.card
    readonly property color cElevated: sty.elevated
    readonly property color cText: sty.text
    readonly property color cTextDim: sty.textDim
    readonly property color cAccent: sty.accent
    readonly property color cOnAccent: sty.onAccent
    readonly property color cBorder: sty.border
    readonly property color cDanger: sty.danger
    readonly property color cInfo: sty.info
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.36 : 0.16)
    readonly property color cUserEntryBg: Qt.alpha(cAccent, 0.14)
    readonly property color cCodeBg: Qt.alpha("#000000", isDark ? 0.40 : 0.08)
    readonly property color cDrawerBg: Qt.alpha(cBg, sty.solid ? 1.0 : Math.max(0.88, sty.alpha))
    readonly property string fDisplay: sty.fontDisplay
    readonly property string fMono: sty.fontMono

    // Cached radii & font sizes
    readonly property int rad4: r(4)
    readonly property int rad6: r(6)
    readonly property int rad8: r(8)
    readonly property int rad9: r(9)
    readonly property int rad10: r(10)
    readonly property int rad12: r(12)
    readonly property int rad20: r(20)
    readonly property int fs15: fs(15)

    readonly property var presetsModel: [
        { id: "git_summary",   label: "git log" },
        { id: "sys_health",    label: "health" },
        { id: "recent_errors", label: "errors" }
    ]

    function r(n: real): int { return sty.rad(n); }
    function d(ms: int): int { return Theme.uiPerfMode ? 0 : sty.dur(ms); }
    function fs(n: real): int { return sty.fs(n); }

    property string cliCommand: ""
    property string repoPath: defaultRepoPath
    property bool configLoaded: false
    property var gitData: ({ isRepo: false, branch: "", status: "", stat: "", diff: "" })
    property string gitDisplayText: ""
    property bool runningJob: false
    property string statusText: ""
    property string _pendingPresetLabel: ""
    property string _pendingCopyText: ""
    property string _pendingSaveJson: ""
    property string _pendingPromptJson: ""
    property string _streamRawBuf: ""
    property int _streamEntryIndex: -1
    property double _lastGitRefreshMs: 0
    property string _lastGitRepo: ""
    property bool _lastGitWithDiff: false

    property bool _closing: false
    visible: overlayVisible || animShown || _closing
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-agentdrawer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    Component.onCompleted: {
        loadConfigNative();
        updateGitDisplayText();
    }

    Timer {
        id: closeHideTimer
        interval: Math.max(16, root.d(220))
        repeat: false
        onTriggered: root._closing = false
    }

    Component.onDestruction: {
        closeHideTimer.stop();
        statusTimer.stop();
        gitDeferTimer.stop();
        if (gitProc.running) gitProc.running = false;
        if (presetProc.running) presetProc.running = false;
        if (promptProc.running) promptProc.running = false;
        if (saveCfgProc.running) saveCfgProc.running = false;
        if (copyProc.running) copyProc.running = false;
    }

    // Single-pass block parser using indexOf("```"), zero split() or regex
    function parseBlocks(text: string): var {
        const src = String(text || "");
        const blocks = [];
        const len = src.length;
        let pos = 0;
        let inCode = false;

        while (pos <= len) {
            const fence = src.indexOf("```", pos);
            const end = fence === -1 ? len : fence;
            if (end > pos) {
                let chunk = src.slice(pos, end);
                if (inCode) {
                    const nl = chunk.indexOf("\n");
                    if (nl >= 0 && nl < 20) chunk = chunk.slice(nl + 1);
                    if (chunk.length > 0 && chunk.charCodeAt(chunk.length - 1) === 10) {
                        chunk = chunk.slice(0, chunk.length - 1);
                    }
                    if (chunk.trim().length > 0) blocks.push({ isCode: true, content: chunk });
                } else {
                    const trimmed = chunk.trim();
                    if (trimmed.length > 0) blocks.push({ isCode: false, content: trimmed });
                }
            }
            if (fence === -1) break;
            pos = fence + 3;
            inCode = !inCode;
        }
        return blocks.length > 0 ? blocks : [{ isCode: false, content: src }];
    }

    function setTransientStatus(msg: string): void {
        statusText = msg;
        if (msg.length > 0) statusTimer.restart();
        else statusTimer.stop();
    }

    function updateGitDisplayText(): void {
        if (showDiff) {
            gitDisplayText = gitData.diff || "No unstaged diff";
        } else {
            const st = gitData.status || "";
            const stat = gitData.stat || "";
            gitDisplayText = stat.length > 0 ? (st + "\n\n" + stat) : st;
        }
    }

    function pushEntry(role: string, title: string, text: string): int {
        if (historyModel.count >= 30) historyModel.remove(0);
        historyModel.append({
            role: role,
            title: title,
            blocks: parseBlocks(text)
        });
        return historyModel.count - 1;
    }

    function updateEntryText(idx: int, title: string, text: string): void {
        if (idx < 0 || idx >= historyModel.count) return;
        historyModel.set(idx, {
            role: "assistant",
            title: title,
            blocks: parseBlocks(text)
        });
        historyList.positionViewAtEnd();
    }

    function clearHistory(): void {
        historyModel.clear();
        statusTimer.stop();
        statusText = "";
        if (!showDiff && gitData.diff) {
            gitData = {
                isRepo: gitData.isRepo,
                branch: gitData.branch,
                status: gitData.status,
                stat: gitData.stat,
                diff: ""
            };
        }
    }

    function loadConfigNative(): void {
        if (configLoaded) return;
        configLoaded = true;
        const envCmd = (Quickshell.env("DEVX_AGENT_CMD") || "").trim();
        if (cliCommand === "" && envCmd !== "") cliCommand = envCmd;
        configFile.reload();
    }

    function applyConfigJson(raw: string): void {
        const trimmed = (raw || "").trim();
        if (trimmed === "") return;
        try {
            const disk = JSON.parse(trimmed);
            if (!disk || typeof disk !== "object") return;
            const cfg = disk.config ? disk.config : disk;
            if (cfg.cliCommand) root.cliCommand = String(cfg.cliCommand).trim();
            if (cfg.repoPath) root.repoPath = String(cfg.repoPath).trim();
        } catch (e) {}
    }

    function open(): void {
        if (overlayVisible) {
            Qt.callLater(() => { if (root.overlayVisible && promptInput) promptInput.forceActiveFocus(); });
            return;
        }
        closeHideTimer.stop();
        _closing = false;
        overlayVisible = true;
        animShown = true;
        if (!configLoaded) loadConfigNative();
        if (showGit) gitDeferTimer.restart();
        Qt.callLater(() => { if (root.overlayVisible && promptInput) promptInput.forceActiveFocus(); });
        if (Theme.uiIsManga) {
            const mc = mangaLoader.item as MangaEditChrome_UI;
            if (mc) mc.triggerImpact();
        }
    }

    function close(): void {
        if (root.d(210) > 0) {
            _closing = true;
            closeHideTimer.restart();
        } else {
            _closing = false;
        }
        overlayVisible = false;
        animShown = false;
        gitDeferTimer.stop();
        if (gitProc.running) gitProc.running = false;
    }

    function toggle(): void {
        if (overlayVisible) close();
        else open();
    }

    function copyText(txt: string): void {
        if (!txt || txt.length === 0) return;
        _pendingCopyText = txt;
        if (copyProc.running) copyProc.running = false;
        copyProc.stdinEnabled = true;
        copyProc.command = ["wl-copy"];
        copyProc.running = true;
    }

    function saveConfig(): void {
        cliCommand = cliCommand.trim();
        repoPath = repoPath.trim() || defaultRepoPath;
        _pendingSaveJson = JSON.stringify({ cliCommand: cliCommand, repoPath: repoPath }) + "\n";
        if (saveCfgProc.running) saveCfgProc.running = false;
        saveCfgProc.stdinEnabled = true;
        saveCfgProc.command = [helperPath, "save-config-stdin"];
        saveCfgProc.running = true;
    }

    function refreshGit(force: bool): void {
        if (!showGit) return;
        const cleanRepo = repoPath.trim() || defaultRepoPath;
        const now = Date.now();
        const sameTarget = (cleanRepo === _lastGitRepo && showDiff === _lastGitWithDiff);
        if (!force && sameTarget && (now - _lastGitRefreshMs) < 3000) return;
        if (gitProc.running) {
            if (sameTarget) return;
            gitProc.running = false;
        }
        _lastGitRefreshMs = now;
        _lastGitRepo = cleanRepo;
        _lastGitWithDiff = showDiff;
        gitProc.command = showDiff
            ? [helperPath, "git-info", cleanRepo]
            : [helperPath, "git-info", "--no-diff", cleanRepo];
        gitProc.running = true;
    }

    function toggleDiffMode(): void {
        showDiff = !showDiff;
        if (!showDiff) {
            gitData = {
                isRepo: gitData.isRepo,
                branch: gitData.branch,
                status: gitData.status,
                stat: gitData.stat,
                diff: ""
            };
            updateGitDisplayText();
        } else {
            updateGitDisplayText();
            refreshGit(true);
        }
    }

    function runPreset(presetId: string, label: string): void {
        if (runningJob) return;
        runningJob = true;
        _pendingPresetLabel = label;
        statusTimer.stop();
        statusText = "Running " + label + "…";
        presetProc.command = [helperPath, "run-preset", presetId, repoPath.trim() || defaultRepoPath];
        presetProc.running = true;
    }

    function sendPrompt(): void {
        const q = promptInput.text.trim();
        if (q === "" || runningJob) return;
        promptInput.text = "";
        pushEntry("user", "YOU", q);
        runningJob = true;
        statusTimer.stop();
        statusText = "Running agent…";
        _streamRawBuf = "";
        _streamEntryIndex = pushEntry("assistant", "AGENT", "…");
        _pendingPromptJson = JSON.stringify({
            prompt: q,
            cliCommand: cliCommand,
            repoPath: repoPath.trim() || defaultRepoPath
        }) + "\n";
        promptProc.stdinEnabled = true;
        promptProc.command = [helperPath, "run-prompt-stdin", "--stream"];
        promptProc.running = true;
        if (promptInput) promptInput.forceActiveFocus();
    }

    function stopJob(): void {
        if (presetProc.running) presetProc.running = false;
        if (promptProc.running) promptProc.running = false;
        runningJob = false;
        _streamEntryIndex = -1;
        setTransientStatus("Stopped");
    }

    // Native 0ms config reader
    FileView {
        id: configFile
        path: root.cfgFilePath
        blockLoading: false
        onLoaded: root.applyConfigJson(text())
    }

    Timer {
        id: statusTimer
        interval: 2500
        onTriggered: if (!root.runningJob) root.statusText = ""
    }

    Timer {
        id: gitDeferTimer
        interval: 220
        onTriggered: if (root.overlayVisible && root.showGit) root.refreshGit(false)
    }

    // Static reusable Process objects (zero createObject leaks)
    Process {
        id: gitProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed && typeof parsed === "object") {
                        root.gitData = parsed;
                        root.updateGitDisplayText();
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: saveCfgProc
        stdinEnabled: true
        onStarted: {
            write(root._pendingSaveJson);
            stdinEnabled = false;
        }
        onExited: {
            stdinEnabled = true;
            root.setTransientStatus("Saved config");
            root.showConfig = false;
            if (root.showGit) root.refreshGit(true);
        }
    }

    Process {
        id: copyProc
        stdinEnabled: true
        onStarted: {
            write(root._pendingCopyText);
            stdinEnabled = false;
        }
        onExited: {
            stdinEnabled = true;
            root.setTransientStatus("Copied");
        }
    }

    Process {
        id: presetProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.runningJob = false;
                root.statusText = "";
                const raw = (text || "").trim();
                try {
                    const res = JSON.parse(raw || "{}");
                    root.pushEntry("preset", res.title || root._pendingPresetLabel, res.output || "");
                } catch (e) {
                    root.pushEntry("preset", root._pendingPresetLabel, raw || "Parse error");
                }
            }
        }
        onExited: {
            if (root.runningJob) {
                root.runningJob = false;
                root.statusText = "";
            }
        }
    }

    Process {
        id: promptProc
        stdinEnabled: true
        onStarted: {
            write(root._pendingPromptJson);
            stdinEnabled = false;
        }
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(line) {
                root._streamRawBuf = root._streamRawBuf.length > 0
                    ? (root._streamRawBuf + "\n" + line)
                    : line;
                if (root._streamEntryIndex >= 0) {
                    root.updateEntryText(root._streamEntryIndex, "AGENT", root._streamRawBuf);
                }
            }
        }
        onExited: function(exitCode) {
            stdinEnabled = true;
            root.runningJob = false;
            root.statusText = "";
            if (root._streamEntryIndex >= 0) {
                const finalTxt = root._streamRawBuf.trim() || ("(exit " + exitCode + ", empty output)");
                root.updateEntryText(root._streamEntryIndex, exitCode === 0 ? "AGENT" : "INFO", finalTxt);
                root._streamEntryIndex = -1;
            }
        }
    }

    ListModel {
        id: historyModel
    }

    // Light components for history blocks (Loader instantiates only one of the two)
    Component {
        id: plainBlockComp
        Text {
            property string blockContent: ""
            width: parent ? parent.width : 0
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: blockContent
            font.family: root.fMono
            font.pixelSize: 10
            color: root.cText
        }
    }

    Component {
        id: codeBlockComp
        Rectangle {
            id: codeBox
            property string blockContent: ""
            property bool justCopied: false
            width: parent ? parent.width : 0
            height: codeTxt.implicitHeight + 16
            radius: root.rad6
            color: root.cCodeBg
            border.width: 1
            border.color: root.cBorder

            Timer {
                id: copyFlashTimer
                interval: 1200
                onTriggered: codeBox.justCopied = false
            }

            Text {
                id: codeTxt
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8; rightMargin: 48 }
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: codeBox.blockContent
                font.family: root.fMono
                font.pixelSize: 10
                color: root.cText
            }

            Rectangle {
                anchors { top: parent.top; right: parent.right; margins: 4 }
                width: 40; height: 18; radius: root.rad4
                color: codeBox.justCopied ? root.cAccent : root.cCard
                Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: codeBox.justCopied ? "OK" : "COPY"
                    textFormat: Text.PlainText
                    font.family: root.fMono
                    font.pixelSize: 8
                    font.bold: true
                    color: codeBox.justCopied ? root.cOnAccent : root.cAccent
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        codeBox.justCopied = true;
                        copyFlashTimer.restart();
                        root.copyText(codeBox.blockContent);
                    }
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        focus: root.overlayVisible
        Keys.onPressed: function(ev) {
            if (ev.key === Qt.Key_Escape) {
                ev.accepted = true;
                if (root.showConfig) root.showConfig = false;
                else root.close();
            } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_L) {
                ev.accepted = true;
                root.clearHistory();
            } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_G) {
                ev.accepted = true;
                root.showGit = !root.showGit;
                if (root.showGit) root.refreshGit(false);
            } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_Comma) {
                ev.accepted = true;
                root.showConfig = !root.showConfig;
            }
        }

        // Light backdrop (hidden when transparent so GPU skips full-screen quad)
        Rectangle {
            anchors.fill: parent
            color: root.cBackdrop
            opacity: root.animShown ? 1.0 : 0.0
            visible: opacity > 0.001
            Behavior on opacity { NumberAnimation { duration: root.d(170) } }
            MouseArea { anchors.fill: parent; hoverEnabled: false; onClicked: root.close() }
        }

        // Quake top drop-down console (GPU Translate + transient layer cache)
        Rectangle {
            id: drawerBox
            property bool isMaximized: false
            width: Math.floor(isMaximized ? Math.max(720, parent.width - 24) : Math.min(1260, parent.width - 36))
            height: Math.floor(isMaximized ? Math.max(560, parent.height - 32) : Math.min(760, parent.height * 0.78))
            Behavior on width { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            anchors.horizontalCenter: parent.horizontalCenter
            y: 0
            transform: Translate {
                id: drawerTranslate
                y: root.animShown ? 12 : -drawerBox.height - 8
                Behavior on y {
                    NumberAnimation {
                        id: drawerSlideAnim
                        duration: root.d(210)
                        easing.type: Easing.OutCubic
                    }
                }
            }
            layer.enabled: drawerSlideAnim.running

            radius: root.rad20
            color: root.cDrawerBg
            border.width: 1
            border.color: root.cBorder

            MouseArea { anchors.fill: parent; hoverEnabled: false }

            Loader {
                id: mangaLoader
                anchors.fill: parent
                active: root.overlayVisible && root.sty.isManga && !Theme.uiPerfMode
                asynchronous: true
                sourceComponent: Component {
                    MangaEditChrome_UI {
                        visible: true
                        fxEnabled: root.overlayVisible && Theme.uiFxEnabled
                        accent: root.cAccent
                        radius: root.rad20
                        isDark: root.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: "DEVX // AGENT DRAWER"
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                z: 2

                // Top bar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    WindowControls_UI {
                        styleModuleId: "agent-drawer"
                        styleModuleTitle: "Agent Drawer"
                        isMaximized: drawerBox.isMaximized
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: drawerBox.isMaximized = !drawerBox.isMaximized
                    }
                    Text {
                        text: "Agent Drawer"
                        textFormat: Text.PlainText
                        font.family: root.fDisplay
                        font.pixelSize: root.fs15
                        font.bold: true
                        color: root.cText
                    }
                    Text {
                        text: root.gitData.branch ? ("[" + root.gitData.branch + "]") : ""
                        textFormat: Text.PlainText
                        font.family: root.fMono
                        font.pixelSize: 10
                        color: root.cAccent
                    }
                    Text {
                        visible: root.statusText.length > 0
                        text: root.statusText
                        textFormat: Text.PlainText
                        font.family: root.fMono
                        font.pixelSize: 9
                        color: root.cInfo
                        elide: Text.ElideRight
                        Layout.maximumWidth: 180
                    }
                    Item { Layout.fillWidth: true }
                    Repeater {
                        model: root.presetsModel
                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: prT.implicitWidth + 12
                            radius: root.rad6
                            color: root.cElevated
                            border.width: 1
                            border.color: root.cBorder
                            opacity: root.runningJob ? 0.45 : 1.0
                            Text {
                                id: prT
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: parent.modelData.label
                                textFormat: Text.PlainText
                                font.family: root.fMono
                                font.pixelSize: 9
                                color: root.cText
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: false
                                enabled: !root.runningJob
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.runPreset(parent.modelData.id, parent.modelData.label)
                            }
                        }
                    }
                    Rectangle {
                        Layout.preferredHeight: 24; Layout.preferredWidth: 42; radius: root.rad6
                        color: root.showGit ? root.cAccent : root.cElevated
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "GIT"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 9
                            font.bold: true
                            color: root.showGit ? root.cOnAccent : root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.showGit = !root.showGit;
                                if (root.showGit) root.refreshGit(false);
                            }
                        }
                    }
                    Rectangle {
                        Layout.preferredHeight: 24; Layout.preferredWidth: 42; radius: root.rad6
                        color: root.showConfig ? root.cAccent : root.cElevated
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "CFG"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 9
                            font.bold: true
                            color: root.showConfig ? root.cOnAccent : root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showConfig = !root.showConfig
                        }
                    }
                    Rectangle {
                        Layout.preferredHeight: 24; Layout.preferredWidth: 42; radius: root.rad6
                        color: root.cElevated
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "CLR"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 9
                            color: root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.clearHistory()
                        }
                    }
                }

                // Inline config bar (lazy-loaded only when CFG is open)
                Loader {
                    id: configLoader
                    active: root.showConfig
                    visible: active
                    Layout.fillWidth: true
                    Layout.preferredHeight: active ? 68 : 0
                    sourceComponent: Component {
                        Rectangle {
                            property alias cliText: cliField.text
                            property alias repoText: repoField.text
                            radius: root.rad10
                            color: root.cElevated
                            border.width: 1
                            border.color: root.cAccent
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    TextField {
                                        id: cliField
                                        Layout.fillWidth: true
                                        implicitHeight: 24
                                        text: root.cliCommand
                                        onTextEdited: root.cliCommand = text
                                        placeholderText: "CLI command (e.g. ollama run llama3.2, aichat, or env DEVX_AGENT_CMD)"
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        color: root.cText
                                        placeholderTextColor: root.cTextDim
                                        background: Rectangle { radius: root.rad6; color: root.cCard; border.width: 1; border.color: root.cBorder }
                                    }
                                    TextField {
                                        id: repoField
                                        Layout.fillWidth: true
                                        implicitHeight: 24
                                        text: root.repoPath
                                        onTextEdited: root.repoPath = text
                                        placeholderText: "Git repository path"
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        color: root.cText
                                        placeholderTextColor: root.cTextDim
                                        background: Rectangle { radius: root.rad6; color: root.cCard; border.width: 1; border.color: root.cBorder }
                                    }
                                }
                                Rectangle {
                                    Layout.preferredWidth: 66
                                    Layout.preferredHeight: 34
                                    radius: root.rad8
                                    color: root.cAccent
                                    Text {
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: "SAVE"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.cOnAccent
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: false
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.saveConfig()
                                    }
                                }
                            }
                        }
                    }
                }

                // Split body: Virtualized ListView History + Lazy Git Inspector
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // Main console history
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.rad12
                        color: root.cCard
                        border.width: 1
                        border.color: root.cBorder

                        Text {
                            visible: historyModel.count === 0
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                            text: "Quake console ready. Run a quick preset above or ask your configured CLI agent below.\nHistory stays intact across hide/show."
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 10
                            color: root.cTextDim
                            wrapMode: Text.WordWrap
                        }

                        ListView {
                            id: historyList
                            anchors.fill: parent
                            anchors.margins: 10
                            clip: true
                            spacing: 8
                            model: historyModel
                            reuseItems: true
                            cacheBuffer: 400
                            pixelAligned: true
                            boundsBehavior: Flickable.StopAtBounds
                            onCountChanged: positionViewAtEnd()

                            delegate: Rectangle {
                                id: entryBox
                                required property string role
                                required property string title
                                required property var blocks
                                readonly property bool isUser: role === "user"

                                width: historyList.width
                                height: eCol.implicitHeight + 14
                                radius: root.rad9
                                color: isUser ? root.cUserEntryBg : root.cElevated
                                border.width: 1
                                border.color: isUser ? root.cAccent : root.cBorder

                                Column {
                                    id: eCol
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 7 }
                                    spacing: 4

                                    Text {
                                        width: parent.width
                                        text: entryBox.title
                                        textFormat: Text.PlainText
                                        font.family: root.fMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: entryBox.isUser ? root.cAccent : root.cInfo
                                    }

                                    Repeater {
                                        model: entryBox.blocks
                                        delegate: Loader {
                                            id: blkLoader
                                            required property bool isCode
                                            required property string content
                                            width: eCol.width
                                            sourceComponent: isCode ? codeBlockComp : plainBlockComp
                                            Binding {
                                                target: blkLoader.item
                                                property: "blockContent"
                                                value: blkLoader.content
                                                when: blkLoader.item !== null
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Right Git Inspector (lazy-loaded only when showGit is true)
                    Loader {
                        id: gitLoader
                        active: root.showGit
                        visible: active
                        Layout.preferredWidth: active ? 300 : 0
                        Layout.fillHeight: true
                        sourceComponent: Component {
                            Rectangle {
                                radius: root.rad12
                                color: root.cCard
                                border.width: 1
                                border.color: root.cBorder

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "GIT INSPECTOR"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: root.cAccent
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: root.showDiff ? "STAT" : "DIFF"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 9
                                            color: root.cInfo
                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.toggleDiffMode()
                                            }
                                        }
                                        Text {
                                            text: "  ↻"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono
                                            font.pixelSize: 11
                                            color: root.cTextDim
                                            MouseArea {
                                                anchors.fill: parent
                                                hoverEnabled: false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.refreshGit(true)
                                            }
                                        }
                                    }

                                    Flickable {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        pixelAligned: true
                                        boundsBehavior: Flickable.StopAtBounds
                                        contentWidth: width
                                        contentHeight: gitTxt.implicitHeight
                                        interactive: contentHeight > height

                                        Text {
                                            id: gitTxt
                                            width: parent.width
                                            wrapMode: Text.Wrap
                                            textFormat: Text.PlainText
                                            text: root.gitDisplayText
                                            font.family: root.fMono
                                            font.pixelSize: 9
                                            color: root.cText
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom prompt input bar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    TextField {
                        id: promptInput
                        Layout.fillWidth: true
                        implicitHeight: 34
                        placeholderText: "Prompt configured CLI agent (Enter to send, Esc to hide)…"
                        font.family: root.fMono
                        font.pixelSize: 11
                        color: root.cText
                        placeholderTextColor: root.cTextDim
                        background: Rectangle {
                            radius: root.rad9
                            color: root.cCard
                            border.width: 1
                            border.color: promptInput.activeFocus ? root.cAccent : root.cBorder
                        }
                        onAccepted: root.sendPrompt()
                    }
                    Rectangle {
                        Layout.preferredWidth: 74
                        Layout.preferredHeight: 34
                        radius: root.rad9
                        color: root.runningJob ? root.cDanger : root.cAccent
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: root.runningJob ? "STOP" : "SEND"
                            textFormat: Text.PlainText
                            font.family: root.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.runningJob ? "#FFFFFF" : root.cOnAccent
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.runningJob ? root.stopJob() : root.sendPrompt()
                        }
                    }
                }
            }
        }
    }
}
