import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../theme"
import "../../../services"
import ".."

Item {
    id: root
    property alias activeDevPortsModel: activeDevPortsModel
    property string filterId: "devx"
    property string icon: "󰊢"
    property string label: "DEVX"
    property bool expanded: false
    property bool isCurrentTab: false
    property bool isCompactTab: false
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    readonly property bool isTabVisible: root.expanded && root.isCurrentTab

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: Theme.uiDur(150)
    readonly property int animSmooth: Theme.uiDur(280)

    // --- Dynamic height: 128 base -> 172 ports drawer / 178 OTA patch drawer ---
    property string activeDrawer: "" // "", "ports", "update"
    readonly property real expandedHeight: activeDrawer === "update" ? 178 : (activeDrawer !== "" ? 172 : 128)

    onExpandedChanged: {
        if (!expanded && activeDrawer !== "") {
            activeDrawer = "";
        }
        if (expanded) {
            triggerLocalPoll(false);
        }
    }

    onIsCurrentTabChanged: {
        if (isCurrentTab) {
            triggerLocalPoll(false);
            checkRiceUpdates(false);
        }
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

    // --- Статус GitHub Actions CI (изолированный сетевой запрос) ---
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
    property double _lastUpdateCheckMs: 0

    // --- Orbital logo alert & accent state ---
    readonly property bool hasCritAlert: root.qsErrorCount > 0 || root.ciStatus === "failure" || root.lastGitError !== "" || root.riceUpdateStatus === "error"
    readonly property bool hasWarnState: root.dirtyFilesCount > 0 || root.isPushing || root.ciStatus === "in_progress" || root.riceUpdatesCount > 0 || root.riceUpdateStatus === "updating"
    readonly property color logoAccent: root.hasCritAlert
                                      ? "#F43F5E"
                                      : (root.hasWarnState ? "#F59E0B" : Theme.uiAccent)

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
            "REAL=$(readlink -f \"$1\" 2>/dev/null || echo \"$1\"); " +
            "TOP=$(git -C \"$REAL\" rev-parse --show-toplevel 2>/dev/null || echo \"$REAL\"); " +
            "URL=$(git -C \"$TOP\" remote get-url origin 2>/dev/null); " +
            "if [ -n \"$URL\" ]; then " +
            "  HTTPS=$(printf '%s' \"$URL\" | sed -E 's#^git@([^:]+):#https://\\1/#; s#\\.git$##'); " +
            "  xdg-open \"$HTTPS\"; " +
            "else xdg-open 'https://github.com/ToxicStyle-DevXplorer/DevX-Desk'; fi",
            "sh", repoPath
        ]);
        root.requestBurst("󰊤", "OPEN GITHUB", Theme.uiAccent, 2500, "");
    }

    function checkRiceUpdates(manual) {
        if (riceCheckProc.running || riceApplyProc.running) return;
        const nowMs = Date.now();
        // Auto-check at most once every 10 minutes; manual click always checks immediately
        if (!manual && (nowMs - _lastUpdateCheckMs) < 600000) return;
        _lastUpdateCheckMs = nowMs;
        riceUpdateStatus = "checking";
        riceUpdateError = "";
        riceCheckProc.manualTrigger = !!manual;
        riceCheckProc.running = true;
    }

    function applyRiceUpdate() {
        if (riceApplyProc.running || riceCheckProc.running) return;
        riceUpdateStatus = "updating";
        riceUpdateError = "";
        riceApplyProc.running = true;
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

    function genSecretCopy() {
        Quickshell.execDetached(["sh", "-c", "LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24 | wl-copy"]);
        root.requestBurst("󰌆", "KEY 24C COPIED", "#A855F7", 2500, "");
    }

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
            "def git_root(p):\n" +
            "    rp = os.path.realpath(p)\n" +
            "    if not os.path.isdir(rp): return ''\n" +
            "    return run(['git', 'rev-parse', '--show-toplevel'], rp)\n" +
            "branch, dirty, ahead, behind, last_msg = 'no-git', 0, 0, 0, 'not a git repository'\n" +
            "aroot = git_root(active_repo)\n" +
            "if aroot:\n" +
            "    branch = run(['git', 'rev-parse', '--abbrev-ref', 'HEAD'], aroot) or 'HEAD'\n" +
            "    porc = run(['git', 'status', '--porcelain'], aroot)\n" +
            "    dirty = len([l for l in porc.splitlines() if l.strip()])\n" +
            "    ab = run(['git', 'rev-list', '--left-right', '--count', 'HEAD...@{upstream}'], aroot).split()\n" +
            "    if len(ab) == 2:\n" +
            "        ahead, behind = int(ab[0]), int(ab[1])\n" +
            "    last_msg = run(['git', 'log', '-1', '--pretty=%s'], aroot) or 'no commits'\n" +
            "out = {'branch': branch, 'dirty': dirty, 'ahead': ahead, 'behind': behind, 'msg': last_msg, 'heavy': heavy}\n" +
            "if heavy:\n" +
            "    scan_repos, seen_real = [], set()\n" +
            "    for r in repos:\n" +
            "        gr = git_root(r)\n" +
            "        if gr and gr not in seen_real:\n" +
            "            seen_real.add(gr)\n" +
            "            scan_repos.append(gr)\n" +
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
            "REAL=$(readlink -f \"$1\" 2>/dev/null || echo \"$1\"); " +
            "DIR=$(git -C \"$REAL\" rev-parse --show-toplevel 2>/dev/null || echo \"\"); " +
            "command -v gh >/dev/null && [ -n \"$DIR\" ] || { echo 'none|'; exit 0; }; " +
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
            "REAL=$(readlink -f \"$1\" 2>/dev/null || echo \"$1\"); MODE=\"$2\"; " +
            "DIR=$(git -C \"$REAL\" rev-parse --show-toplevel 2>/dev/null || echo \"$REAL\"); " +
            "cd \"$DIR\" || exit 1; " +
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

    // =========================================================================
    // 4. DEVX-DESK OTA GITHUB PATCH CHECKER & OPT-IN UPDATER
    // Works on any laptop that installed DevX-Desk (symlinked or ~/DevX-Desk)
    // =========================================================================
    Process {
        id: riceCheckProc
        property bool manualTrigger: false
        command: ["python3", "-c",
            "import os, json, subprocess, urllib.request\n" +
            "HOME = os.path.expanduser('~')\n" +
            "def run(cmd, cwd=None, timeout=12):\n" +
            "    p = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=timeout)\n" +
            "    return p.returncode, p.stdout.strip(), p.stderr.strip()\n" +
            "def find_repo():\n" +
            "    cands = [os.path.realpath(os.path.join(HOME, '.config', 'quickshell')), os.path.join(HOME, 'DevX-Desk'), os.path.join(HOME, 'Projects', 'DevX-Desk')]\n" +
            "    for c in cands:\n" +
            "        if os.path.isdir(c):\n" +
            "            rc, top, _ = run(['git', 'rev-parse', '--show-toplevel'], c)\n" +
            "            if rc == 0 and top: return top\n" +
            "    return ''\n" +
            "repo = find_repo()\n" +
            "if repo:\n" +
            "    rc, br, _ = run(['git', 'rev-parse', '--abbrev-ref', 'HEAD'], repo)\n" +
            "    br = br if (rc == 0 and br and br != 'HEAD') else 'main'\n" +
            "    frc, _, ferr = run(['git', 'fetch', '--quiet', 'origin', br], repo, timeout=18)\n" +
            "    if frc != 0:\n" +
            "        print(json.dumps({'ok': False, 'err': ferr.splitlines()[-1] if ferr else 'git fetch failed'}))\n" +
            "    else:\n" +
            "        _, lsha, _ = run(['git', 'rev-parse', '--short=7', 'HEAD'], repo)\n" +
            "        _, rsha, _ = run(['git', 'rev-parse', '--short=7', f'origin/{br}'], repo)\n" +
            "        _, cnt_s, _ = run(['git', 'rev-list', '--count', f'HEAD..origin/{br}'], repo)\n" +
            "        _, msg, _ = run(['git', 'log', '-1', '--pretty=%s', f'origin/{br}'], repo)\n" +
            "        cnt = int(cnt_s) if cnt_s.isdigit() else 0\n" +
            "        print(json.dumps({'ok': True, 'behind': cnt, 'local': lsha, 'remote': rsha, 'msg': msg, 'repo': repo}))\n" +
            "else:\n" +
            "    try:\n" +
            "        req = urllib.request.Request('https://api.github.com/repos/ToxicStyle-DevXplorer/DevX-Desk/commits/main', headers={'User-Agent': 'DevX-Desk-OTA/1.0'})\n" +
            "        with urllib.request.urlopen(req, timeout=8) as resp:\n" +
            "            j = json.loads(resp.read().decode('utf-8'))\n" +
            "            rsha = (j.get('sha') or '')[:7]\n" +
            "            msg = ((j.get('commit') or {}).get('message') or '').splitlines()[0]\n" +
            "            print(json.dumps({'ok': True, 'behind': 1, 'local': 'copy', 'remote': rsha, 'msg': msg, 'repo': ''}))\n" +
            "    except Exception as e:\n" +
            "        print(json.dumps({'ok': False, 'err': str(e)[:80]}))\n"
        ]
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
                                root.requestBurst("󰚰", "PATCH +" + root.riceUpdatesCount + " READY", "#F59E0B", 3200, "");
                            } else {
                                root.requestBurst("󰄬", "RICE UP TO DATE", "#22C55E", 2400, "");
                            }
                        }
                    } else {
                        root.riceUpdateStatus = "error";
                        root.riceUpdateError = d.err || "GitHub unreachable";
                        if (riceCheckProc.manualTrigger) {
                            root.requestBurst("󰅙", "CHECK FAILED", "#F43F5E", 3200, "");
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
        command: ["sh", "-c",
            "set -u\n" +
            "REPO_URL=\"$1\"\n" +
            "QS_DIR=\"$HOME/.config/quickshell\"\n" +
            "QS_REAL=$(readlink -f \"$QS_DIR\" 2>/dev/null || echo \"$QS_DIR\")\n" +
            "REPO=$(git -C \"$QS_REAL\" rev-parse --show-toplevel 2>/dev/null || true)\n" +
            "if [ -z \"$REPO\" ]; then\n" +
            "  for C in \"$HOME/DevX-Desk\" \"$HOME/Projects/DevX-Desk\"; do\n" +
            "    if [ -d \"$C/.git\" ]; then REPO=\"$C\"; break; fi\n" +
            "  done\n" +
            "fi\n" +
            "if [ -z \"$REPO\" ]; then\n" +
            "  REPO=\"$HOME/DevX-Desk\"\n" +
            "  OUT=$(git clone --depth 50 \"$REPO_URL\" \"$REPO\" 2>&1) || { printf '1|%s\\n' \"$OUT\"; exit 0; }\n" +
            "fi\n" +
            "# Preserve personal user JSON state before pulling patch\n" +
            "PRES=\"/tmp/devx-ota-preserve-$$\"\n" +
            "mkdir -p \"$PRES\"\n" +
            "for F in devx-ui.json music_state.json filemanager_state.json island.json widgets.json screenshot.json devx-power.json devx-dropshelf.json reminders.json screentime.json github_user.txt; do\n" +
            "  [ -f \"$QS_DIR/$F\" ] && cp -f \"$QS_DIR/$F\" \"$PRES/$F\" 2>/dev/null || true\n" +
            "done\n" +
            "cd \"$REPO\" || { rm -rf \"$PRES\"; printf '1|Cannot enter repo\\n'; exit 0; }\n" +
            "BR=$(git rev-parse --abbrev-ref HEAD 2>/dev/null); [ -z \"$BR\" ] || [ \"$BR\" = \"HEAD\" ] && BR=main\n" +
            "OUT=$(git fetch origin \"$BR\" 2>&1) || { rm -rf \"$PRES\"; printf '1|%s\\n' \"$OUT\"; exit 0; }\n" +
            "CNT=$(git rev-list --count \"HEAD..origin/$BR\" 2>/dev/null || echo 0)\n" +
            "if [ -n \"$(git status --porcelain)\" ]; then\n" +
            "  git stash push -u -m \"devx-ota-$(date +%Y%m%d_%H%M%S)\" >/dev/null 2>&1 || true\n" +
            "fi\n" +
            "OUT=$(git merge --ff-only \"origin/$BR\" 2>&1) || OUT=$(git pull --rebase origin \"$BR\" 2>&1) || { rm -rf \"$PRES\"; printf '1|%s\\n' \"$OUT\"; exit 0; }\n" +
            "# If ~/.config/quickshell is not symlinked into REPO, sync via install.sh --no-deps\n" +
            "case \"$QS_REAL\" in \"$REPO\"/*) ;; *) [ -x \"$REPO/install.sh\" ] && bash \"$REPO/install.sh\" --no-deps >/dev/null 2>&1 || true ;; esac\n" +
            "# Restore personal user configs\n" +
            "for F in \"$PRES\"/*; do [ -f \"$F\" ] && cp -f \"$F\" \"$QS_DIR/$(basename \"$F\")\" 2>/dev/null || true; done\n" +
            "rm -rf \"$PRES\"\n" +
            "SHA=$(git rev-parse --short=7 HEAD 2>/dev/null || echo '')\n" +
            "MSG=$(git log -1 --pretty=%s 2>/dev/null || echo 'Updated')\n" +
            "hyprctl reload >/dev/null 2>&1 || true\n" +
            "printf '0|%s|%s|%s\\n' \"$CNT\" \"$SHA\" \"$MSG\"\n",
            "sh", root.riceGithubUrl
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                const parts = raw.split("|");
                const code = parseInt(parts[0] || "1", 10);
                if (code === 0) {
                    const appliedCnt = parseInt(parts[1] || "0", 10) || 0;
                    root.riceLocalSha = parts[2] || root.riceRemoteSha;
                    root.riceRemoteSha = root.riceLocalSha;
                    root.riceLatestPatchMsg = parts.slice(3).join("|") || "Patched successfully";
                    root.riceUpdatesCount = 0;
                    root.riceUpdateError = "";
                    root.riceUpdateStatus = "updated";
                    root.requestBurst("󰚰", appliedCnt > 0 ? ("PATCHED +" + appliedCnt + " OK") : "ALREADY LATEST", "#22C55E", 3800, "");
                    root.triggerLocalPoll(true);
                } else {
                    root.riceUpdateStatus = "error";
                    root.riceUpdateError = (parts.slice(1).join("|") || "Update failed").split("\n").slice(-1)[0];
                    root.requestBurst("󰅙", "PATCH FAILED", "#F43F5E", 4200, "");
                }
            }
        }
    }

    // Адаптивный таймер: 8с при активной вкладке, 60с в свёрнутом фоне
    Timer {
        interval: root.isTabVisible ? 8000 : 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.triggerLocalPoll(false)
    }

    // GitHub Actions CI: опрашиваем только когда вкладка DevX видна
    Timer {
        interval: 45000
        running: root.isTabVisible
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
                running: cmpAlertDot.hasAlert && root.isCompactTab
                loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 750; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 750; easing.type: Easing.InOutSine }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.currentRepoName + ":" + root.gitBranch + (root.dirtyFilesCount > 0 ? (" *" + root.dirtyFilesCount) : "")
            font.family: Theme.uiFontMono
            font.pixelSize: 10
            font.bold: true
            color: root.dirtyFilesCount > 0 ? "#F59E0B" : Theme.uiText
            Behavior on color { ColorAnimation { duration: root.animFast } }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 14
            width: cmpTodayTxt.implicitWidth + 6
            radius: Theme.uiRad(4)
            color: Qt.alpha(Theme.uiAccent, 0.2)
            border.width: 1
            border.color: Theme.uiAccent

            Text {
                id: cmpTodayTxt
                anchors.centerIn: parent
                text: root.todayCommits + "c"
                font.family: Theme.uiFontMono
                font.pixelSize: 7
                font.bold: true
                color: Theme.uiAccent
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
            DevxTopRow {
                devxRoot: root
            }

            // =================================================================
            // РЯД 2: ДНЕВНОЙ ПРОГРЕСС КОДА (COMMITS / +LINES / -LINES) + QS LOG
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: Theme.uiRad(6)
                    color: Theme.uiCard; border.width: 1; border.color: Theme.uiBorder
                    Text {
                        anchors.centerIn: parent
                        text: "TODAY: " + root.todayCommits + " COMMITS"
                        font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true; color: Theme.uiText
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 20; radius: Theme.uiRad(6)
                    color: Theme.uiCard; border.width: 1; border.color: Theme.uiBorder
                    Row {
                        anchors.centerIn: parent
                        spacing: root.gridGap
                        Text { text: "+" + root.todayAddedLines; font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true; color: "#22C55E" }
                        Text { text: "-" + root.todayDeletedLines; font.family: Theme.uiFontMono; font.pixelSize: 8; font.bold: true; color: "#F43F5E" }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 76; Layout.preferredHeight: 20; radius: Theme.uiRad(6)
                    color: root.qsErrorCount > 0
                           ? Qt.alpha("#F43F5E", qsHover.hovered ? 0.30 : 0.22)
                           : (qsHover.hovered ? Qt.alpha("#4ADE80", 0.12) : Theme.uiCard)
                    border.width: 1
                    border.color: root.qsErrorCount > 0 ? "#F43F5E" : (qsHover.hovered ? "#4ADE80" : Theme.uiBorder)
                    scale: qsMa.pressed ? 0.93 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: root.qsErrorCount > 0 ? ("󰀦 QS:" + root.qsErrorCount) : "󰄬 QS OK"
                        font.family: Theme.uiFontMono; font.pixelSize: 7; font.bold: true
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
            DevxGeneratorsRow {
                devxRoot: root
            }

            // =================================================================
            // DRAWERS: ACTIVE LOCAL PORTS & OPT-IN GITHUB OTA PATCHES
            // =================================================================
            DevxPortsDrawer {
                devxRoot: root
            }

            DevxUpdateDrawer_UI {
                devxRoot: root
            }
        }
    }
}
