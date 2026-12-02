import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "devx"
    property string icon: "󰨞"
    property string label: "DEVX"
    property bool expanded: false
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Динамическая высота: 122 компактный -> 166 при просмотре лога ошибок QML ---
    property bool showQmlErrDrawer: false
    readonly property real expandedHeight: showQmlErrDrawer ? 166 : 122

    // --- 1. Список репозиториев (автопоиск существующих директорий при старте) ---
    property var repoList: [
        { name: "QUICKSHELL", path: "$HOME/.config/quickshell" }
    ]
    property int activeRepoIdx: 0
    readonly property string activeRepoName: (repoList.length > 0 && activeRepoIdx < repoList.length)
                                             ? repoList[activeRepoIdx].name : "DEVX-DESK"
    readonly property string activeRepoPath: (repoList.length > 0 && activeRepoIdx < repoList.length)
                                             ? repoList[activeRepoIdx].path : "$HOME/.config/quickshell"

    // --- 2. Состояние Git активного репозитория ---
    property string gitBranch: "main"
    property int gitDirtyCount: 0
    property int gitAheadCount: 0
    property bool hasMergeConflict: false
    property string lastCommitInfo: "No commits yet"
    readonly property bool repoDirty: gitDirtyCount > 0 || SystemState.gitDirty

    // --- 3. GitHub Actions (CI), дневной стрик и счётчик строк за сегодня ---
    property string ciStatus: "none" // "success", "failure", "in_progress", "none"
    property int ghCommitsToday: 0
    property int locAddedToday: 0
    property int locDeletedToday: 0
    readonly property bool streakWarning: {
        let h = new Date().getHours();
        return h >= 21 && ghCommitsToday === 0;
    }

    // --- 4. Лог ошибок Quickshell (qs log) ---
    property bool hasQmlError: false
    property string qmlErrorSummary: ""
    property string qmlErrorTrace: ""

    // --- 5. Генератор ключей (UUID v4 / NanoID / Password) ---
    readonly property var keyModes: ["UUID", "NANOID", "PASS"]
    property int keyModeIdx: 0

    // --- 6. Deep Work Timer (время в IDE / терминале за сегодня) ---
    property int deepWorkSeconds: 0
    property bool isCodingActive: false
    property string activeWindowClass: ""

    function fmtDeepWork(sec) {
        let h = Math.floor(sec / 3600);
        let m = Math.floor((sec % 3600) / 60);
        return h + "h " + (m < 10 ? "0" : "") + m + "m";
    }

    function onMiddleAction(modifiers) {
        if (modifiers && (modifiers & Qt.ShiftModifier)) {
            openRepoOnGithub();
        } else {
            SystemState.toggleWallpaperPicker();
        }
    }

    // --- Действия ---
    function cycleRepo() {
        if (repoList.length <= 1) return;
        activeRepoIdx = (activeRepoIdx + 1) % repoList.length;
        gitPollProc.running = true;
    }

    function openRepoOnGithub() {
        Quickshell.execDetached(["sh", "-c", "cd \"" + activeRepoPath + "\" 2>/dev/null && gh repo view --web || true"]);
        root.requestBurst("󰊤", "OPENING GITHUB", Theme.accentPrimary, 2500, "");
    }

    function syncCommitAndPush() {
        Quickshell.execDetached(["sh", "-c",
            "cd \"" + activeRepoPath + "\" 2>/dev/null && " +
            "git add -A && " +
            "git commit -m \"chore(sync): $(date '+%Y-%m-%d %H:%M')\" && " +
            "git push"
        ]);
        root.requestBurst("󰓦", "SYNCED & PUSHED", "#22C55E", 3200, "");
        syncRefreshTimer.restart();
    }

    Timer {
        id: syncRefreshTimer
        interval: 2200
        onTriggered: gitPollProc.running = true
    }

    function generateSecretToken() {
        let mode = keyModes[keyModeIdx];
        Quickshell.execDetached(["python3", "-c",
            "import sys, uuid, secrets, string, subprocess\n" +
            "m = sys.argv[1]\n" +
            "if m == 'UUID': val = str(uuid.uuid4())\n" +
            "elif m == 'NANOID':\n" +
            "    alpha = string.ascii_letters + string.digits + '_-'\n" +
            "    val = ''.join(secrets.choice(alpha) for _ in range(21))\n" +
            "else:\n" +
            "    alpha = string.ascii_letters + string.digits + '!@#$%^&*_-'\n" +
            "    val = ''.join(secrets.choice(alpha) for _ in range(24))\n" +
            "subprocess.run(['wl-copy'], input=val.encode())\n",
            mode
        ]);
        root.requestBurst("󰌆", mode + " COPIED", "#22C55E", 2500, "");
    }

    function randomWallpaperAndPalette() {
        Quickshell.execDetached(["sh", "-c",
            "WALL=$(find \"$HOME/Pictures\" \"$HOME/Wallpapers\" \"$HOME/.local/share/wallpapers\" -type f \\( -iname '*.jpg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | shuf -n 1); " +
            "if [ -n \"$WALL\" ]; then " +
            "  command -v swww >/dev/null && swww img \"$WALL\" --transition-type grow --transition-duration 1 || true; " +
            "  command -v matugen >/dev/null && matugen image \"$WALL\" || (command -v wal >/dev/null && wal -i \"$WALL\" -n || true); " +
            "fi"
        ]);
        root.requestBurst("󰸉", "WALL + PALETTE", "#A855F7", 3000, "");
    }

    function copyQmlTraceback() {
        Quickshell.execDetached(["sh", "-c", "qs log 2>/dev/null | tail -n 35 | wl-copy"]);
        root.requestBurst("󰆏", "TRACE COPIED", "#22C55E", 2500, "");
    }

    // =========================================================================
    // 1. АВТОПОИСК ТВОИХ ЛОКАЛЬНЫХ РЕПОЗИТОРИЕВ ПРИ ЗАПУСКЕ
    // =========================================================================
    Process {
        id: discoverReposProc
        running: true
        command: ["sh", "-c",
            "for d in \"$HOME/.config/quickshell\" \"$HOME/dotfiles\" \"$HOME/.dotfiles\" \"$HOME/glyph-phone\" \"$HOME/projects/glyph-phone\" \"$HOME/zmk-config\" \"$HOME/projects/zmk-config\" \"$HOME/uni-labs\" \"$HOME/projects/uni-labs\"; do " +
            "  if [ -d \"$d/.git\" ]; then " +
            "    NAME=$(basename \"$d\" | tr '[:lower:]' '[:upper:]'); " +
            "    echo \"$NAME|$d\"; " +
            "  fi; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n").filter(s => s.length > 0);
                if (lines.length > 0) {
                    let list = [];
                    for (let i = 0; i < lines.length; i++) {
                        let p = lines[i].split("|");
                        if (p.length >= 2) list.push({ name: p[0], path: p[1] });
                    }
                    if (list.length > 0) root.repoList = list;
                }
            }
        }
    }

    // =========================================================================
    // 2. GIT СТАТУС, ПОСЛЕДНИЙ КОММИТ, КОНФЛИКТЫ, CI, ДНЕВНОЙ СТРИК И LOC
    // =========================================================================
    Process {
        id: gitPollProc
        command: ["sh", "-c",
            "REPO=\"" + root.activeRepoPath + "\"; " +
            "BRANCH='no-git'; DIRTY=0; AHEAD=0; MERGE=0; LAST='Clean'; CI='none'; " +
            "if [ -d \"$REPO/.git\" ]; then " +
            "  cd \"$REPO\"; " +
            "  BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo main); " +
            "  DIRTY=$(git status --porcelain 2>/dev/null | wc -l); " +
            "  AHEAD=$(git rev-list --count @{u}..HEAD 2>/dev/null || echo 0); " +
            "  [ -f .git/MERGE_HEAD ] || [ -d .git/rebase-merge ] || [ -d .git/rebase-apply ] && MERGE=1; " +
            "  LAST=$(git log -1 --pretty=format:'%h: %s' 2>/dev/null | head -c 52); " +
            "  if command -v gh >/dev/null 2>&1; then " +
            "    CI=$(gh run list -L 1 --json conclusion,status -q '.[0] | if .status != \"completed\" then \"in_progress\" else (.conclusion // \"none\") end' 2>/dev/null || echo none); " +
            "  fi; " +
            "fi; " +
            // Подсчёт коммитов и строк кода (+ / -) за сегодня по локальным проектам
            "TODAY_C=0; ADD_L=0; DEL_L=0; " +
            "AUTHOR=$(git config user.email 2>/dev/null || echo ''); " +
            "for r in \"$HOME/.config/quickshell\" \"$HOME/dotfiles\" \"$HOME/glyph-phone\" \"$HOME/projects/glyph-phone\" \"$HOME/zmk-config\" \"$HOME/projects/zmk-config\"; do " +
            "  if [ -d \"$r/.git\" ]; then " +
            "    C_N=$(git -C \"$r\" log --since='00:00:00' ${AUTHOR:+--author=\"$AUTHOR\"} --oneline 2>/dev/null | wc -l); " +
            "    TODAY_C=$((TODAY_C + C_N)); " +
            "    STAT=$(git -C \"$r\" log --since='00:00:00' --numstat --pretty='' 2>/dev/null | awk '{a+=$1; d+=$2} END {print a+0 \"|\" d+0}'); " +
            "    A_PART=$(echo \"$STAT\" | cut -d'|' -f1); D_PART=$(echo \"$STAT\" | cut -d'|' -f2); " +
            "    ADD_L=$((ADD_L + A_PART)); DEL_L=$((DEL_L + D_PART)); " +
            "  fi; " +
            "done; " +
            // Проверка ошибок Quickshell (qs log)
            "QERR=0; QSUM=''; " +
            "if command -v qs >/dev/null 2>&1; then " +
            "  ERR_LINE=$(qs log 2>/dev/null | grep -E 'ReferenceError|TypeError|SyntaxError|Invalid property assignment|unavailable' | tail -n 1); " +
            "  if [ -n \"$ERR_LINE\" ]; then QERR=1; QSUM=$(echo \"$ERR_LINE\" | head -c 64); fi; " +
            "fi; " +
            "printf \"%s|%s|%s|%s|%s\\n%s\\n%s|%s|%s\\n%s|%s\\n\" " +
            "\"$BRANCH\" \"$DIRTY\" \"$AHEAD\" \"$MERGE\" \"${CI:-none}\" " +
            "\"${LAST:-No commits}\" " +
            "\"$TODAY_C\" \"$ADD_L\" \"$DEL_L\" " +
            "\"$QERR\" \"$QSUM\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 4) return;

                let g0 = lines[0].split("|");
                root.gitBranch = g0[0] || "main";
                root.gitDirtyCount = parseInt(g0[1], 10) || 0;
                root.gitAheadCount = parseInt(g0[2], 10) || 0;
                root.hasMergeConflict = (g0[3] === "1");
                root.ciStatus = (g0[4] || "none").trim();

                root.lastCommitInfo = lines[1] || "Working tree clean";

                let st = lines[2].split("|");
                root.ghCommitsToday = parseInt(st[0], 10) || 0;
                root.locAddedToday = parseInt(st[1], 10) || 0;
                root.locDeletedToday = parseInt(st[2], 10) || 0;

                let qe = lines[3].split("|");
                root.hasQmlError = (qe[0] === "1");
                root.qmlErrorSummary = qe[1] || "";
            }
        }
    }

    // =========================================================================
    // 3. DEEP WORK TIMER (HYPRLAND ACTIVE WINDOW -> АВТО-ПАУЗА В БРАУЗЕРЕ)
    // =========================================================================
    Process {
        id: deepWorkProc
        command: ["sh", "-c",
            "TODAY=$(date +%Y-%m-%d); " +
            "F=\"$HOME/.cache/devx_deepwork_$TODAY\"; " +
            "SEC=$(cat \"$F\" 2>/dev/null || echo 0); " +
            "WIN=$(hyprctl activewindow -j 2>/dev/null | grep -oE '\"class\":\\s*\"[^\"]+\"' | head -n1 | cut -d'\"' -f4 | tr '[:upper:]' '[:lower:]'); " +
            "ACTIVE=0; " +
            "case \"$WIN\" in *code*|*zed*|*nvim*|*vim*|*kitty*|*foot*|*alacritty*|*wezterm*|*jetbrains*|*clion*|*pycharm*|*idea*) " +
            "  ACTIVE=1; SEC=$((SEC + 5)); echo \"$SEC\" > \"$F\";; " +
            "esac; " +
            "printf \"%s|%s|%s\" \"$SEC\" \"$ACTIVE\" \"${WIN:-idle}\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = text.trim().split("|");
                if (p.length >= 3) {
                    root.deepWorkSeconds = parseInt(p[0], 10) || 0;
                    root.isCodingActive = (p[1] === "1");
                    root.activeWindowClass = p[2] || "";
                }
            }
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!deepWorkProc.running) deepWorkProc.running = true;
        }
    }

    Timer {
        interval: 8000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!gitPollProc.running) gitPollProc.running = true;
        }
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (ВЕТКА + СЧЁТЧИК ИЗМЕНЕНИЙ + MERGE/QML АЛЕРТЫ + СТРИК)
    // =========================================================================
    property Component compactView: Row {
        spacing: 6

        // Предупреждение о конфликте слияния или ошибке QML
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.hasMergeConflict || root.hasQmlError
            height: 14
            width: errBadgeTxt.implicitWidth + 6
            radius: 4
            color: "#F43F5E"
            Text {
                id: errBadgeTxt
                anchors.centerIn: parent
                text: root.hasMergeConflict ? "MERGE !" : "QML ERR"
                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                color: "#FFFFFF"
            }
        }

        // Ветка + Dirty + Ahead (например: main *3 ↑1)
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: {
                let base = root.gitBranch;
                if (root.gitDirtyCount > 0) base += " *" + root.gitDirtyCount;
                if (root.gitAheadCount > 0) base += " ↑" + root.gitAheadCount;
                if (root.gitDirtyCount === 0 && root.gitAheadCount === 0) base += " ✓";
                return base;
            }
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.gitDirtyCount > 0 ? "#F59E0B" : Theme.textPrimary
        }

        // Индикатор CI (GitHub Actions)
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.ciStatus !== "none"
            text: root.ciStatus === "success" ? "✓" : (root.ciStatus === "failure" ? "✕" : "󰑐")
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.ciStatus === "success" ? "#22C55E" : (root.ciStatus === "failure" ? "#F43F5E" : "#38BDF8")
        }

        // Предупреждение о дневном стрике после 21:00 или индикатор Deep Work
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.streakWarning || SystemState.micActive
            text: SystemState.micActive ? "󰍬 MIC" : "󰊤 0 COMMITS!"
            font.family: Theme.fontMono
            font.pixelSize: 8
            font.bold: true
            color: "#F43F5E"
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (REPO SWITCHER, SYNC, GH STREAK, LOC, DEEP WORK, KEYS, WALLS)
    // =========================================================================
    property Component expandedView: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 5

            // =================================================================
            // РЯД 1: ПЕРЕКЛЮЧАТЕЛЬ РЕПО + СТАТУС / ПОСЛЕДНИЙ КОММИТ + SYNC + RELOAD
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                // Левый блок: клик переключает репозиторий, наведение показывает последний коммит
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    RowLayout {
                        spacing: 5

                        // Кнопка-заголовок переключения проекта
                        Rectangle {
                            height: 16
                            width: repoTitleRow.implicitWidth + 8
                            radius: 4
                            color: Theme.bgElevated
                            border.width: 1
                            border.color: Theme.accentPrimary

                            Row {
                                id: repoTitleRow
                                anchors.centerIn: parent
                                spacing: 3
                                Text {
                                    text: "󰉋 " + root.activeRepoName + " (" + root.gitBranch + ")"
                                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                    color: Theme.accentPrimary
                                }
                                Text {
                                    visible: root.repoList.length > 1
                                    text: "▾"
                                    font.pixelSize: 8
                                    color: Theme.textSecondary
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (mouse) => {
                                    if (mouse.button === Qt.RightButton) root.openRepoOnGithub();
                                    else root.cycleRepo();
                                }
                            }
                        }

                        // Индикатор CI (GitHub Actions)
                        Rectangle {
                            visible: root.ciStatus !== "none"
                            height: 16
                            width: ciTxt.implicitWidth + 8
                            radius: 4
                            color: root.ciStatus === "success" ? Qt.rgba(0.13, 0.77, 0.37, 0.2)
                                   : (root.ciStatus === "failure" ? Qt.rgba(0.96, 0.25, 0.37, 0.22) : Theme.bgElevated)
                            border.width: 1
                            border.color: root.ciStatus === "success" ? "#22C55E" : (root.ciStatus === "failure" ? "#F43F5E" : "#38BDF8")
                            Text {
                                id: ciTxt
                                anchors.centerIn: parent
                                text: root.ciStatus === "success" ? "CI ✓" : (root.ciStatus === "failure" ? "CI ✕" : "CI ⋯")
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: root.ciStatus === "success" ? "#4ADE80" : (root.ciStatus === "failure" ? "#FCA5A5" : "#38BDF8")
                            }
                        }

                        // Красный бейдж конфликта слияния MERGE !
                        Rectangle {
                            visible: root.hasMergeConflict
                            height: 16; width: 46; radius: 4
                            color: "#F43F5E"
                            Text { anchors.centerIn: parent; text: "MERGE !"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: "#FFFFFF" }
                        }
                    }

                    // Строка статуса: при наведении показывает хэш и текст последнего коммита
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: statusHover.hovered
                              ? ("󰜘 " + root.lastCommitInfo)
                              : (root.repoDirty
                                 ? ("*" + root.gitDirtyCount + " modified · ↑" + root.gitAheadCount + " unpushed")
                                 : ("Clean tree · " + root.lastCommitInfo))
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        color: root.repoDirty ? "#F59E0B" : Theme.textSecondary
                        HoverHandler { id: statusHover }
                    }
                }

                // Акцентная кнопка SYNC (появляется, если есть незакоммиченные изменения)
                Rectangle {
                    visible: root.repoDirty
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 50
                    radius: 8
                    color: Theme.accentPrimary
                    scale: syncMa.pressed ? 0.92 : 1.0
                    Behavior on scale { SpringAnimation { spring: 6.5; damping: 0.55 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰓦 SYNC"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: Theme.bgBase
                    }
                    MouseArea {
                        id: syncMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.syncCommitAndPush()
                    }
                }

                // Кнопка WALLS (ЛКМ: пикер обоев, ПКМ: случайные обои + авто-палитра matugen/pywal)
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 52
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault
                    scale: wallsMa.pressed ? 0.92 : 1.0
                    Behavior on scale { SpringAnimation { spring: 6.5; damping: 0.55 } }

                    Text {
                        anchors.centerIn: parent
                        text: "WALLS"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: Theme.accentPrimary
                    }
                    MouseArea {
                        id: wallsMa
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                root.randomWallpaperAndPalette();
                            } else {
                                root.requestCollapse();
                                SystemState.toggleWallpaperPicker();
                            }
                        }
                    }
                }

                // Кнопка RELOAD Quickshell
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 52
                    radius: 8
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault
                    scale: relMa.pressed ? 0.92 : 1.0
                    Behavior on scale { SpringAnimation { spring: 6.5; damping: 0.55 } }

                    Text {
                        anchors.centerIn: parent
                        text: "RELOAD"
                        font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                        color: Theme.textPrimary
                    }
                    MouseArea {
                        id: relMa
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.runQuickAction("reload")
                    }
                }
            }

            // =================================================================
            // РЯД 2: GH STREAK + LOC (+420/-115) + DEEP WORK + KEYGEN + QML ERR
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                // 1. Трекер дневного GitHub-стрика
                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: ghTxt.implicitWidth + 8
                    radius: 5
                    color: root.streakWarning ? Qt.rgba(0.96, 0.25, 0.37, 0.22) : Theme.bgElevated
                    border.width: 1
                    border.color: root.streakWarning ? "#F43F5E" : (root.ghCommitsToday > 0 ? "#22C55E" : Theme.borderDefault)

                    Text {
                        id: ghTxt
                        anchors.centerIn: parent
                        text: "󰊤 GH: " + root.ghCommitsToday + " today"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.streakWarning ? "#FCA5A5" : (root.ghCommitsToday > 0 ? "#4ADE80" : Theme.textSecondary)
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openRepoOnGithub() }
                }

                // 2. Счётчик написанных/удалённых строк кода за сегодня (+420 / -115)
                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: locRow.implicitWidth + 8
                    radius: 5
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderDefault

                    Row {
                        id: locRow
                        anchors.centerIn: parent
                        spacing: 3
                        Text { text: "+" + root.locAddedToday; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: "#4ADE80" }
                        Text { text: "/" + "-" + root.locDeletedToday; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: "#F87171" }
                    }
                }

                // 3. Трекер чистого кодинга (Deep Work Timer)
                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: dwTxt.implicitWidth + 8
                    radius: 5
                    color: root.isCodingActive ? Qt.rgba(0.22, 0.74, 0.97, 0.16) : Theme.bgElevated
                    border.width: 1
                    border.color: root.isCodingActive ? "#38BDF8" : Theme.borderDefault

                    Text {
                        id: dwTxt
                        anchors.centerIn: parent
                        text: (root.isCodingActive ? "󰔟 " : "󰏤 ") + root.fmtDeepWork(root.deepWorkSeconds)
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: root.isCodingActive ? "#38BDF8" : Theme.textSecondary
                    }
                }

                Item { Layout.fillWidth: true }

                // 4. Бейдж ошибок QML (если после правки конфига вылетела ошибка)
                Rectangle {
                    visible: root.hasQmlError
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: qmlErrBtn.implicitWidth + 8
                    radius: 5
                    color: "#F43F5E"
                    Text {
                        id: qmlErrBtn
                        anchors.centerIn: parent
                        text: "󰅚 QML ERR"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: "#FFFFFF"
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) root.copyQmlTraceback();
                            else root.showQmlErrDrawer = !root.showQmlErrDrawer;
                        }
                    }
                }

                // 5. Генератор UUID v4 / NanoID / паролей (ЛКМ: скопировать, ПКМ: сменить тип)
                Rectangle {
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: keyTxt.implicitWidth + 8
                    radius: 5
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.accentPrimary

                    Text {
                        id: keyTxt
                        anchors.centerIn: parent
                        text: "󰌆 " + root.keyModes[root.keyModeIdx]
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                        color: Theme.accentPrimary
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                root.keyModeIdx = (root.keyModeIdx + 1) % root.keyModes.length;
                            } else {
                                root.generateSecretToken();
                            }
                        }
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНОЙ ЯЩИК: ТРЕЙСБЕК ОШИБОК QUICKSHELL + КОПИРОВАНИЕ В БУФЕР
            // =================================================================
            Rectangle {
                visible: root.showQmlErrDrawer
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 7
                color: Qt.rgba(0.96, 0.25, 0.37, 0.14)
                border.width: 1
                border.color: "#F43F5E"

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.WordWrap
                        text: root.qmlErrorSummary !== "" ? root.qmlErrorSummary : "No recent QML errors in qs log"
                        font.family: Theme.fontMono; font.pixelSize: 8
                        color: "#FCA5A5"
                    }

                    Rectangle {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: 68
                        radius: 5
                        color: "#F43F5E"
                        Text {
                            anchors.centerIn: parent
                            text: "COPY LOG"
                            font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.copyQmlTraceback()
                        }
                    }
                }
            }
        }
    }
}