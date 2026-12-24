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
        Qt.resolvedUrl("../../scripts/agent_helper.py").toString().replace(/^file:\/\//, "")
    )

    readonly property bool isDark: Theme.uiIsDark
    readonly property color cBg: Theme.uiBg
    readonly property color cCard: Theme.uiCard
    readonly property color cElevated: Theme.uiElevated
    readonly property color cText: Theme.uiText
    readonly property color cTextDim: Theme.uiTextDim
    readonly property color cAccent: Theme.uiAccent
    readonly property color cOnAccent: Theme.uiOnAccent
    readonly property color cBorder: Theme.uiBorder
    readonly property color cDanger: Theme.uiDanger
    readonly property color cSuccess: Theme.uiSuccess
    readonly property color cInfo: Theme.uiInfo
    readonly property string fDisplay: Theme.uiFontDisplay
    readonly property string fMono: Theme.uiFontMono
    function r(n) { return Theme.uiRad(n); }
    function d(ms) { return Theme.uiDur(ms); }
    function fs(n) { return Math.max(9, Math.round(n * Theme.uiFontScale)); }

    property string cliCommand: ""
    property string repoPath: Quickshell.env("HOME") + "/Projects/DevX-Desk"
    property var history: []          // [{ role: "user"|"assistant"|"preset", title, text, blocks: [{isCode, content}] }]
    property var gitData: ({ isRepo: false, branch: "", status: "", stat: "", diff: "" })
    property bool runningJob: false
    property string statusText: ""
    property var activeProc: null

    visible: overlayVisible || drawerBox.y > -drawerBox.height + 2
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-agentdrawer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    function parseBlocks(text) {
        const src = String(text || "");
        const parts = src.split("```");
        let blocks = [];
        for (let i = 0; i < parts.length; i++) {
            let chunk = parts[i];
            if (i % 2 === 1) {
                // Strip optional language tag on first line
                const nl = chunk.indexOf("\n");
                if (nl >= 0 && nl < 20) chunk = chunk.slice(nl + 1);
                if (chunk.trim() !== "") blocks.push({ isCode: true, content: chunk.replace(/\n$/, "") });
            } else {
                if (chunk.trim() !== "") blocks.push({ isCode: false, content: chunk.trim() });
            }
        }
        return blocks.length > 0 ? blocks : [{ isCode: false, content: src }];
    }

    function pushEntry(role, title, text) {
        let arr = history.slice(-29);
        arr.push({ role: role, title: title, text: text, blocks: parseBlocks(text) });
        history = arr;
        Qt.callLater(() => {
            histFlick.contentY = Math.max(0, histFlick.contentHeight - histFlick.height);
        });
    }

    function open() {
        overlayVisible = true;
        animShown = true;
        loadConfig();
        refreshGit();
        Qt.callLater(() => promptInput.forceActiveFocus());
        if (Theme.uiIsManga) mangaChrome.triggerImpact();
    }

    function close() {
        overlayVisible = false;
        animShown = false;
    }

    function toggle() {
        if (overlayVisible) close();
        else open();
    }

    function copyText(txt) {
        const p = procFactory.createObject(root, {
            command: ["python3", root.helperPath, "copy-stdin"],
            stdinEnabled: true
        });
        p.done.connect(() => { root.statusText = "Copied"; p.destroy(); });
        p.started.connect(() => { p.write(JSON.stringify({ text: txt }) + "\n"); });
        p.running = true;
    }

    function loadConfig() {
        const p = procFactory.createObject(root, { command: ["python3", root.helperPath, "load-config"] });
        p.done.connect(out => {
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                if (res.config) {
                    if (root.cliCommand === "" && res.config.cliCommand) root.cliCommand = String(res.config.cliCommand);
                    if (res.config.repoPath && root.repoPath === "") root.repoPath = String(res.config.repoPath);
                }
            } catch (e) {}
            p.destroy();
        });
        p.running = true;
    }

    function saveConfig() {
        const p = procFactory.createObject(root, {
            command: ["python3", root.helperPath, "save-config-stdin"],
            stdinEnabled: true
        });
        p.done.connect(() => {
            root.statusText = "Saved config";
            root.showConfig = false;
            root.refreshGit();
            p.destroy();
        });
        p.started.connect(() => {
            p.write(JSON.stringify({ cliCommand: root.cliCommand, repoPath: root.repoPath }) + "\n");
        });
        p.running = true;
    }

    function refreshGit() {
        if (!gitProc.running) {
            gitProc.command = ["python3", root.helperPath, "git-info", root.repoPath];
            gitProc.running = true;
        }
    }

    function runPreset(presetId, label) {
        if (runningJob) return;
        runningJob = true;
        statusText = "Running " + label + "…";
        const p = procFactory.createObject(root, { command: ["python3", root.helperPath, "run-preset", presetId, root.repoPath] });
        activeProc = p;
        p.done.connect(out => {
            root.runningJob = false;
            root.activeProc = null;
            root.statusText = "";
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                root.pushEntry("preset", res.title || label, res.output || "");
            } catch (e) { root.pushEntry("preset", label, "Parse error"); }
            p.destroy();
        });
        p.running = true;
    }

    function sendPrompt() {
        const q = promptInput.text.trim();
        if (q === "" || runningJob) return;
        promptInput.text = "";
        pushEntry("user", "YOU", q);
        runningJob = true;
        statusText = "Running agent…";
        const p = procFactory.createObject(root, {
            command: ["python3", root.helperPath, "run-prompt-stdin"],
            stdinEnabled: true
        });
        activeProc = p;
        p.done.connect(out => {
            root.runningJob = false;
            root.activeProc = null;
            root.statusText = "";
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                root.pushEntry("assistant", res.ok ? "AGENT" : "INFO", res.output || "");
            } catch (e) { root.pushEntry("assistant", "ERROR", "Response parse error"); }
            p.destroy();
        });
        p.started.connect(() => {
            p.write(JSON.stringify({ prompt: q, cliCommand: root.cliCommand, repoPath: root.repoPath }) + "\n");
        });
        p.running = true;
    }

    function stopJob() {
        if (activeProc) {
            activeProc.running = false;
            activeProc = null;
        }
        runningJob = false;
        statusText = "Stopped";
    }

    Process {
        id: gitProc
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.gitData = JSON.parse((text || "").trim() || "{}"); } catch (e) {}
            }
        }
    }

    Component {
        id: procFactory
        Process {
            id: p
            property string buf: ""
            signal done(string output)
            stdout: SplitParser { splitMarker: ""; onRead: chunk => { p.buf += chunk; } }
            onExited: p.done(p.buf)
        }
    }

    Item {
        anchors.fill: parent
        focus: root.overlayVisible
        Keys.onEscapePressed: {
            if (root.showConfig) root.showConfig = false;
            else root.close();
        }

        // Light backdrop
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("#000000", root.isDark ? 0.36 : 0.16)
            opacity: root.animShown ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: root.d(170) } }
            MouseArea { anchors.fill: parent; onClicked: root.close() }
        }

        // Quake top drop-down console
        Rectangle {
            id: drawerBox
            width: Math.min(1080, parent.width - 48)
            height: Math.min(600, Math.round(parent.height * 0.62))
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.animShown ? 12 : -height - 8
            Behavior on y { NumberAnimation { duration: root.d(210); easing.type: Easing.OutCubic } }

            radius: root.r(20)
            color: Qt.alpha(root.cBg, Theme.uiSolid ? 1.0 : Math.max(0.88, Theme.uiAlpha))
            border.width: 1; border.color: root.cBorder
            clip: true

            MouseArea { anchors.fill: parent }

            MangaEditChrome_UI {
                id: mangaChrome
                visible: root.overlayVisible && Theme.uiIsManga
                fxEnabled: root.overlayVisible && Theme.uiFxEnabled
                accent: root.cAccent
                radius: parent.radius
                isDark: root.isDark
                perfMode: Theme.uiPerfMode
                tagText: "DEVX // AGENT DRAWER"
            }

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 14; spacing: 10; z: 2

                // Top bar
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    WindowControls_UI { onCloseRequested: root.close(); onMinimizeRequested: root.close(); onMaximizeToggled: {} }
                    Text { text: "Agent Drawer"; font.family: root.fDisplay; font.pixelSize: root.fs(15); font.bold: true; color: root.cText }
                    Text {
                        text: root.gitData.branch ? ("[" + root.gitData.branch + "]") : ""
                        font.family: root.fMono; font.pixelSize: 10; color: root.cAccent
                    }
                    Item { Layout.fillWidth: true }
                    Repeater {
                        model: [
                            { id: "git_summary", label: "git log" },
                            { id: "sys_health",  label: "health" },
                            { id: "recent_errors", label: "errors" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            height: 24; width: prT.implicitWidth + 12; radius: root.r(6); color: root.cElevated; border.width: 1; border.color: root.cBorder
                            Text { id: prT; anchors.centerIn: parent; text: modelData.label; font.family: root.fMono; font.pixelSize: 9; color: root.cText }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runPreset(modelData.id, modelData.label) }
                        }
                    }
                    Rectangle {
                        height: 24; width: 42; radius: root.r(6)
                        color: root.showGit ? root.cAccent : root.cElevated
                        Text { anchors.centerIn: parent; text: "GIT"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.showGit ? root.cOnAccent : root.cTextDim }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.showGit = !root.showGit; if (root.showGit) root.refreshGit(); } }
                    }
                    Rectangle {
                        height: 24; width: 42; radius: root.r(6)
                        color: root.showConfig ? root.cAccent : root.cElevated
                        Text { anchors.centerIn: parent; text: "CFG"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.showConfig ? root.cOnAccent : root.cTextDim }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showConfig = !root.showConfig }
                    }
                    Rectangle {
                        height: 24; width: 42; radius: root.r(6); color: root.cElevated
                        Text { anchors.centerIn: parent; text: "CLR"; font.family: root.fMono; font.pixelSize: 9; color: root.cTextDim }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.history = [] }
                    }
                }

                // Inline config bar (no hardcoded keys/secrets)
                Rectangle {
                    visible: root.showConfig
                    Layout.fillWidth: true; Layout.preferredHeight: 68; radius: root.r(10)
                    color: root.cElevated; border.width: 1; border.color: root.cAccent
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 10; spacing: 8
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 4
                            TextField {
                                id: cliField
                                Layout.fillWidth: true; implicitHeight: 24
                                text: root.cliCommand
                                onTextChanged: root.cliCommand = text
                                placeholderText: "CLI command (e.g. ollama run llama3.2, aichat, or env DEVX_AGENT_CMD)"
                                font.family: root.fMono; font.pixelSize: 10; color: root.cText; placeholderTextColor: root.cTextDim
                                background: Rectangle { radius: root.r(6); color: root.cCard; border.width: 1; border.color: root.cBorder }
                            }
                            TextField {
                                id: repoField
                                Layout.fillWidth: true; implicitHeight: 24
                                text: root.repoPath
                                onTextChanged: root.repoPath = text
                                placeholderText: "Git repository path"
                                font.family: root.fMono; font.pixelSize: 10; color: root.cText; placeholderTextColor: root.cTextDim
                                background: Rectangle { radius: root.r(6); color: root.cCard; border.width: 1; border.color: root.cBorder }
                            }
                        }
                        Rectangle {
                            Layout.preferredWidth: 66; Layout.preferredHeight: 34; radius: root.r(8); color: root.cAccent
                            Text { anchors.centerIn: parent; text: "SAVE"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cOnAccent }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.saveConfig() }
                        }
                    }
                }

                // Split body: History + Git inspector
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // Main console history
                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: root.r(12)
                        color: root.cCard; border.width: 1; border.color: root.cBorder
                        Flickable {
                            id: histFlick
                            anchors.fill: parent; anchors.margins: 10; clip: true
                            contentWidth: width; contentHeight: histCol.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: histCol
                                width: parent.width
                                spacing: 8

                                Text {
                                    visible: root.history.length === 0
                                    Layout.fillWidth: true
                                    text: "Quake console ready. Run a quick preset above or ask your configured CLI agent below.\nHistory stays intact across hide/show."
                                    font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim; wrapMode: Text.WordWrap
                                }

                                Repeater {
                                    model: root.history
                                    delegate: Rectangle {
                                        id: entryBox
                                        required property var modelData
                                        Layout.fillWidth: true
                                        implicitHeight: eCol.implicitHeight + 14
                                        radius: root.r(9)
                                        color: modelData.role === "user" ? Qt.alpha(root.cAccent, 0.14) : root.cElevated
                                        border.width: 1
                                        border.color: modelData.role === "user" ? root.cAccent : root.cBorder

                                        ColumnLayout {
                                            id: eCol
                                            anchors.fill: parent; anchors.margins: 7; spacing: 4
                                            Text {
                                                text: entryBox.modelData.title
                                                font.family: root.fMono; font.pixelSize: 9; font.bold: true
                                                color: entryBox.modelData.role === "user" ? root.cAccent : root.cInfo
                                            }
                                            Repeater {
                                                model: entryBox.modelData.blocks || []
                                                delegate: Item {
                                                    id: blk
                                                    required property var modelData
                                                    Layout.fillWidth: true
                                                    implicitHeight: modelData.isCode ? (codeTxt.implicitHeight + 16) : plainTxt.implicitHeight

                                                    Text {
                                                        id: plainTxt
                                                        visible: !blk.modelData.isCode
                                                        width: parent.width; wrapMode: Text.WrapAnywhere
                                                        text: blk.modelData.content
                                                        font.family: root.fMono; font.pixelSize: 10; color: root.cText
                                                    }

                                                    Rectangle {
                                                        visible: blk.modelData.isCode
                                                        anchors.fill: parent; radius: root.r(6)
                                                        color: Qt.alpha("#000000", root.isDark ? 0.40 : 0.08)
                                                        border.width: 1; border.color: root.cBorder

                                                        Text {
                                                            id: codeTxt
                                                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                            anchors.margins: 8; anchors.rightMargin: 48
                                                            wrapMode: Text.WrapAnywhere
                                                            text: blk.modelData.content
                                                            font.family: root.fMono; font.pixelSize: 10; color: root.cText
                                                        }

                                                        Rectangle {
                                                            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 4
                                                            width: 40; height: 18; radius: root.r(4); color: root.cCard
                                                            Text { anchors.centerIn: parent; text: "COPY"; font.family: root.fMono; font.pixelSize: 8; font.bold: true; color: root.cAccent }
                                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.copyText(blk.modelData.content) }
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

                    // Right Git Inspector
                    Rectangle {
                        visible: root.showGit
                        Layout.preferredWidth: 300; Layout.fillHeight: true; radius: root.r(12)
                        color: root.cCard; border.width: 1; border.color: root.cBorder
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 10; spacing: 6
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "GIT INSPECTOR"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cAccent }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: root.showDiff ? "STAT" : "DIFF"
                                    font.family: root.fMono; font.pixelSize: 9; color: root.cInfo
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showDiff = !root.showDiff }
                                }
                                Text {
                                    text: "  ↻"
                                    font.family: root.fMono; font.pixelSize: 11; color: root.cTextDim
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.refreshGit() }
                                }
                            }
                            Flickable {
                                Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                                contentWidth: width; contentHeight: gitTxt.implicitHeight
                                Text {
                                    id: gitTxt; width: parent.width; wrapMode: Text.WrapAnywhere
                                    text: root.showDiff
                                          ? (root.gitData.diff || "No unstaged diff")
                                          : ((root.gitData.status || "") + (root.gitData.stat ? "\n\n" + root.gitData.stat : ""))
                                    font.family: root.fMono; font.pixelSize: 9; color: root.cText
                                }
                            }
                        }
                    }
                }

                // Bottom prompt input bar
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    TextField {
                        id: promptInput
                        Layout.fillWidth: true; implicitHeight: 34
                        placeholderText: "Prompt configured CLI agent (Enter to send, Esc to hide)…"
                        font.family: root.fMono; font.pixelSize: 11; color: root.cText; placeholderTextColor: root.cTextDim
                        background: Rectangle { radius: root.r(9); color: root.cCard; border.width: 1; border.color: promptInput.activeFocus ? root.cAccent : root.cBorder }
                        onAccepted: root.sendPrompt()
                    }
                    Rectangle {
                        Layout.preferredWidth: 74; Layout.preferredHeight: 34; radius: root.r(9)
                        color: root.runningJob ? root.cDanger : root.cAccent
                        Text {
                            anchors.centerIn: parent
                            text: root.runningJob ? "STOP" : "SEND"
                            font.family: root.fMono; font.pixelSize: 10; font.bold: true
                            color: root.runningJob ? "#FFFFFF" : root.cOnAccent
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: root.runningJob ? root.stopJob() : root.sendPrompt()
                        }
                    }
                }
            }
        }
    }
}
