import QtQuick
import QtQuick.Layouts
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

    // --- Динамическая высота: 118 базовый -> 170 с панелью утилит / портов ---
    property string activeDrawer: "" // "", "tools", "ports"
    readonly property real expandedHeight: activeDrawer !== "" ? 170 : 118

    // --- Динамический список репозиториев ---
    property var repoList: [
        Quickshell.env("HOME") + "/.config/quickshell",
        Quickshell.env("HOME") + "/glyph-phone"
    ]
    property int activeRepoIdx: 0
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
    property var activeDevPorts: []

    function onMiddleAction(modifiers) {
        if ((modifiers || 0) & Qt.ShiftModifier) {
            openRepoOnGithub(currentRepoPath);
        } else {
            openRepoTerminal(currentRepoPath);
        }
    }

    function cycleRepo(dir) {
        if (repoList.length <= 1) return;
        activeRepoIdx = (activeRepoIdx + dir + repoList.length) % repoList.length;
        lastGitError = "";
        if (!localDevProc.running) localDevProc.running = true;
        if (!ghCiProc.running) ghCiProc.running = true;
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
        gitPushProc.repoPath = root.currentRepoPath;
        gitPushProc.running = true;
    }

    function genUuidCopy() {
        Quickshell.execDetached(["sh", "-c", "python3 -c 'import uuid; print(uuid.uuid4(), end=\"\")' | wl-copy"]);
        root.requestBurst("󰆏", "UUID COPIED", "#22C55E", 2500, "");
    }

    function genSecretCopy() {
        Quickshell.execDetached(["sh", "-c", "python3 -c 'import secrets, string; a=string.ascii_letters+string.digits; print(\"\".join(secrets.choice(a) for _ in range(24)), end=\"\")' | wl-copy"]);
        root.requestBurst("󰌆", "KEY 24C COPIED", "#A855F7", 2500, "");
    }

    function genTimestampCopy() {
        Quickshell.execDetached(["sh", "-c", "date +%s | tr -d '\\n' | wl-copy"]);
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
        Quickshell.execDetached(["sh", "-c", "kitty -e sh -c 'qs log; read -n 1' || foot sh -c 'qs log; read -n 1'"]);
    }

    // =========================================================================
    // 1. БЫСТРЫЙ ЛОКАЛЬНЫЙ ОПРОС (6 СЕК): GIT STATUS, ДНЕВНОЙ DIFF ПО ВСЕМ REPO, QS LOG, ПОРТЫ
    // =========================================================================
    Process {
        id: localDevProc
        property string activePath: root.currentRepoPath
        property var allPaths: root.repoList
        command: ["python3", "-c",
            "import sys, os, json, subprocess\n" +
            "active_repo = sys.argv[1]\n" +
            "repos = sys.argv[2:]\n" +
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
            "# Автопоиск репозиториев в $HOME если список короткий + переданный repoList\n" +
            "scan_repos = []\n" +
            "seen_real = set()\n" +
            "for r in repos:\n" +
            "    if os.path.isdir(os.path.join(r, '.git')):\n" +
            "        rp = os.path.realpath(r)\n" +
            "        if rp not in seen_real:\n" +
            "            seen_real.add(rp)\n" +
            "            scan_repos.append(r)\n" +
            "today_c, add_l, del_l = 0, 0, 0\n" +
            "for r in scan_repos:\n" +
            "    c_out = run(['git', 'rev-list', '--count', '--since=midnight', 'HEAD'], r)\n" +
            "    if c_out.isdigit(): today_c += int(c_out)\n" +
            "    st_out = run(['git', 'log', '--since=midnight', '--numstat', '--pretty=tformat:'], r)\n" +
            "    for ln in st_out.splitlines():\n" +
            "        parts = ln.split('\\t')\n" +
            "        if len(parts) >= 2 and parts[0].isdigit() and parts[1].isdigit():\n" +
            "            add_l += int(parts[0])\n" +
            "            del_l += int(parts[1])\n" +
            "# Проверка логов Quickshell\n" +
            "qs_err = 0\n" +
            "qlog = run(['qs', 'log', '--no-follow'])\n" +
            "if qlog:\n" +
            "    for ln in qlog.splitlines()[-60:]:\n" +
            "        low = ln.lower()\n" +
            "        if 'error' in low or 'qrc:' in low or 'typeerror' in low or 'referenceerror' in low:\n" +
            "            qs_err += 1\n" +
            "# Активные локальные dev-порты\n" +
            "ports = []\n" +
            "ss_out = run(['ss', '-tln'])\n" +
            "watch = {'3000', '3001', '4200', '5173', '5432', '6379', '8000', '8080', '8888'}\n" +
            "for ln in ss_out.splitlines():\n" +
            "    for w in watch:\n" +
            "        if f':{w} ' in ln and w not in ports:\n" +
            "            ports.append(w)\n" +
            "print(json.dumps({\n" +
            "    'branch': branch, 'dirty': dirty, 'ahead': ahead, 'behind': behind, 'msg': last_msg,\n" +
            "    'todayC': today_c, 'addL': add_l, 'delL': del_l, 'qsErr': qs_err, 'ports': sorted(ports)\n" +
            "}))\n"
        ].concat([localDevProc.activePath], localDevProc.allPaths)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    root.gitBranch = d.branch || "main";
                    root.dirtyFilesCount = d.dirty || 0;
                    root.aheadCount = d.ahead || 0;
                    root.behindCount = d.behind || 0;
                    root.lastCommitMsg = d.msg || "";
                    root.todayCommits = d.todayC || 0;
                    root.todayAddedLines = d.addL || 0;
                    root.todayDeletedLines = d.delL || 0;
                    root.qsErrorCount = d.qsErr || 0;
                    root.activeDevPorts = d.ports || [];
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // 2. ИЗОЛИРОВАННЫЙ СЕТЕВОЙ ОПРОС GITHUB ACTIONS (45 СЕК, НЕ БЛОКИРУЕТ GIT)
    // =========================================================================
    Process {
        id: ghCiProc
        property string repoPath: root.currentRepoPath
        command: ["sh", "-c",
            "DIR=\"$1\"; " +
            "command -v gh >/dev/null && [ -d \"$DIR/.git\" ] || { echo 'none|'; exit 0; }; " +
            "cd \"$DIR\" || exit 0; " +
            "gh run list --limit 1 --json status,conclusion,workflowName 2>/dev/null | " +
            "python3 -c 'import sys, json; d=json.load(sys.stdin); r=d[0] if d else {}; st=r.get(\"conclusion\") or r.get(\"status\") or \"none\"; print(st.lower()+\"|\"+r.get(\"workflowName\",\"\"))' 2>/dev/null || echo 'none|'",
            "sh", ghCiProc.repoPath
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = text.trim().split("|");
                root.ciStatus = (p[0] || "none").trim();
                root.ciWorkflowName = (p[1] || "").trim();
            }
        }
    }

    // =========================================================================
    // 3. СИНХРОНИЗАЦИЯ И PUSH С ПРОВЕРКОЙ РЕАЛЬНОГО КОДА ВЫХОДА
    // =========================================================================
    Process {
        id: gitPushProc
        property string repoPath: ""
        command: ["sh", "-c",
            "DIR=\"$1\"; cd \"$DIR\" || exit 1; " +
            "if [ -n \"$(git status --porcelain)\" ]; then " +
            "  git add -A && git commit -m 'chore: quick sync' >/dev/null 2>&1 || exit 2; " +
            "fi; " +
            "OUT=$(git push 2>&1); CODE=$?; " +
            "printf \"%d|%s\\n\" \"$CODE\" \"$OUT\"",
            "sh", gitPushProc.repoPath
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.isPushing = false;
                let idx = text.indexOf("|");
                let code = idx !== -1 ? parseInt(text.slice(0, idx), 10) : 1;
                let msg = idx !== -1 ? text.slice(idx + 1).trim() : text.trim();

                if (code === 0) {
                    root.lastGitError = "";
                    root.requestBurst("󰊢", "PUSHED OK", "#22C55E", 3000, "");
                    if (!localDevProc.running) localDevProc.running = true;
                    if (!ghCiProc.running) ghCiProc.running = true;
                } else {
                    root.lastGitError = msg.split("\n").slice(-1)[0] || "git push error";
                    root.requestBurst("󰅙", "PUSH FAILED", "#F43F5E", 4000, "");
                }
            }
        }
    }

    Timer {
        interval: 6000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!localDevProc.running) {
                localDevProc.activePath = root.currentRepoPath;
                localDevProc.allPaths = root.repoList;
                localDevProc.running = true;
            }
        }
    }

    Timer {
        interval: 45000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!ghCiProc.running) {
                ghCiProc.repoPath = root.currentRepoPath;
                ghCiProc.running = true;
            }
        }
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (ВЕТКА + DIRTY + ДНЕВНЫЕ КОММИТЫ + ИНДИКАТОР QS / CI)
    // =========================================================================
    property Component compactView: Row {
        spacing: 6

        // Точка ошибки QML или упавшего GitHub Action
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.qsErrorCount > 0 || root.ciStatus === "failure"
            width: 6
            height: 6
            radius: 3
            color: "#F43F5E"
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.currentRepoName + ":" + root.gitBranch + (root.dirtyFilesCount > 0 ? (" *" + root.dirtyFilesCount) : "")
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.dirtyFilesCount > 0 ? "#F59E0B" : Theme.textPrimary
        }

        // Бейдж коммитов за сегодня
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 14
            width: cmpTodayTxt.implicitWidth + 6
            radius: 4
            color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.2)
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
    // РАСКРЫТЫЙ ВИД (РЕПОЗИТОРИИ + СТАТИСТИКА КОДА + PUSH + ГЕНЕРАТОРЫ + ПОРТЫ)
    // =========================================================================
    property Component expandedView: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 5

            // =================================================================
            // РЯД 1: СЕЛЕКТОР РЕПОЗИТОРИЯ + ВЕТКА + CI СТАТУС + SYNC & PUSH
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                // Карточка активного репозитория (скролл -> смена репо, клик -> терминал, Shift+клик -> GitHub)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: root.dirtyFilesCount > 0 ? "#F59E0B" : Theme.borderDefault

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8; anchors.rightMargin: 8
                        spacing: 6

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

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
                                    visible: root.dirtyFilesCount > 0 || root.aheadCount > 0
                                    text: (root.dirtyFilesCount > 0 ? ("*" + root.dirtyFilesCount) : "") + (root.aheadCount > 0 ? (" ↑" + root.aheadCount) : "")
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
                            }
                        }

                        // Бейдж GitHub Actions CI
                        Rectangle {
                            visible: root.ciStatus !== "none"
                            height: 16; width: ciTxt.implicitWidth + 8; radius: 4
                            property color ciCol: root.ciStatus === "success" ? "#22C55E" : (root.ciStatus === "failure" ? "#F43F5E" : "#F59E0B")
                            color: Qt.rgba(ciCol.r, ciCol.g, ciCol.b, 0.2)
                            border.width: 1; border.color: ciCol

                            Text {
                                id: ciTxt
                                anchors.centerIn: parent
                                text: root.ciStatus === "success" ? "CI OK" : (root.ciStatus === "failure" ? "CI FAIL" : "CI RUN")
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: parent.ciCol
                            }
                        }
                    }

                    WheelHandler {
                        onWheel: (event) => root.cycleRepo(event.angleDelta.y > 0 ? -1 : 1)
                    }
                    MouseArea {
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

                // Кнопка GitHub Web
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 34
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text { anchors.centerIn: parent; text: "󰊤"; font.family: Theme.fontMono; font.pixelSize: 14; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openRepoOnGithub(root.currentRepoPath) }
                }

                // Кнопка Sync & Push
                Rectangle {
                    Layout.preferredWidth: 64
                    Layout.preferredHeight: 34
                    radius: 8
                    color: root.isPushing ? Theme.bgElevated : Theme.accentPrimary
                    border.width: 1
                    border.color: Theme.accentPrimary

                    Text {
                        anchors.centerIn: parent
                        text: root.isPushing ? "PUSH..." : "󰓦 PUSH"
                        font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                        color: root.isPushing ? Theme.accentPrimary : Theme.bgBase
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.syncCommitAndPush() }
                }
            }

            // =================================================================
            // РЯД 2: ДНЕВНОЙ ПРОГРЕСС КОДА (COMMITS / +LINES / -LINES) + QS LOG
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: "TODAY: " + root.todayCommits + " COMMITS"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: "+" + root.todayAddedLines; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#22C55E" }
                        Text { text: "-" + root.todayDeletedLines; font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#F43F5E" }
                    }
                }

                // Индикатор ошибок Quickshell (клик открывает лог)
                Rectangle {
                    Layout.preferredWidth: 74; Layout.preferredHeight: 20; radius: 5
                    color: root.qsErrorCount > 0 ? Qt.rgba(0.96, 0.25, 0.37, 0.22) : Theme.bgElevated
                    border.width: 1
                    border.color: root.qsErrorCount > 0 ? "#F43F5E" : Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: root.qsErrorCount > 0 ? ("󰀦 QS:" + root.qsErrorCount) : "󰄬 QS OK"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.qsErrorCount > 0 ? "#FCA5A5" : "#4ADE80"
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openQsLog() }
                }
            }

            // =================================================================
            // РЯД 3: БЫСТРЫЕ DEV-ГЕНЕРАТОРЫ (UUID, KEY, EPOCH, SSH, PORTS)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 19; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "UUID"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.genUuidCopy() }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 19; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "PASS24"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.genSecretCopy() }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 19; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "EPOCH"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.genTimestampCopy() }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 19; radius: 5
                    color: Theme.bgElevated; border.width: 1; border.color: Theme.borderDefault
                    Text { anchors.centerIn: parent; text: "SSH PUB"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.copySshPubKey() }
                }

                // Кнопка просмотра открытых Dev-портов
                Rectangle {
                    Layout.preferredWidth: 58; Layout.preferredHeight: 19; radius: 5
                    color: root.activeDrawer === "ports" ? Theme.accentPrimary : Theme.bgElevated
                    border.width: 1
                    border.color: root.activeDevPorts.length > 0 ? Theme.accentPrimary : Theme.borderDefault
                    Text {
                        anchors.centerIn: parent
                        text: "PORTS:" + root.activeDevPorts.length
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.activeDrawer === "ports" ? Theme.bgBase : (root.activeDevPorts.length > 0 ? Theme.accentPrimary : Theme.textSecondary)
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeDrawer = (root.activeDrawer === "ports" ? "" : "ports")
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНОЙ БЛОК: СПИСОК АКТИВНЫХ ЛОКАЛЬНЫХ ПОРТОВ (КЛИК -> БРАУЗЕР)
            // =================================================================
            Rectangle {
                visible: root.activeDrawer === "ports"
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 6

                    Text {
                        text: "LISTEN:"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.accentPrimary
                    }

                    Text {
                        visible: root.activeDevPorts.length === 0
                        text: "NO DEV SERVERS ON 3000 / 5173 / 8000 / 8080"
                        font.family: Theme.fontMono; font.pixelSize: 8; color: Theme.textSecondary
                    }

                    Repeater {
                        model: root.activeDevPorts
                        delegate: Rectangle {
                            height: 22; width: portLbl.implicitWidth + 10; radius: 5
                            color: Theme.bgCard; border.width: 1; border.color: Theme.accentPrimary
                            Text {
                                id: portLbl
                                anchors.centerIn: parent
                                text: ":" + modelData
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["xdg-open", "http://localhost:" + modelData])
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }
        }
    }
}