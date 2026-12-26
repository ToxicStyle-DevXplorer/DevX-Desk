pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"

Item {
    id: root
    property var sty: Theme.resolveStyle("island")
    property alias activeDevPortsModel: activeDevPortsModel
    property string filterId: "devx"
    property string icon: "󰊢"
    property string label: "DEVX"
    property bool expanded: false
    property bool isCurrentTab: false
    property bool isCompactTab: false
    readonly property bool hasActiveDrawer: activeDrawer !== ""
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    readonly property bool isTabVisible: root.expanded && root.isCurrentTab
    readonly property string islandHelperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/island_helper"

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: root.sty.dur(150)
    readonly property int animSmooth: root.sty.dur(280)

    // --- Dynamic height: 128 base -> 172 ports drawer / 178 OTA patch drawer ---
    property string activeDrawer: "" // "", "ports", "update"
    readonly property real expandedHeight: activeDrawer === "update" ? 178 : (activeDrawer !== "" ? 172 : 128)

    onExpandedChanged: {
        if (!expanded && activeDrawer !== "") {
            activeDrawer = "";
        }
        if (expanded && isCurrentTab) {
            triggerLocalPoll(false);
        }
    }

    onIsCurrentTabChanged: {
        if (isCurrentTab) {
            triggerLocalPoll(false);
            checkRiceUpdates(false);
        }
    }

    Component.onCompleted: triggerLocalPoll(true)
    Component.onDestruction: {
        localDevProc.running = false;
        ghCiProc.running = false;
        gitPushProc.running = false;
        riceCheckProc.running = false;
        riceApplyProc.running = false;
        portRefreshTimer.stop();
        localPollTimer.stop();
        ciPollTimer.stop();
    }

    // --- Динамический список репозиториев ---
    property var repoList: Config.devRepos
    property int activeRepoIdx: 0
    property int _repoSlideDir: 1
    property real logoSpinAngle: 0
    readonly property string currentRepoPath: repoList.length > 0 ? repoList[activeRepoIdx % repoList.length] : Quickshell.env("HOME")
    readonly property string currentRepoName: currentRepoPath.split("/").filter(s => s.length > 0).slice(-1)[0] || "repo"

    // --- Локальное состояние Git и дневная статистика по всем repoList ---
    property string gitBranch: "main"
    property int dirtyFilesCount: 0
    property int aheadCount: 0
    property int behindCount: 0
    property string lastCommitMsg: "clean working tree"
    property string lastGitError: ""
    property bool isPushing: false

    property int todayCommits: 0
    property int todayAddedLines: 0
    property int todayDeletedLines: 0

    // --- Статус GitHub Actions CI ---
    property string ciStatus: "none" // "success", "failure", "in_progress", "none"
    property string ciWorkflowName: ""

    // --- Local Quickshell errors, Dev ports & DevX-Desk OTA GitHub Patches ---
    property int qsErrorCount: 0
    ListModel { id: activeDevPortsModel }
    property string _lastPortsSignature: ""

    readonly property string riceGithubUrl: "https://github.com/ToxicStyle-DevXplorer/DevX-Desk.git"
    property string riceUpdateStatus: "idle" // "idle" | "checking" | "up_to_date" | "available" | "updating" | "updated" | "error"
    property int riceUpdatesCount: 0
    property string riceLocalSha: ""
    property string riceRemoteSha: ""
    property string riceLatestPatchMsg: ""
    property string riceUpdateError: ""
    property string riceUpdateDetail: ""
    property double _lastUpdateCheckMs: 0

    // --- Orbital logo alert & accent state ---
    readonly property bool hasCritAlert: root.qsErrorCount > 0 || root.ciStatus === "failure" || root.lastGitError !== "" || root.riceUpdateStatus === "error"
    readonly property bool hasWarnState: root.dirtyFilesCount > 0 || root.isPushing || root.ciStatus === "in_progress" || root.riceUpdatesCount > 0 || root.riceUpdateStatus === "updating"
    readonly property color logoAccent: root.hasCritAlert
                                      ? root.sty.dangerSolid
                                      : (root.hasWarnState ? root.sty.warningSolid : root.sty.accent)

    // --- Флаги защиты от гонок при быстром переключении репозитория ---
    property bool _pendingLocalRefresh: false
    property bool _pendingCiRefresh: false
    property double _lastHeavyStatsMs: 0

    Behavior on logoSpinAngle {
        enabled: root.sty.allowAnims
        NumberAnimation { duration: 480; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
    }

    function triggerLocalPoll(forceHeavy: bool): void {
        if (forceHeavy) _lastHeavyStatsMs = 0;
        if (localDevProc.running) {
            _pendingLocalRefresh = true;
            return;
        }
        let nowMs = Date.now();
        let needHeavy = forceHeavy || (nowMs - _lastHeavyStatsMs >= 30000);
        if (needHeavy) _lastHeavyStatsMs = nowMs;

        localDevProc.activePath = root.currentRepoPath;
        localDevProc.allPaths = root.repoList;
        localDevProc.includeHeavyStats = needHeavy ? "1" : "0";
        localDevProc.running = true;
    }

    function triggerCiPoll(): void {
        if (ghCiProc.running) {
            _pendingCiRefresh = true;
            return;
        }
        ghCiProc.repoPath = root.currentRepoPath;
        ghCiProc.running = true;
    }

    function onMiddleAction(modifiers: int): void {
        if ((modifiers || 0) & Qt.ShiftModifier) {
            openRepoOnGithub(currentRepoPath);
        } else {
            openRepoTerminal(currentRepoPath);
        }
    }

    function cycleRepo(dir: int): void {
        if (repoList.length <= 1) return;
        _repoSlideDir = dir >= 0 ? 1 : -1;
        logoSpinAngle += (dir >= 0 ? 360 : -360);
        activeRepoIdx = (activeRepoIdx + dir + repoList.length) % repoList.length;
        lastGitError = "";
        ciStatus = "none";
        triggerLocalPoll(false);
        triggerCiPoll();
    }

    function openRepoTerminal(repoPath: string): void {
        root.requestCollapse();
        Quickshell.execDetached([root.islandHelperPath, "--devx-action", "open-term", repoPath]);
    }

    function openRepoOnGithub(repoPath: string): void {
        Quickshell.execDetached([root.islandHelperPath, "--devx-action", "open-github", repoPath]);
        root.requestBurst("󰊤", "OPEN GITHUB", root.sty.accent, 2500, "");
    }

    function checkRiceUpdates(manual: bool): void {
        if (riceCheckProc.running || riceApplyProc.running) return;
        const nowMs = Date.now();
        if (!manual && (nowMs - _lastUpdateCheckMs) < 600000) return;
        _lastUpdateCheckMs = nowMs;
        riceUpdateStatus = "checking";
        riceUpdateError = "";
        riceUpdateDetail = "";
        riceCheckProc.manualTrigger = !!manual;
        riceCheckProc.running = true;
    }

    function applyRiceUpdate(): void {
        if (riceApplyProc.running || riceCheckProc.running) return;
        riceUpdateStatus = "updating";
        riceUpdateError = "";
        riceUpdateDetail = "";
        riceApplyProc.running = true;
    }

    function syncCommitAndPush(): void {
        if (isPushing || gitPushProc.running) return;
        isPushing = true;
        lastGitError = "";
        gitPushProc.mode = "push";
        gitPushProc.repoPath = root.currentRepoPath;
        gitPushProc.running = true;
    }

    function pullRebaseRepo(): void {
        if (isPushing || gitPushProc.running) return;
        isPushing = true;
        lastGitError = "";
        gitPushProc.mode = "pull";
        gitPushProc.repoPath = root.currentRepoPath;
        gitPushProc.running = true;
    }

    function killDevPort(portStr: string): void {
        Quickshell.execDetached([root.islandHelperPath, "--devx-action", "kill-port", String(portStr)]);
        root.requestBurst("󰅙", "KILLED :" + portStr, root.sty.warningSolid, 2000, "");
        portRefreshTimer.restart();
    }

    Timer {
        id: portRefreshTimer
        interval: 450
        onTriggered: root.triggerLocalPoll(false)
    }

    function genUuidCopy(): void {
        let hex = [];
        for (let i = 0; i < 256; i++) hex[i] = (i + 0x100).toString(16).slice(1);
        let r = new Uint8Array(16);
        for (let j = 0; j < 16; j++) r[j] = Math.floor(Math.random() * 256);
        r[6] = (r[6] & 0x0f) | 0x40;
        r[8] = (r[8] & 0x3f) | 0x80;
        let uuid = hex[r[0]] + hex[r[1]] + hex[r[2]] + hex[r[3]] + "-" +
                   hex[r[4]] + hex[r[5]] + "-" + hex[r[6]] + hex[r[7]] + "-" +
                   hex[r[8]] + hex[r[9]] + "-" + hex[r[10]] + hex[r[11]] + hex[r[12]] + hex[r[13]] + hex[r[14]] + hex[r[15]];
        Quickshell.execDetached(["wl-copy", "--", uuid]);
        root.requestBurst("󰆏", "UUID COPIED", root.sty.successSolid, 2500, "");
    }

    function genSecretCopy(): void {
        Quickshell.execDetached([root.islandHelperPath, "--devx-action", "gen-secret"]);
        root.requestBurst("󰌆", "KEY 24C COPIED", "#A855F7", 2500, "");
    }

    function genTimestampCopy(): void {
        let epoch = String(Math.floor(Date.now() / 1000));
        Quickshell.execDetached(["wl-copy", "--", epoch]);
        root.requestBurst("󰥔", "EPOCH COPIED", root.sty.info, 2500, "");
    }

    function copySshPubKey(): void {
        Quickshell.execDetached([root.islandHelperPath, "--devx-action", "copy-ssh"]);
        root.requestBurst("󰣀", "SSH PUB COPIED", root.sty.successSolid, 2500, "");
    }

    function openQsLog(): void {
        root.requestCollapse();
        Quickshell.execDetached([root.islandHelperPath, "--devx-action", "open-qslog"]);
    }

    // =========================================================================
    // 1. ЛОКАЛЬНЫЙ ОПРОС (C++20: git + qs log + /proc/net/tcp)
    // =========================================================================
    Process {
        id: localDevProc
        property string activePath: root.currentRepoPath
        property var allPaths: root.repoList
        property string includeHeavyStats: "1"

        command: [root.islandHelperPath, "--devx-local", localDevProc.activePath, localDevProc.includeHeavyStats].concat(localDevProc.allPaths)

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    root.gitBranch = d.branch || "main";
                    root.dirtyFilesCount = d.dirty || 0;
                    root.aheadCount = d.ahead || 0;
                    root.behindCount = d.behind || 0;
                    root.lastCommitMsg = d.msg || "";
                    if (d.heavy) {
                        root.todayCommits = d.todayC || 0;
                        root.todayAddedLines = d.addL || 0;
                        root.todayDeletedLines = d.delL || 0;
                    }
                    root.qsErrorCount = d.qsErr || 0;

                    let ports = Array.isArray(d.ports) ? d.ports : [];
                    let sig = ports.join(",");
                    if (sig !== root._lastPortsSignature) {
                        root._lastPortsSignature = sig;
                        activeDevPortsModel.clear();
                        for (let i = 0; i < ports.length; i++) {
                            activeDevPortsModel.append({ portStr: String(ports[i]) });
                        }
                    }
                } catch (e) {}
            }
        }

        onRunningChanged: {
            if (!running && root._pendingLocalRefresh) {
                root._pendingLocalRefresh = false;
                root.triggerLocalPoll(false);
            }
        }
    }

    // =========================================================================
    // 2. СЕТЕВОЙ ОПРОС GITHUB ACTIONS (C++20)
    // =========================================================================
    Process {
        id: ghCiProc
        property string repoPath: root.currentRepoPath
        command: [root.islandHelperPath, "--devx-ci", ghCiProc.repoPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    root.ciStatus = String(d.status || "none");
                    root.ciWorkflowName = String(d.workflow || "");
                } catch (e) {}
            }
        }
        onRunningChanged: {
            if (!running && root._pendingCiRefresh) {
                root._pendingCiRefresh = false;
                root.triggerCiPoll();
            }
        }
    }

    // =========================================================================
    // 3. СИНХРОНИЗАЦИЯ PUSH / PULL (C++20)
    // =========================================================================
    Process {
        id: gitPushProc
        property string repoPath: ""
        property string mode: "push"
        command: [root.islandHelperPath, "--devx-sync", gitPushProc.repoPath, gitPushProc.mode]
        onRunningChanged: if (!running) root.isPushing = false
        stdout: StdioCollector {
            onStreamFinished: {
                let wasPull = (gitPushProc.mode === "pull");
                root.isPushing = false;
                try {
                    let d = JSON.parse(text);
                    if (d.code === 0) {
                        root.lastGitError = "";
                        root.requestBurst("󰊢", wasPull ? "PULLED OK" : "PUSHED OK", root.sty.successSolid, 3000, "");
                        root.triggerLocalPoll(true);
                        root.triggerCiPoll();
                    } else {
                        root.lastGitError = String(d.msg || (wasPull ? "git pull error" : "git push error"));
                        root.requestBurst("󰅙", wasPull ? "PULL FAILED" : "PUSH FAILED", root.sty.dangerSolid, 4000, "");
                    }
                } catch (e) {
                    root.lastGitError = wasPull ? "git pull error" : "git push error";
                }
            }
        }
    }

    // =========================================================================
    // 4. DEVX-DESK OTA GITHUB PATCH CHECKER & OPT-IN UPDATER (C++20)
    // =========================================================================
    Process {
        id: riceCheckProc
        property bool manualTrigger: false
        command: [root.islandHelperPath, "--devx-ota-check"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((text || "").trim() || "{}");
                    if (d.ok) {
                        root.riceUpdatesCount = d.behind || 0;
                        root.riceLocalSha = d.local || "";
                        root.riceRemoteSha = d.remote || "";
                        root.riceLatestPatchMsg = d.msg || "";
                        root.riceUpdateError = "";
                        root.riceUpdateStatus = root.riceUpdatesCount > 0 ? "available" : "up_to_date";
                        if (riceCheckProc.manualTrigger) {
                            if (root.riceUpdatesCount > 0) {
                                root.requestBurst("󰚰", "PATCH +" + root.riceUpdatesCount + " READY", root.sty.warningSolid, 3200, "");
                            } else {
                                root.requestBurst("󰄬", "RICE UP TO DATE", root.sty.successSolid, 2400, "");
                            }
                        }
                    } else {
                        root.riceUpdateStatus = "error";
                        root.riceUpdateError = d.err || "GitHub unreachable";
                        if (riceCheckProc.manualTrigger) {
                            root.requestBurst("󰅙", "CHECK FAILED", root.sty.dangerSolid, 3200, "");
                        }
                    }
                } catch (e) {
                    root.riceUpdateStatus = "error";
                    root.riceUpdateError = "Invalid update response";
                }
            }
        }
    }

    Process {
        id: riceApplyProc
        command: [root.islandHelperPath, "--devx-ota-apply", root.riceGithubUrl]
        onExited: (exitCode) => {
            if (root.riceUpdateStatus === "updating") {
                root.riceUpdateStatus = "error";
                root.riceUpdateError = exitCode !== 0
                    ? ("OTA helper exited with code " + exitCode)
                    : "OTA helper returned no status";
                root.requestBurst("󰅙", "PATCH FAILED", root.sty.dangerSolid, 4200, "");
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const raw = (text || "").trim();
                    if (!raw) return;
                    const d = JSON.parse(raw);
                    if (d.ok) {
                        const appliedCnt = Number(d.applied) || 0;
                        const rebuilt = Array.isArray(d.rebuilt) ? d.rebuilt : [];
                        root.riceLocalSha = d.sha || root.riceRemoteSha;
                        root.riceRemoteSha = root.riceLocalSha;
                        root.riceLatestPatchMsg = d.msg || "Patched successfully";
                        root.riceUpdatesCount = 0;
                        root.riceUpdateError = "";
                        let notes = [];
                        if (rebuilt.length > 0) notes.push("rebuilt: " + rebuilt.join(", "));
                        if (d.stashed) notes.push("local edits restored");
                        root.riceUpdateDetail = notes.join(" • ");
                        root.riceUpdateStatus = "updated";
                        const burstText = appliedCnt > 0
                            ? ("PATCHED +" + appliedCnt + (rebuilt.length > 0 ? " +BIN" : " OK"))
                            : "ALREADY LATEST";
                        root.requestBurst("󰚰", burstText, root.sty.successSolid, 3800, "");
                        root.triggerLocalPoll(true);
                    } else {
                        root.riceUpdateStatus = "error";
                        root.riceUpdateError = String(d.err || "Update failed");
                        root.riceUpdateDetail = "";
                        root.requestBurst("󰅙", "PATCH FAILED", root.sty.dangerSolid, 4200, "");
                    }
                } catch (e) {
                    root.riceUpdateStatus = "error";
                    root.riceUpdateError = "Invalid OTA response";
                    root.riceUpdateDetail = "";
                }
            }
        }
    }

    // Опрос работает ТОЛЬКО когда вкладка DevX активна или видна в компактной капсуле (0% CPU в покое)
    Timer {
        id: localPollTimer
        interval: root.isTabVisible ? 8000 : 30000
        running: root.isTabVisible || root.isCompactTab
        repeat: true
        onTriggered: root.triggerLocalPoll(false)
    }

    // GitHub Actions CI: опрашиваем только когда вкладка DevX видна
    Timer {
        id: ciPollTimer
        interval: 45000
        running: root.isTabVisible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.triggerCiPoll()
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД
    // =========================================================================
    property Component compactView: Row {
        spacing: root.gridGap

        WheelHandler {
            onWheel: (event) => root.cycleRepo(event.angleDelta.y > 0 ? -1 : 1)
        }

        Rectangle {
            id: cmpAlertDot
            anchors.verticalCenter: parent.verticalCenter
            readonly property bool hasAlert: root.qsErrorCount > 0 || root.ciStatus === "failure"
            visible: hasAlert
            width: 6
            height: 6
            radius: 3
            color: root.sty.dangerSolid

            SequentialAnimation on opacity {
                running: cmpAlertDot.hasAlert && root.isCompactTab && root.sty.allowAnims
                loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 750; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 750; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) cmpAlertDot.opacity = 1.0
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.currentRepoName + ":" + root.gitBranch + (root.dirtyFilesCount > 0 ? (" *" + root.dirtyFilesCount) : "")
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.dirtyFilesCount > 0 ? root.sty.warning : root.sty.text
            Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 14
            width: cmpTodayTxt.implicitWidth + 6
            radius: root.sty.rad(4)
            color: Qt.alpha(root.sty.accent, 0.2)
            border.width: 1
            border.color: root.sty.accent

            Text {
                id: cmpTodayTxt
                anchors.centerIn: parent
                text: root.todayCommits + "c"
                textFormat: Text.PlainText
                font.family: root.sty.fontMono
                font.pixelSize: 7
                font.bold: true
                color: root.sty.accent
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + (root.gridGap * 2)

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.gridGap
            spacing: root.gridGap

            DevxTopRow {
                devxRoot: root
            }

            // РЯД 2: ДНЕВНОЙ ПРОГРЕСС КОДА (COMMITS / +LINES / -LINES) + QS LOG
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: root.sty.rad(6)
                    color: root.sty.card; border.width: 1; border.color: root.sty.border
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "TODAY: " + root.todayCommits + " COMMITS"
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono; font.pixelSize: 7; font.bold: true; color: root.sty.text
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: root.sty.rad(6)
                    color: root.sty.card; border.width: 1; border.color: root.sty.border
                    Row {
                        anchors.centerIn: parent
                        spacing: root.gridGap
                        Text { text: "+" + root.todayAddedLines; textFormat: Text.PlainText; font.family: root.sty.fontMono; font.pixelSize: 8; font.bold: true; color: root.sty.success }
                        Text { text: "-" + root.todayDeletedLines; textFormat: Text.PlainText; font.family: root.sty.fontMono; font.pixelSize: 8; font.bold: true; color: root.sty.danger }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 76; Layout.preferredHeight: 20; radius: root.sty.rad(6)
                    color: root.qsErrorCount > 0
                           ? Qt.alpha(root.sty.dangerSolid, qsHover.hovered ? 0.30 : 0.22)
                           : (qsHover.hovered ? Qt.alpha(root.sty.successSolid, 0.14) : root.sty.card)
                    border.width: 1
                    border.color: root.qsErrorCount > 0 ? root.sty.dangerSolid : (qsHover.hovered ? root.sty.successSolid : root.sty.border)
                    scale: qsMa.pressed ? 0.93 : 1.0

                    Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    Behavior on scale { enabled: root.sty.allowAnims; NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.qsErrorCount > 0 ? ("󰀦 QS:" + root.qsErrorCount) : "󰄬 QS OK"
                        textFormat: Text.PlainText
                        font.family: root.sty.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.qsErrorCount > 0 ? root.sty.danger : root.sty.success
                        Behavior on color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animFast } }
                    }

                    HoverHandler { id: qsHover; enabled: root.isTabVisible }
                    MouseArea { id: qsMa; anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: root.openQsLog() }
                }
            }

            DevxGeneratorsRow {
                devxRoot: root
            }

            // ЛЕНИВЫЕ ДРОВЕРЫ: ACTIVE LOCAL PORTS & OPT-IN GITHUB OTA PATCHES
            Loader {
                Layout.fillWidth: true
                Layout.preferredHeight: active ? 38 : 0
                active: root.isTabVisible && root.activeDrawer === "ports"
                visible: active
                sourceComponent: portsDrawerComp
            }

            Component {
                id: portsDrawerComp
                DevxPortsDrawer {
                    devxRoot: root
                }
            }

            Loader {
                Layout.fillWidth: true
                Layout.preferredHeight: active ? 44 : 0
                active: root.isTabVisible && root.activeDrawer === "update"
                visible: active
                sourceComponent: updateDrawerComp
            }

            Component {
                id: updateDrawerComp
                DevxUpdateDrawer_UI {
                    devxRoot: root
                }
            }
        }
    }
}
