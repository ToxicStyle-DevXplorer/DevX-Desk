import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "devx"
    property string icon: "󰊢"
    property string label: "DEVX"
    property bool expanded: false
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: 150
    readonly property int animSmooth: 280

    // --- Динамическая высота: 128 базовый -> 172 с панелью портов ---
    property string activeDrawer: "" // "", "ports"
    readonly property real expandedHeight: activeDrawer !== "" ? 172 : 128

    onExpandedChanged: {
        if (!expanded && activeDrawer !== "") {
            activeDrawer = "";
        }
        if (expanded) {
            triggerLocalPoll(false);
        }
    }

    // --- Динамический список репозиториев ---
    property var repoList: [
        Quickshell.env("HOME") + "/.config/quickshell",
        Quickshell.env("HOME") + "/glyph-phone"
    ]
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

    // --- Статус GitHub Actions CI (изолированный сетевой запрос) ---
    property string ciStatus: "none" // "success", "failure", "in_progress", "none"
    property string ciWorkflowName: ""

    // --- Локальные ошибки Quickshell и активные Dev-порты ---
    property int qsErrorCount: 0
    ListModel { id: activeDevPortsModel }
    property string _lastPortsSignature: ""

    // --- Состояние и акцент орбитального логотипа ---
    readonly property bool hasCritAlert: root.qsErrorCount > 0 || root.ciStatus === "failure" || root.lastGitError !== ""
    readonly property bool hasWarnState: root.dirtyFilesCount > 0 || root.isPushing || root.ciStatus === "in_progress"
    readonly property color logoAccent: root.hasCritAlert
                                      ? "#F43F5E"
                                      : (root.hasWarnState ? "#F59E0B" : Theme.accentPrimary)

    // --- Флаги защиты от гонок при быстром переключении репозитория ---
    property bool _pendingLocalRefresh: false
    property bool _pendingCiRefresh: false
    property double _lastHeavyStatsMs: 0

    Behavior on logoSpinAngle {
        NumberAnimation { duration: 480; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
    }

    function triggerLocalPoll(forceHeavy) {
        if (forceHeavy) {
            _lastHeavyStatsMs = 0;
        }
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

    function triggerCiPoll() {
        if (ghCiProc.running) {
            _pendingCiRefresh = true;
            return;
        }
        ghCiProc.repoPath = root.currentRepoPath;
        ghCiProc.running = true;
    }

    function onMiddleAction(modifiers) {
        if ((modifiers || 0) & Qt.ShiftModifier) {
            openRepoOnGithub(currentRepoPath);
        } else {
            openRepoTerminal(currentRepoPath);
        }
    }

    function cycleRepo(dir) {
        if (repoList.length <= 1) return;
        _repoSlideDir = dir >= 0 ? 1 : -1;
        logoSpinAngle += (dir >= 0 ? 360 : -360);
        activeRepoIdx = (activeRepoIdx + dir + repoList.length) % repoList.length;
        lastGitError = "";
        ciStatus = "none";
        triggerLocalPoll(false);
        triggerCiPoll();
    }

    function openRepoTerminal(repoPath) {
        root.requestCollapse();
        Quickshell.execDetached(["sh", "-c",
            "DIR=\"$1\"; [ -d \"$DIR\" ] || DIR=\"$HOME\"; " +
            "kitty --directory \"$DIR\" || foot -D \"$DIR\" || alacritty --working-directory \"$DIR\"",
            "sh", repoPath
        ]);
    }

    function openRepoOnGithub(repoPath) {
        Quickshell.execDetached(["sh", "-c",
            "DIR=\"$1\"; " +
            "URL=$(git -C \"$DIR\" remote get-url origin 2>/dev/null); " +
            "if [ -n \"$URL\" ]; then " +
            "  HTTPS=$(printf '%s' \"$URL\" | sed -E 's#^git@([^:]+):#https://\\1/#; s#\\.git$##'); " +
            "  xdg-open \"$HTTPS\"; " +
            "fi",
            "sh", repoPath
        ]);
        root.requestBurst("󰊤", "OPEN GITHUB", Theme.accentPrimary, 2500, "");
    }

    function syncCommitAndPush() {
        if (isPushing || gitPushProc.running) return;
        isPushing = true;
        lastGitError = "";
        gitPushProc.mode = "push";
        gitPushProc.repoPath = root.currentRepoPath;
        gitPushProc.running = true;
    }

    function pullRebaseRepo() {
        if (isPushing || gitPushProc.running) return;
        isPushing = true;
        lastGitError = "";
        gitPushProc.mode = "pull";
        gitPushProc.repoPath = root.currentRepoPath;
        gitPushProc.running = true;
    }

    function killDevPort(portStr) {
        Quickshell.execDetached(["sh", "-c", "fuser -k \"$1\"/tcp >/dev/null 2>&1 || true", "sh", String(portStr)]);
        root.requestBurst("󰅙", "KILLED :" + portStr, "#F59E0B", 2000, "");
        portRefreshTimer.restart();
    }

    Timer {
        id: portRefreshTimer
        interval: 450
        onTriggered: root.triggerLocalPoll(false)
    }

    // Генерация UUID v4 на чистом JS без спавна python3/sh
    function genUuidCopy() {
        let hex = [];
        for (let i = 0; i < 256; i++) hex[i] = (i + 0x100).toString(16).slice(1);
        let r = new Uint8Array(16);
        for (let j = 0; j < 16; j++) r[j] = Math.floor(Math.random() * 256);
        r[6] = (r[6] & 0x0f) | 0x40;
        r[8] = (r[8] & 0x3f) | 0x80;
        let uuid = hex[r[0]] + hex[r[1]] + hex[r[2]] + hex[r[3]] + "-" +
                   hex[r[4]] + hex[r[5]] + "-" + hex[r[6]] + hex[r[7]] + "-" +
                   hex[r[8]] + hex[r[9]] + "-" + hex[r[10]] + hex[r[11]] + hex[r[12]] + hex[r[13]] + hex[r[14]] + hex[r[15]];
        Quickshell.execDetached(["wl-copy", uuid]);
        root.requestBurst("󰆏", "UUID COPIED", "#22C55E", 2500, "");
    }

    // Криптостойкий генератор пароля через /dev/urandom + tr без python3
    function genSecretCopy() {
        Quickshell.execDetached(["sh", "-c", "LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24 | wl-copy"]);
        root.requestBurst("󰌆", "KEY 24C COPIED", "#A855F7", 2500, "");
    }

    // Epoch timestamp на чистом JS без спавна sh/date
    function genTimestampCopy() {
        let epoch = String(Math.floor(Date.now() / 1000));
        Quickshell.execDetached(["wl-copy", epoch]);
        root.requestBurst("󰥔", "EPOCH COPIED", "#38BDF8", 2500, "");
    }

    function copySshPubKey() {
        Quickshell.execDetached(["sh", "-c",
            "K=$(ls \"$HOME\"/.ssh/id_ed25519.pub \"$HOME\"/.ssh/id_rsa.pub 2>/dev/null | head -n1); " +
            "[ -n \"$K\" ] && tr -d '\\n' < \"$K\" | wl-copy"
        ]);
        root.requestBurst("󰣀", "SSH PUB COPIED", "#22C55E", 2500, "");
    }

    function openQsLog() {
        root.requestCollapse();
        Quickshell.execDetached(["sh", "-c",
            "kitty -e sh -c 'qs log; read -n 1' || foot sh -c 'qs log; read -n 1' || alacritty -e sh -c 'qs log; read -n 1'"
        ]);
    }

    // =========================================================================
    // 1. ЛОКАЛЬНЫЙ ОПРОС: БЫСТРЫЙ STATUS (8с/25с) + ТЯЖЁЛЫЙ NUMSTAT (РАЗ В 30с)
    // =========================================================================
    Process {
        id: localDevProc
        property string activePath: root.currentRepoPath
        property var allPaths: root.repoList
        property string includeHeavyStats: "1"

        command: ["python3", "-c",
            "import sys, os, json, subprocess\n" +
            "active_repo, heavy = sys.argv[1], sys.argv[2] == '1'\n" +
            "repos = sys.argv[3:]\n" +
            "def run(cmd, cwd=None):\n" +
            "    try:\n" +
            "        return subprocess.check_output(cmd, cwd=cwd, stderr=subprocess.DEVNULL).decode('utf-8', errors='ignore').strip()\n" +
            "    except Exception:\n" +
            "        return ''\n" +
            "branch, dirty, ahead, behind, last_msg = 'no-git', 0, 0, 0, 'not a git repository'\n" +
            "if os.path.isdir(os.path.join(active_repo, '.git')):\n" +
            "    branch = run(['git', 'rev-parse', '--abbrev-ref', 'HEAD'], active_repo) or 'HEAD'\n" +
            "    porc = run(['git', 'status', '--porcelain'], active_repo)\n" +
            "    dirty = len([l for l in porc.splitlines() if l.strip()])\n" +
            "    ab = run(['git', 'rev-list', '--left-right', '--count', 'HEAD...@{upstream}'], active_repo).split()\n" +
            "    if len(ab) == 2:\n" +
            "        ahead, behind = int(ab[0]), int(ab[1])\n" +
            "    last_msg = run(['git', 'log', '-1', '--pretty=%s'], active_repo) or 'no commits'\n" +
            "out = {'branch': branch, 'dirty': dirty, 'ahead': ahead, 'behind': behind, 'msg': last_msg, 'heavy': heavy}\n" +
            "if heavy:\n" +
            "    scan_repos, seen_real = [], set()\n" +
            "    for r in repos:\n" +
            "        if os.path.isdir(os.path.join(r, '.git')):\n" +
            "            rp = os.path.realpath(r)\n" +
            "            if rp not in seen_real:\n" +
            "                seen_real.add(rp)\n" +
            "                scan_repos.append(r)\n" +
            "    today_c, add_l, del_l = 0, 0, 0\n" +
            "    for r in scan_repos:\n" +
            "        c_out = run(['git', 'rev-list', '--count', '--since=midnight', 'HEAD'], r)\n" +
            "        if c_out.isdigit(): today_c += int(c_out)\n" +
            "        st_out = run(['git', 'log', '--since=midnight', '--numstat', '--pretty=tformat:'], r)\n" +
            "        for ln in st_out.splitlines():\n" +
            "            parts = ln.split('\\t')\n" +
            "            if len(parts) >= 2 and parts[0].isdigit() and parts[1].isdigit():\n" +
            "                add_l += int(parts[0])\n" +
            "                del_l += int(parts[1])\n" +
            "    out['todayC'], out['addL'], out['delL'] = today_c, add_l, del_l\n" +
            "qs_err = 0\n" +
            "qlog = run(['qs', 'log', '--no-follow'])\n" +
            "if qlog:\n" +
            "    for ln in qlog.splitlines()[-60:]:\n" +
            "        low = ln.lower()\n" +
            "        if 'error' in low or 'qrc:' in low or 'typeerror' in low or 'referenceerror' in low:\n" +
            "            qs_err += 1\n" +
            "ports = []\n" +
            "ss_out = run(['ss', '-tln'])\n" +
            "watch = {'3000', '3001', '4200', '5173', '5432', '6379', '8000', '8080', '8888'}\n" +
            "for ln in ss_out.splitlines():\n" +
            "    for w in watch:\n" +
            "        if f':{w} ' in ln and w not in ports:\n" +
            "            ports.append(w)\n" +
            "out['qsErr'], out['ports'] = qs_err, sorted(ports)\n" +
            "print(json.dumps(out))\n"
        ].concat([localDevProc.activePath, localDevProc.includeHeavyStats], localDevProc.allPaths)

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

        onExited: {
            if (root._pendingLocalRefresh) {
                root._pendingLocalRefresh = false;
                root.triggerLocalPoll(false);
            }
        }
    }

    // =========================================================================
    // 2. ИЗОЛИРОВАННЫЙ СЕТЕВОЙ ОПРОС GITHUB ACTIONS (БЕЗ СПАВНА PYTHON3)
    // =========================================================================
    Process {
        id: ghCiProc
        property string repoPath: root.currentRepoPath
        command: ["sh", "-c",
            "DIR=\"$1\"; " +
            "command -v gh >/dev/null && [ -d \"$DIR/.git\" ] || { echo 'none|'; exit 0; }; " +
            "cd \"$DIR\" || exit 0; " +
            "gh run list --limit 1 --json status,conclusion,workflowName " +
            "--jq 'if length > 0 then (((.[0].conclusion // .[0].status // \"none\") | ascii_downcase) + \"|\" + (.[0].workflowName // \"\")) else \"none|\" end' 2>/dev/null || echo 'none|'",
            "sh", ghCiProc.repoPath
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = text.trim().split("|");
                root.ciStatus = (p[0] || "none").trim();
                root.ciWorkflowName = (p[1] || "").trim();
            }
        }
        onExited: {
            if (root._pendingCiRefresh) {
                root._pendingCiRefresh = false;
                root.triggerCiPoll();
            }
        }
    }

    // =========================================================================
    // 3. СИНХРОНИЗАЦИЯ PUSH / PULL С ПРОВЕРКОЙ РЕАЛЬНОГО КОДА ВЫХОДА
    // =========================================================================
    Process {
        id: gitPushProc
        property string repoPath: ""
        property string mode: "push" // "push" | "pull"
        command: ["sh", "-c",
            "DIR=\"$1\"; MODE=\"$2\"; cd \"$DIR\" || exit 1; " +
            "if [ \"$MODE\" = \"pull\" ]; then " +
            "  OUT=$(git pull --rebase --autostash 2>&1); CODE=$?; " +
            "else " +
            "  if [ -n \"$(git status --porcelain)\" ]; then " +
            "    git add -A && git commit -m 'chore: quick sync' >/dev/null 2>&1 || exit 2; " +
            "  fi; " +
            "  OUT=$(git push 2>&1); CODE=$?; " +
            "fi; " +
            "printf \"%d|%s\\n\" \"$CODE\" \"$OUT\"",
            "sh", gitPushProc.repoPath, gitPushProc.mode
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let wasPull = (gitPushProc.mode === "pull");
                root.isPushing = false;
                let idx = text.indexOf("|");
                let code = idx !== -1 ? parseInt(text.slice(0, idx), 10) : 1;
                let msg = idx !== -1 ? text.slice(idx + 1).trim() : text.trim();

                if (code === 0) {
                    root.lastGitError = "";
                    root.requestBurst("󰊢", wasPull ? "PULLED OK" : "PUSHED OK", "#22C55E", 3000, "");
                    root.triggerLocalPoll(true);
                    root.triggerCiPoll();
                } else {
                    root.lastGitError = msg.split("\n").slice(-1)[0] || (wasPull ? "git pull error" : "git push error");
                    root.requestBurst("󰅙", wasPull ? "PULL FAILED" : "PUSH FAILED", "#F43F5E", 4000, "");
                }
            }
        }
    }

    // Адаптивный таймер: 8с при раскрытом острове, 25с в свёрнутом фоне
    Timer {
        interval: root.expanded ? 8000 : 25000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.triggerLocalPoll(false)
    }

    // GitHub Actions CI: 45с при раскрытом острове, 120с в фоне
    Timer {
        interval: root.expanded ? 45000 : 120000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.triggerCiPoll()
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (ВЕТКА + DIRTY + ДНЕВНЫЕ КОММИТЫ + ИНДИКАТОР QS / CI)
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
            color: "#F43F5E"

            SequentialAnimation on opacity {
                running: cmpAlertDot.hasAlert
                loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 750; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 750; easing.type: Easing.InOutSine }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.currentRepoName + ":" + root.gitBranch + (root.dirtyFilesCount > 0 ? (" *" + root.dirtyFilesCount) : "")
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.dirtyFilesCount > 0 ? "#F59E0B" : Theme.textPrimary
            Behavior on color { ColorAnimation { duration: root.animFast } }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 14
            width: cmpTodayTxt.implicitWidth + 6
            radius: 4
            color: Qt.alpha(Theme.accentPrimary, 0.2)
            border.width: 1
            border.color: Theme.accentPrimary

            Text {
                id: cmpTodayTxt
                anchors.centerIn: parent
                text: root.todayCommits + "c"
                font.family: Theme.fontMono
                font.pixelSize: 7
                font.bold: true
                color: Theme.accentPrimary
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (ЛОГО + РЕПОЗИТОРИИ + СТАТИСТИКА КОДА + PUSH/PULL + ПОРТЫ)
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

            // =================================================================
            // РЯД 1: ОРБИТАЛЬНОЕ ЛОГО DEVX + СЕЛЕКТОР РЕПОЗИТОРИЯ + CI + PUSH/PULL
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                // Фирменное орбитальное лого DEVX (44x44) в едином стиле
                Item {
                    id: devxLogoEmblem
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    scale: logoMouse.pressed ? 0.90 : (logoMouse.containsMouse ? 1.05 : 1.0)
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutBack } }

                    readonly property real arcRatio: Math.max(0.08, Math.min(1.0, root.todayCommits / 8.0))

                    // Мягкий внешний контур состояния
                    Rectangle {
                        anchors.centerIn: parent
                        width: 44
                        height: 44
                        radius: 22
                        color: Qt.alpha(root.logoAccent, (root.hasCritAlert || root.hasWarnState) ? 0.14 : 0.04)
                        border.width: 1
                        border.color: root.logoAccent
                        opacity: (root.hasCritAlert || root.hasWarnState) ? 0.65 : 0.24
                        scale: (root.hasCritAlert || root.hasWarnState) ? 1.04 : 0.95
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }
                        Behavior on opacity { NumberAnimation { duration: 220 } }
                        Behavior on border.color { ColorAnimation { duration: root.animSmooth } }
                    }

                    // Внешняя орбита с 6 маркерами
                    Item {
                        anchors.fill: parent
                        RotationAnimator on rotation {
                            running: root.expanded
                            from: 0; to: 360
                            duration: root.isPushing ? 2400 : (root.hasWarnState || root.hasCritAlert ? 8500 : 18000)
                            loops: Animation.Infinite
                        }

                        Repeater {
                            model: 6
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 60
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 1.5
                                    width: (logoMouse.containsMouse || root.hasWarnState || root.hasCritAlert) ? 3.2 : 2.0
                                    height: 1.5
                                    radius: 0.75
                                    color: (logoMouse.containsMouse || root.hasWarnState || root.hasCritAlert) ? root.logoAccent : Theme.matrixOff
                                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                                    Behavior on color { ColorAnimation { duration: root.animFast } }
                                }
                            }
                        }
                    }

                    // Внутренняя встречная орбита
                    Item {
                        anchors.fill: parent
                        anchors.margins: 4
                        RotationAnimator on rotation {
                            running: root.expanded
                            from: 360; to: 0
                            duration: root.isPushing ? 1900 : (root.hasWarnState || root.hasCritAlert ? 6200 : 13000)
                            loops: Animation.Infinite
                        }

                        Repeater {
                            model: 4
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 90 + 45
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    width: 1.5
                                    height: 1.5
                                    radius: 0.75
                                    color: Theme.textSecondary
                                    opacity: 0.65
                                }
                            }
                        }
                    }

                    // Векторная дуга дневной активности коммитов
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        antialiasing: true

                        ShapePath {
                            strokeWidth: 2.0
                            strokeColor: Theme.matrixOff
                            fillColor: "transparent"
                            PathAngleArc { centerX: 22; centerY: 22; radiusX: 17; radiusY: 17; startAngle: -90; sweepAngle: 360 }
                        }

                        ShapePath {
                            strokeWidth: 2.0
                            strokeColor: root.logoAccent
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            PathAngleArc {
                                centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                                startAngle: -90; sweepAngle: Math.max(16, parent.parent.arcRatio * 360)
                            }
                        }
                    }

                    // Центральная капсула с векторной эмблемой Git Branch Graph
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        anchors.centerIn: parent
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: (logoMouse.containsMouse || root.hasWarnState || root.hasCritAlert) ? root.logoAccent : Theme.borderDefault
                        Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

                        Canvas {
                            id: devxLogoCanvas
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            antialiasing: true
                            rotation: root.logoSpinAngle

                            readonly property color accentCol: root.logoAccent
                            readonly property bool hasDirty: root.dirtyFilesCount > 0

                            onAccentColChanged: if (root.expanded) requestPaint()
                            onHasDirtyChanged: if (root.expanded) requestPaint()
                            onVisibleChanged: if (visible) requestPaint()

                            onPaint: {
                                let ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);

                                let mainX = 6.2;
                                let branchX = 12.2;
                                let topY = 4.2;
                                let botY = 13.8;
                                let midY = 9.2;

                                // Основной ствол ветки (main)
                                ctx.strokeStyle = accentCol;
                                ctx.lineWidth = 1.4;
                                ctx.lineCap = "round";
                                ctx.beginPath();
                                ctx.moveTo(mainX, topY);
                                ctx.lineTo(mainX, botY);
                                ctx.stroke();

                                // Ответвление feature-ветки
                                ctx.strokeStyle = Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.72);
                                ctx.lineWidth = 1.25;
                                ctx.beginPath();
                                ctx.moveTo(mainX, botY - 1.5);
                                ctx.bezierCurveTo(mainX, midY + 1.2, branchX, midY + 1.8, branchX, topY + 1.5);
                                ctx.stroke();

                                // Три узла коммитов
                                let nodes = [
                                    { x: mainX, y: topY },
                                    { x: mainX, y: botY },
                                    { x: branchX, y: topY + 1.5 }
                                ];

                                for (let i = 0; i < nodes.length; i++) {
                                    let n = nodes[i];
                                    ctx.fillStyle = Theme.bgElevated;
                                    ctx.beginPath();
                                    ctx.arc(n.x, n.y, 2.1, 0, Math.PI * 2);
                                    ctx.fill();

                                    ctx.fillStyle = (i === 2 && hasDirty) ? Theme.textPrimary : accentCol;
                                    ctx.beginPath();
                                    ctx.arc(n.x, n.y, 1.35, 0, Math.PI * 2);
                                    ctx.fill();
                                }
                            }
                        }
                    }

                    WheelHandler {
                        onWheel: (event) => root.cycleRepo(event.angleDelta.y > 0 ? -1 : 1)
                    }

                    MouseArea {
                        id: logoMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                root.cycleRepo(1);
                            } else {
                                root.logoSpinAngle += 360;
                                root.triggerLocalPoll(true);
                                root.triggerCiPoll();
                            }
                        }
                    }
                }

                // Селектор репозитория и ветки
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    radius: 8
                    color: repoHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.08) : Theme.bgElevated
                    border.width: 1
                    border.color: root.dirtyFilesCount > 0 ? "#F59E0B" : (repoHover.hovered ? Theme.accentPrimary : Theme.borderDefault)
                    scale: repoMa.pressed ? 0.97 : 1.0
                    clip: true

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    RowLayout {
                        id: repoInfoRow
                        anchors.fill: parent
                        anchors.leftMargin: 8; anchors.rightMargin: 8
                        spacing: root.gridGap

                        property real slideX: 0
                        property real textAlpha: 1.0
                        opacity: textAlpha
                        transform: Translate { x: repoInfoRow.slideX }

                        Connections {
                            target: root
                            function onActiveRepoIdxChanged() {
                                repoSwitchAnim.restart();
                            }
                        }

                        ParallelAnimation {
                            id: repoSwitchAnim
                            NumberAnimation { target: repoInfoRow; property: "slideX"; from: root._repoSlideDir * 10; to: 0; duration: 220; easing.type: Easing.OutQuint }
                            NumberAnimation { target: repoInfoRow; property: "textAlpha"; from: 0.2; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                spacing: 5
                                Text {
                                    text: "󰉋 " + root.currentRepoName
                                    font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                                    color: Theme.accentPrimary
                                }
                                Text {
                                    text: "󰘬 " + root.gitBranch
                                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                    color: Theme.textPrimary
                                }
                                Text {
                                    visible: root.dirtyFilesCount > 0 || root.aheadCount > 0 || root.behindCount > 0
                                    text: (root.dirtyFilesCount > 0 ? ("*" + root.dirtyFilesCount) : "")
                                          + (root.aheadCount > 0 ? (" ↑" + root.aheadCount) : "")
                                          + (root.behindCount > 0 ? (" ↓" + root.behindCount) : "")
                                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                    color: "#F59E0B"
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: root.lastGitError !== "" ? ("ERR: " + root.lastGitError) : root.lastCommitMsg
                                font.family: Theme.fontMono; font.pixelSize: 7
                                color: root.lastGitError !== "" ? "#FCA5A5" : Theme.textSecondary
                                Behavior on color { ColorAnimation { duration: root.animFast } }
                            }
                        }

                        Rectangle {
                            visible: opacity > 0.01
                            opacity: root.ciStatus !== "none" ? 1.0 : 0.0
                            height: 16; width: ciTxt.implicitWidth + 8; radius: 4
                            property color ciCol: root.ciStatus === "success" ? "#22C55E" : (root.ciStatus === "failure" ? "#F43F5E" : "#F59E0B")
                            color: Qt.alpha(ciCol, 0.2)
                            border.width: 1; border.color: ciCol

                            Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: root.animSmooth } }
                            Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

                            Text {
                                id: ciTxt
                                anchors.centerIn: parent
                                text: root.ciStatus === "success" ? "CI OK" : (root.ciStatus === "failure" ? "CI FAIL" : "CI RUN")
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: parent.ciCol
                                Behavior on color { ColorAnimation { duration: root.animSmooth } }
                            }
                        }
                    }

                    WheelHandler {
                        onWheel: (event) => root.cycleRepo(event.angleDelta.y > 0 ? -1 : 1)
                    }
                    HoverHandler { id: repoHover }
                    MouseArea {
                        id: repoMa
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                root.cycleRepo(1);
                            } else if (mouse.modifiers & Qt.ShiftModifier) {
                                root.openRepoOnGithub(root.currentRepoPath);
                            } else {
                                root.openRepoTerminal(root.currentRepoPath);
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 42
                    radius: 8
                    color: ghHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated
                    border.width: 1
                    border.color: ghHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                    scale: ghMa.pressed ? 0.92 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰊤"
                        font.family: Theme.fontMono; font.pixelSize: 14
                        color: ghHover.hovered ? Theme.accentPrimary : Theme.textPrimary
                        scale: ghHover.hovered ? 1.1 : 1.0
                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutBack } }
                    }

                    HoverHandler { id: ghHover }
                    MouseArea { id: ghMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openRepoOnGithub(root.currentRepoPath) }
                }

                // ЛКМ: Commit & Push | ПКМ: Git Pull --rebase
                Rectangle {
                    Layout.preferredWidth: 64
                    Layout.preferredHeight: 42
                    radius: 8
                    color: root.isPushing ? Theme.bgElevated : Theme.accentPrimary
                    border.width: 1
                    border.color: (!root.isPushing && syncHover.hovered) ? "#FFFFFF" : Theme.accentPrimary
                    opacity: (!root.isPushing && syncHover.hovered) ? 0.92 : 1.0
                    scale: syncMa.pressed ? 0.93 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on opacity { NumberAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: root.isPushing ? "SYNC..." : (root.behindCount > 0 && root.dirtyFilesCount === 0 && root.aheadCount === 0 ? "󰓦 PULL" : "󰓦 PUSH")
                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                        color: root.isPushing ? Theme.accentPrimary : Theme.bgBase
                        Behavior on color { ColorAnimation { duration: root.animFast } }
                    }

                    HoverHandler { id: syncHover }
                    MouseArea {
                        id: syncMa
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) root.pullRebaseRepo();
                            else root.syncCommitAndPush();
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 2: ДНЕВНОЙ ПРОГРЕСС КОДА (COMMITS / +LINES / -LINES) + QS LOG
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: "TODAY: " + root.todayCommits + " COMMITS"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 6
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Row {
                        anchors.centerIn: parent
                        spacing: root.gridGap
                        Text { text: "+" + root.todayAddedLines; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#22C55E" }
                        Text { text: "-" + root.todayDeletedLines; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#F43F5E" }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 76; Layout.preferredHeight: 20; radius: 6
                    color: root.qsErrorCount > 0
                           ? Qt.alpha("#F43F5E", qsHover.hovered ? 0.30 : 0.22)
                           : (qsHover.hovered ? Qt.alpha("#4ADE80", 0.12) : Theme.bgElevated)
                    border.width: 1
                    border.color: root.qsErrorCount > 0 ? "#F43F5E" : (qsHover.hovered ? "#4ADE80" : Theme.borderDefault)
                    scale: qsMa.pressed ? 0.93 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: root.qsErrorCount > 0 ? ("󰀦 QS:" + root.qsErrorCount) : "󰄬 QS OK"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.qsErrorCount > 0 ? "#FCA5A5" : "#4ADE80"
                        Behavior on color { ColorAnimation { duration: root.animFast } }
                    }

                    HoverHandler { id: qsHover }
                    MouseArea { id: qsMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openQsLog() }
                }
            }

            // =================================================================
            // РЯД 3: БЫСТРЫЕ DEV-ГЕНЕРАТОРЫ (UUID, KEY, EPOCH, SSH, PORTS)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: [
                        { lbl: "UUID",    act: () => root.genUuidCopy() },
                        { lbl: "PASS24",  act: () => root.genSecretCopy() },
                        { lbl: "EPOCH",   act: () => root.genTimestampCopy() },
                        { lbl: "SSH PUB", act: () => root.copySshPubKey() }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 20
                        radius: 5
                        color: genHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated
                        border.width: 1
                        border.color: genHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                        scale: genMa.pressed ? 0.92 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.lbl
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                            color: genHover.hovered ? Theme.accentPrimary : Theme.textPrimary
                            Behavior on color { ColorAnimation { duration: root.animFast } }
                        }

                        HoverHandler { id: genHover }
                        MouseArea { id: genMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modelData.act() }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 60; Layout.preferredHeight: 20; radius: 5
                    readonly property bool isOpen: root.activeDrawer === "ports"
                    color: isOpen ? Theme.accentPrimary : (portsHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
                    border.width: 1
                    border.color: (isOpen || activeDevPortsModel.count > 0 || portsHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
                    scale: portsMa.pressed ? 0.92 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: "PORTS:" + activeDevPortsModel.count
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: parent.isOpen ? Theme.bgBase : (activeDevPortsModel.count > 0 ? Theme.accentPrimary : Theme.textSecondary)
                        Behavior on color { ColorAnimation { duration: root.animFast } }
                    }

                    HoverHandler { id: portsHover }
                    MouseArea {
                        id: portsMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "ports" ? "" : "ports")
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНОЙ БЛОК: СПИСОК АКТИВНЫХ ЛОКАЛЬНЫХ ПОРТОВ (ЛКМ -> БРАУЗЕР, ПКМ -> KILL)
            // =================================================================
            Rectangle {
                id: portsDrawer
                Layout.fillWidth: true
                Layout.preferredHeight: root.activeDrawer === "ports" ? 38 : 0
                visible: opacity > 0.01
                opacity: root.activeDrawer === "ports" ? 1.0 : 0.0
                radius: 8
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary
                clip: true

                Behavior on Layout.preferredHeight { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: root.gridGap
                    opacity: root.activeDrawer === "ports" ? 1.0 : 0.0
                    transform: Translate {
                        y: root.activeDrawer === "ports" ? 0 : -4
                        Behavior on y { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }
                    }
                    Behavior on opacity { NumberAnimation { duration: root.animFast } }

                    Text {
                        text: "LISTEN:"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.accentPrimary
                    }

                    Text {
                        visible: activeDevPortsModel.count === 0
                        text: "NO DEV SERVERS ON 3000 / 5173 / 8000 / 8080"
                        font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textSecondary
                    }

                    Repeater {
                        model: activeDevPortsModel
                        delegate: Rectangle {
                            height: 24; width: portLbl.implicitWidth + 12; radius: 6
                            color: portHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.16) : Theme.bgCard
                            border.width: 1; border.color: Theme.accentPrimary
                            scale: portMa.pressed ? 0.92 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                            Text {
                                id: portLbl
                                anchors.centerIn: parent
                                text: ":" + model.portStr
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textPrimary
                            }

                            HoverHandler { id: portHover }
                            MouseArea {
                                id: portMa
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (mouse) => {
                                    if (mouse.button === Qt.RightButton) root.killDevPort(model.portStr);
                                    else Quickshell.execDetached(["xdg-open", "http://localhost:" + model.portStr]);
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }
        }
    }
}