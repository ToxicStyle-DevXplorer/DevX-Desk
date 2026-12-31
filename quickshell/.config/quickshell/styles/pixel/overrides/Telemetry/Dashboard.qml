pragma ComponentBehavior: Bound
// =========================================================================
// [Core] CAVERN BESTIARY — Pixel OS Override for Telemetry / Dashboard
// Matches user's HTML/screenshot: underground cavern scene with live monster
// actors, 4 hardware HUD bars, filterable Bestiary Ledger, Target Encounter
// inspector & real POSIX process control via C++20 telemetry_helper.
// 0% CPU when closed (daemon & all timers stopped on !isOpen).
// =========================================================================
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../../../services"

PanelWindow {
    id: dashWindow

    readonly property bool isOpen: SystemState.dashboardOpen
    property bool fanBoostActive: false // required by shell.qml dashLoader.hasBackgroundJob

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string telemetryHelper: homeDir + "/.config/quickshell/scripts/telemetry_helper"

    readonly property string fontPixel: pickPixelFont()
    readonly property string fontMono: "JetBrainsMono Nerd Font"

    function pickPixelFont(): string {
        const installed = Qt.fontFamilies();
        if (installed.indexOf("Silkscreen") !== -1) return "Silkscreen";
        if (installed.indexOf("Pixelify Sans") !== -1) return "Pixelify Sans";
        return "JetBrainsMono Nerd Font";
    }

    // --- Live Hardware Telemetry State ---
    readonly property int cpuUsageSafe: Math.max(0, Math.min(100, Math.round(SystemState.cpuUsage || 0)))
    readonly property int cpuTempSafe: Math.round(SystemState.cpuTemp || 0)
    readonly property real ramUsedGbSafe: Math.max(0, Number(SystemState.ramUsedGb) || 0)
    readonly property real ramTotalGbSafe: Math.max(1, Number(SystemState.ramTotalGb) || 1)
    readonly property int ramPercentSafe: Math.max(0, Math.min(100, Math.round(SystemState.ramPercent || 0)))

    property string cpuModelShort: "CPU"
    property int cpuCores: 1
    property string cpuFreqGhz: "--"
    property int gpuBusyPct: -1
    property int igpuTemp: -1
    property real vramUsedGb: 0.0
    property real vramTotalGb: 2.0
    property string gpuPowerWatts: "--"
    property string zramUsed: "0G"
    property string diskReadRate: "0.0M/s"
    property string netRxRate: "0K/s"
    property string netTxRate: "0K/s"
    property real netRxKbs: 0.0
    property string kernelShort: "CITADEL-OS"
    property string loadAvgText: "--"
    property string uptimeText: "--"
    property string powerProfileName: "balanced"
    readonly property string powerProfileShort: powerProfileName === "performance" ? "PERF"
                                              : (powerProfileName === "power-saver" ? "SAVE" : "BAL")
    readonly property int ioBarPct: Math.min(100, Math.max(4, Math.round(netRxKbs / 80.0)))

    // --- Cavern Bestiary State ---
    property bool scanPaused: false
    property int totalProcsCount: 0
    property var creatures: []
    property int selectedPid: -1
    property string rankFilter: "ALL"
    property string searchQuery: ""
    property var inspectData: null
    property bool slayArmed: false
    property string statusToast: ""
    property bool statusToastErr: false

    readonly property var filteredCreatures: {
        const list = creatures || [];
        const rk = rankFilter;
        const q = String(searchQuery || "").trim().toLowerCase();
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const c = list[i];
            if (rk !== "ALL" && c.rank !== rk) continue;
            if (q !== "") {
                if (c.monster.toLowerCase().indexOf(q) === -1 &&
                    c.name.toLowerCase().indexOf(q) === -1 &&
                    String(c.pid).indexOf(q) === -1) continue;
            }
            out.push(c);
        }
        return out;
    }

    readonly property var selectedCreature: {
        const list = creatures || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].pid === selectedPid) return list[i];
        }
        return null;
    }

    // Deterministic RPG creature classification from real Linux process
    function classifyProcess(p) {
        const nm = String(p.name || "proc");
        const low = nm.toLowerCase();
        const cpu = Number(p.cpu) || 0;
        const ramMb = Number(p.ramMb) || 0;
        const ramPct = Number(p.ramPct) || 0;
        const st = String(p.state || "S");

        const ramText = ramMb >= 1024.0 ? ((ramMb / 1024.0).toFixed(1) + " GB") : (Math.round(ramMb) + " MB");

        let rank = "MOB";
        if (cpu >= 12.0 || ramMb >= 1200.0) rank = "BOSS";
        else if (cpu >= 2.5 || ramMb >= 300.0) rank = "ELITE";

        let sprite = "slime";
        let monster = "STONE SLIME";
        let color = "#5ca354";

        if (low.indexOf("zen") !== -1 || low.indexOf("firefox") !== -1 || low.indexOf("chrom") !== -1 || low.indexOf("web") !== -1 || low.indexOf("godot") !== -1 || low.indexOf("electron") !== -1) {
            sprite = "wyrm"; monster = "EMBER WYRM"; color = "#e86b2c";
        } else if (low.indexOf("gcc") !== -1 || low.indexOf("clang") !== -1 || low.indexOf("cargo") !== -1 || low.indexOf("rustc") !== -1 || low.indexOf("node") !== -1 || low.indexOf("python") !== -1 || low.indexOf("code") !== -1 || low.indexOf("antigravity") !== -1) {
            sprite = "golem"; monster = "IRON GOLEM"; color = "#f0b64d";
        } else if (low.indexOf("hypr") !== -1 || low.indexOf("xwayland") !== -1 || low.indexOf("waybar") !== -1 || low.indexOf("quickshell") !== -1 || low.indexOf("qs") !== -1 || low.indexOf("kitty") !== -1 || low.indexOf("alacritty") !== -1) {
            sprite = "stalker"; monster = "SHADOW STALKER"; color = "#4fa4d8";
        } else if (low.indexOf("pipewire") !== -1 || low.indexOf("wireplumber") !== -1 || low.indexOf("pulse") !== -1 || low.indexOf("mpv") !== -1 || low.indexOf("audio") !== -1 || low.indexOf("ayugram") !== -1 || low.indexOf("telegram") !== -1 || low.indexOf("discord") !== -1) {
            sprite = "bat"; monster = "ECHO BAT"; color = "#9b8fa8";
        } else if (rank === "BOSS") {
            sprite = "wyrm"; monster = "CAVE DRAKE"; color = "#e86b2c";
        } else if (rank === "ELITE") {
            sprite = "golem"; monster = "FORGE SAPPER"; color = "#f0b64d";
        } else if (low.indexOf("systemd") !== -1 || low.indexOf("dbus") !== -1 || low.indexOf("network") !== -1) {
            sprite = "slime"; monster = "STONE SLIME"; color = "#5ca354";
        } else {
            sprite = "stalker"; monster = "CRYSTAL IMP"; color = "#4fa4d8";
        }

        const stateLabel = st === "R" ? "RUN" : (st === "D" ? "DISK" : (st === "Z" ? "ZOMBIE" : (st === "T" || st === "t" ? "STUN" : "SLEEP")));

        return {
            pid: Number(p.pid) || 0,
            name: nm,
            monster: monster,
            sprite: sprite,
            color: color,
            rank: rank,
            cpu: cpu,
            ramMb: ramMb,
            ramPct: ramPct,
            ramText: ramText,
            threads: Number(p.threads) || 1,
            nice: Number(p.nice) || 0,
            state: st,
            stateLabel: stateLabel,
            uptime: String(p.uptime || "--")
        };
    }

    function showToast(msg, isErr) {
        statusToast = msg;
        statusToastErr = Boolean(isErr);
        toastTimer.restart();
    }

    function selectPid(pid) {
        if (selectedPid !== pid) {
            selectedPid = pid;
            slayArmed = false;
            slayConfirmTimer.stop();
            inspectData = null;
        }
    }

    function toggleScanPause() {
        scanPaused = !scanPaused;
        showToast(scanPaused ? "SCAN PAUSED" : "SCAN RESUMED (1.0S)", false);
    }

    property int _actionSeq: 0

    function runAction(args, kind) {
        _actionSeq = _actionSeq + 1;
        actionProc.activeSeq = _actionSeq;
        if (actionProc.running) actionProc.running = false;
        actionProc.actionKind = kind;
        actionProc.command = [telemetryHelper].concat(args);
        actionProc.running = true;
    }

    function inspectSelectedProc() {
        const c = selectedCreature;
        if (!c) return;
        if (inspectData !== null && inspectData.pid === c.pid) {
            inspectData = null;
            return;
        }
        runAction(["proc-inspect", String(c.pid)], "inspect");
    }

    function reniceSelectedProc() {
        const c = selectedCreature;
        if (!c) return;
        const nextNice = Math.min(19, Math.max(0, c.nice + 5));
        runAction(["proc-renice", String(c.pid), String(nextNice)], "renice");
    }

    function toggleStunSelectedProc() {
        const c = selectedCreature;
        if (!c) return;
        const stunned = c.state === "T" || c.state === "t";
        runAction(["proc-signal", String(c.pid), stunned ? "CONT" : "STOP"], stunned ? "cont" : "stop");
    }

    function cyclePowerProfile() {
        const next = powerProfileName === "power-saver" ? "balanced"
                   : (powerProfileName === "balanced" ? "performance" : "power-saver");
        runAction(["set-profile", next], "profile");
    }

    function slaySelectedProc() {
        const c = selectedCreature;
        if (!c) return;
        if (!slayArmed) {
            slayArmed = true;
            slayConfirmTimer.restart();
            return;
        }
        slayArmed = false;
        slayConfirmTimer.stop();
        runAction(["proc-signal", String(c.pid), "TERM"], "slay");
    }

    // --- Window Geometry ---
    readonly property real sw: Math.max(640, width > 0 ? width : (screen ? screen.width : 1920))
    readonly property real sh: Math.max(480, height > 0 ? height : (screen ? screen.height : 1200))
    readonly property real fitScale: Math.max(0.55, Math.min(1.0, (sw - 36) / 1200.0, (sh - 36) / 740.0))

    visible: isOpen || shellWindow.opacity > 0.01
    WlrLayershell.namespace: "devx-dashboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // --- Lifecycle & Native C++20 Daemon (pure declarative running binding) ---
    onIsOpenChanged: {
        if (isOpen) {
            slayArmed = false;
            scanPaused = false;
            statusToast = "";
            if (telemetryDaemon.running) {
                telemetryDaemon.write("reset\nfast\nprocs\nslow\n");
            }
            dashScope.forceActiveFocus();
        } else {
            slayArmed = false;
            slayConfirmTimer.stop();
            toastTimer.stop();
            statusToast = "";
            inspectData = null;
            if (telemetryDaemon.running) {
                telemetryDaemon.write("quit\n");
            }
            if (actionProc.running) actionProc.running = false;
        }
    }

    Component.onDestruction: {
        slayConfirmTimer.stop();
        toastTimer.stop();
        if (actionProc.running) actionProc.running = false;
    }

    Process {
        id: telemetryDaemon
        command: [dashWindow.telemetryHelper, "--daemon"]
        stdinEnabled: true
        running: dashWindow.isOpen
        onRunningChanged: {
            if (running && dashWindow.isOpen) {
                write("fast\nprocs\nslow\n");
            }
        }
        stdout: SplitParser {
            onRead: (line) => {
                const raw = (line || "").trim();
                if (!raw.length) return;
                try {
                    const obj = JSON.parse(raw);
                    if (obj.type === "fast") {
                        if (obj.cpuFreqGhz !== undefined) dashWindow.cpuFreqGhz = String(obj.cpuFreqGhz);
                        if (obj.gpuBusyPct !== undefined) dashWindow.gpuBusyPct = Number(obj.gpuBusyPct);
                        if (obj.igpuTemp !== undefined) dashWindow.igpuTemp = Number(obj.igpuTemp);
                        if (obj.vramUsedGb !== undefined) dashWindow.vramUsedGb = Number(obj.vramUsedGb) || 0;
                        if (obj.vramTotalGb !== undefined) dashWindow.vramTotalGb = Math.max(0.5, Number(obj.vramTotalGb) || 2.0);
                        if (obj.gpuPowerWatts !== undefined) dashWindow.gpuPowerWatts = String(obj.gpuPowerWatts);
                        if (obj.zramUsed !== undefined) dashWindow.zramUsed = String(obj.zramUsed);
                        if (obj.diskReadRate !== undefined) dashWindow.diskReadRate = String(obj.diskReadRate);
                        if (obj.netRxRate !== undefined) dashWindow.netRxRate = String(obj.netRxRate);
                        if (obj.netTxRate !== undefined) dashWindow.netTxRate = String(obj.netTxRate);
                        if (obj.netRxKbs !== undefined) dashWindow.netRxKbs = Math.max(0, Number(obj.netRxKbs) || 0);
                        if (obj.kernelShort !== undefined) dashWindow.kernelShort = String(obj.kernelShort).toUpperCase();
                        if (obj.loadAvgText !== undefined) dashWindow.loadAvgText = String(obj.loadAvgText).split(" ")[0];
                        if (obj.uptimeText !== undefined) dashWindow.uptimeText = String(obj.uptimeText).toUpperCase();
                    } else if (obj.type === "slow") {
                        if (obj.powerProfileName) dashWindow.powerProfileName = String(obj.powerProfileName);
                    } else if (obj.type === "procs") {
                        if (obj.cpuModel) dashWindow.cpuModelShort = String(obj.cpuModel);
                        if (obj.cpuCores) dashWindow.cpuCores = Number(obj.cpuCores) || 1;
                        if (obj.totalProcs !== undefined) dashWindow.totalProcsCount = Number(obj.totalProcs) || 0;
                        if (Array.isArray(obj.procs)) {
                            const mapped = [];
                            for (let i = 0; i < obj.procs.length; i++) {
                                mapped.push(dashWindow.classifyProcess(obj.procs[i]));
                            }
                            dashWindow.creatures = mapped;
                            let foundSel = false;
                            for (let j = 0; j < mapped.length; j++) {
                                if (mapped[j].pid === dashWindow.selectedPid) {
                                    foundSel = true;
                                    break;
                                }
                            }
                            if (!foundSel) {
                                dashWindow.slayArmed = false;
                                slayConfirmTimer.stop();
                                dashWindow.inspectData = null;
                                dashWindow.selectedPid = mapped.length > 0 ? mapped[0].pid : -1;
                            }
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        property string actionKind: ""
        property int activeSeq: 0
        stdout: StdioCollector {
            onStreamFinished: {
                if (actionProc.activeSeq !== dashWindow._actionSeq) return;
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const r = JSON.parse(raw);
                    const k = actionProc.actionKind;
                    if (k === "inspect") {
                        if (r.ok) dashWindow.inspectData = r;
                        else dashWindow.showToast(r.error || "INSPECT FAILED", true);
                    } else if (k === "renice") {
                        dashWindow.showToast(r.ok ? ("WEAKENED PID " + r.pid + " -> NI " + r.nice) : (r.error || "RENICE DENIED"), !r.ok);
                    } else if (k === "stop") {
                        dashWindow.showToast(r.ok ? ("STUNNED PID " + r.pid) : (r.error || "STOP FAILED"), !r.ok);
                    } else if (k === "cont") {
                        dashWindow.showToast(r.ok ? ("WOKE PID " + r.pid) : (r.error || "CONT FAILED"), !r.ok);
                    } else if (k === "slay") {
                        dashWindow.showToast(r.ok ? ("SLAIN PID " + r.pid) : (r.error || "KILL FAILED"), !r.ok);
                        if (r.ok) dashWindow.inspectData = null;
                    } else if (k === "profile") {
                        if (r.ok && r.profile) dashWindow.powerProfileName = String(r.profile);
                        dashWindow.showToast(r.ok ? ("POWER -> " + String(r.profile || "").toUpperCase()) : "PROFILE FAILED", !r.ok);
                    }
                    if (k !== "inspect" && telemetryDaemon.running) telemetryDaemon.write("procs\n");
                } catch (e) {}
            }
        }
    }

    Timer {
        id: fastTickTimer
        interval: 1000
        repeat: true
        running: dashWindow.isOpen && !dashWindow.scanPaused
        onTriggered: {
            if (telemetryDaemon.running) telemetryDaemon.write("fast\nprocs\n");
        }
    }

    Timer {
        id: slowTickTimer
        interval: 10000
        repeat: true
        running: dashWindow.isOpen && !dashWindow.scanPaused
        onTriggered: {
            if (telemetryDaemon.running) telemetryDaemon.write("slow\n");
        }
    }

    Timer {
        id: slayConfirmTimer
        interval: 3000
        repeat: false
        onTriggered: dashWindow.slayArmed = false
    }

    Timer {
        id: toastTimer
        interval: 2600
        repeat: false
        onTriggered: dashWindow.statusToast = ""
    }

    // Dimmed backdrop (click outside closes)
    Rectangle {
        anchors.fill: parent
        color: "#B406050A"
        opacity: shellWindow.opacity

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            onClicked: SystemState.dashboardOpen = false
        }
    }

    FocusScope {
        id: dashScope
        anchors.fill: parent
        focus: dashWindow.isOpen

        Keys.onEscapePressed: {
            if (dashWindow.searchQuery !== "") {
                dashWindow.searchQuery = "";
            } else if (dashWindow.slayArmed) {
                dashWindow.slayArmed = false;
            } else {
                SystemState.dashboardOpen = false;
            }
        }

        // Main 1200x740 Carved Stone & Brass Cavern Window
        Rectangle {
            id: shellWindow
            anchors.centerIn: parent
            width: 1200
            height: 740
            scale: dashWindow.fitScale
            color: "#18151f"
            border.width: 3
            border.color: "#08070a"
            opacity: dashWindow.isOpen ? 1.0 : 0.0
            clip: true

            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            // Block click-through to backdrop
            MouseArea { anchors.fill: parent; z: -1 }

            // Outer stone bevel frames
            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                color: "transparent"
                border.width: 2
                border.color: "#362f42"
                z: 40
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 0

                // 1. TOP DUNGEON HEADER (40px)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#272130" }
                        GradientStop { position: 1.0; color: "#191520" }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 2
                        color: "#0b090e"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        CavernSprite_UI {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 20
                            spriteType: "torch"
                        }

                        Text {
                            text: "CAVERN BESTIARY · PROCESS TELEMETRY"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: "#f0b64d"
                            font.family: dashWindow.fontPixel
                            font.pixelSize: 13
                            font.bold: true
                        }

                        Rectangle {
                            Layout.preferredHeight: 22
                            Layout.preferredWidth: depthTxt.implicitWidth + 16
                            color: "#120f18"
                            border.width: 1
                            border.color: "#c8943e"
                            Text {
                                id: depthTxt
                                anchors.centerIn: parent
                                text: "DEPTH: " + dashWindow.kernelShort + " · " + dashWindow.totalProcsCount + " CREATURES"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                color: "#cbb894"
                                font.family: dashWindow.fontMono
                                font.pixelSize: 10
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Clickable Live Scan Pill (pause/resume)
                        Rectangle {
                            Layout.preferredHeight: 22
                            Layout.preferredWidth: liveRow.implicitWidth + 16
                            color: dashWindow.scanPaused ? "#2d2414" : "#142416"
                            border.width: 1
                            border.color: dashWindow.scanPaused ? "#f0b64d" : "#5ca354"

                            Row {
                                id: liveRow
                                anchors.centerIn: parent
                                spacing: 6
                                Rectangle {
                                    width: 6
                                    height: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: dashWindow.scanPaused ? "#f0b64d" : "#5ca354"
                                }
                                Text {
                                    text: dashWindow.scanPaused ? "PAUSED" : "SCAN 1.0S"
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    color: dashWindow.scanPaused ? "#f0b64d" : "#9be38f"
                                    font.family: dashWindow.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashWindow.toggleScanPause()
                            }
                        }

                        // Minimize (−)
                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            color: minMa.containsMouse ? "#312b3d" : "#25202e"
                            border.width: 1
                            border.color: "#c8943e"
                            Text {
                                anchors.centerIn: parent
                                text: "−"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                color: "#f0e3c8"
                                font.family: dashWindow.fontPixel
                                font.pixelSize: 11
                            }
                            MouseArea {
                                id: minMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemState.dashboardOpen = false
                            }
                        }

                        // Close (×)
                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            color: clsMa.containsMouse ? "#d14b41" : "#b83b32"
                            border.width: 1
                            border.color: "#f0b64d"
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                color: "#f0e3c8"
                                font.family: dashWindow.fontPixel
                                font.pixelSize: 11
                            }
                            MouseArea {
                                id: clsMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemState.dashboardOpen = false
                            }
                        }
                    }
                }

                // 2. HERO CAVERN STAGE + 4 HARDWARE HUD BARS + TOP-5 MONSTERS
                CavernStage_UI {
                    host: dashWindow
                }

                // 3. LOWER SPLIT: BESTIARY LEDGER | TARGET ENCOUNTER
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 10
                    Layout.topMargin: 8
                    Layout.bottomMargin: 8
                    spacing: 10

                    CavernLedger_UI {
                        host: dashWindow
                    }

                    CavernEncounter_UI {
                        host: dashWindow
                    }
                }

                // 4. BOTTOM STATUS BAR (28px)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    color: "#120f18"

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 2
                        color: "#0a080d"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.topMargin: 2
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        Text {
                            Layout.fillWidth: true
                            text: dashWindow.statusToast !== ""
                                  ? dashWindow.statusToast
                                  : (dashWindow.selectedCreature
                                     ? ("TARGETING: " + dashWindow.selectedCreature.monster + " (" + dashWindow.selectedCreature.name + " · PID " + dashWindow.selectedCreature.pid + ")")
                                     : "NO CREATURE TARGETED")
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: dashWindow.statusToast !== ""
                                   ? (dashWindow.statusToastErr ? "#ff8e7a" : "#9be38f")
                                   : "#f0b64d"
                            font.family: dashWindow.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "UPTIME " + dashWindow.uptimeText + " · LOAD " + dashWindow.loadAvgText + " · CAVE TEMP " + dashWindow.cpuTempSafe + "°C"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            color: "#9b8fa8"
                            font.family: dashWindow.fontMono
                            font.pixelSize: 10
                        }
                    }
                }
            }
        }
    }
}
