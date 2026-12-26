// =========================================================================
// [OVERLAY] DEVX VAULTLAB — CRYPTO KEY FORGE & KEEPASSXC HUB (SUPER + I)
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../Shared"

PanelWindow {
    id: root

    // IPC: quickshell ipc call vaultlab toggle | open | openGenerator | close | lock
    property bool overlayVisible: false
    property bool animShown: false
    property bool isMaximized: false
    property int currentTab: 0          // 0 = Key Forge, 1 = KeePassXC Vault, 2 = Crypto & Audit
    property bool hasBackgroundJob: false

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/vault_helper").toString().replace(/^file:\/\//, "")
    )
    readonly property var emptyArr: []

    // Live per-component Theme tokens
    property var sty: Theme.resolveStyle("vaultlab")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "vaultlab") root.sty = Theme.resolveStyle("vaultlab");
        }
    }
    readonly property bool isDark: sty.isDark
    readonly property bool animOn: !Theme.uiPerfMode && !Theme.uiReduceMotion && d(100) > 0
    readonly property color cBg: sty.bg
    readonly property color cCard: sty.card
    readonly property color cElevated: sty.elevated
    readonly property color cText: sty.text
    readonly property color cTextDim: sty.textDim
    readonly property color cAccent: sty.accent
    readonly property color cOnAccent: sty.onAccent
    readonly property color cAccentFg: (!isDark && cAccent.hslLightness > 0.50)
        ? Qt.hsla(Math.max(0, cAccent.hslHue), Math.min(0.85, Math.max(cAccent.hslSaturation, 0.52)), 0.34, 1.0)
        : cAccent
    readonly property color cBorder: sty.border
    readonly property color cDanger: sty.danger
    readonly property color cSuccess: sty.success
    readonly property color cWarning: sty.warning
    readonly property color cInfo: sty.info
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.50 : 0.24)
    readonly property color cPanelBg: Qt.alpha(cBg, sty.solid ? 1.0 : Math.max(0.88, sty.alpha))
    readonly property color cAccentTint: Qt.alpha(cAccent, isDark ? 0.16 : 0.14)
    readonly property color cSuccessTint: Qt.alpha(cSuccess, isDark ? 0.16 : 0.14)
    readonly property color cDangerTint: Qt.alpha(cDanger, isDark ? 0.16 : 0.14)
    readonly property color cWarnTint: Qt.alpha(cWarning, isDark ? 0.16 : 0.14)
    readonly property string fDisplay: sty.fontDisplay
    readonly property string fMono: sty.fontMono

    readonly property int rad6: r(6)
    readonly property int rad8: r(8)
    readonly property int rad10: r(10)
    readonly property int rad12: r(12)
    readonly property int rad14: r(14)
    readonly property int rad22: r(22)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs14: fs(14)
    readonly property int fs16: fs(16)

    function r(n: real): int { return sty.rad(n); }
    function d(ms: int): int { return Theme.uiPerfMode ? 0 : sty.dur(ms); }
    function fs(n: real): int { return Math.round(sty.fs(n)); }

    // System & KeePassXC status
    property bool keepassxcRunning: false
    property bool secretServiceUnlocked: false
    property string activeWindowClass: ""
    property string activeWindowTitle: ""
    property var kdbxCandidates: []
    property var toolsCaps: ({})

    // Vault .kdbx profile (strictly RAM-only, wiped on lock/destruction)
    property bool dbPanelOpen: false
    property string kdbxPath: ""
    property string keyxPath: ""
    property string masterPassword: ""

    // Auto-lock & clipboard auto-wipe timers
    property int autoLockMinutes: 3
    property int clipCountdown: 0
    property int clipTtlSec: 20

    // Shared Forge / Tools / Save state (RAM-only)
    property string currentKey: ""
    property real currentEntropyBits: 0
    property string currentStrength: "strong"
    property string currentCrackTime: "—"
    property string currentMode: "password"
    property var batchItems: []
    property var ramHistory: []         // max 15 entries: { value, mode, bits, time }
    property bool saveFormRequested: false
    property string qrPayload: ""
    property string statusText: ""
    property string errorText: ""
    property bool busy: false
    property Item focusedInput: null
    readonly property bool textInputFocused: focusedInput !== null
    property string _pendingGenStdin: ""
    property string _pendingClipStdin: ""
    property string _pendingAutoTypeStdin: ""

    function setInputFocus(inp: Item, focused: bool): void {
        if (focused) focusedInput = inp;
        else if (focusedInput === inp) focusedInput = null;
    }

    visible: overlayVisible || winOpacityAnim.running
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-vaultlab"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    Component.onDestruction: {
        stopAll();
        wipeSensitiveRam();
    }

    function stopAll(): void {
        statusTimer.stop();
        clipTimer.stop();
        autoLockTimer.stop();
        ramExpireTimer.stop();
        if (statusProc.running) statusProc.running = false;
        if (genProc.running) genProc.running = false;
        if (clipProc.running) clipProc.running = false;
        if (autotypeProc.running) autotypeProc.running = false;
    }

    function wipeSensitiveRam(): void {
        masterPassword = "";
        currentKey = "";
        batchItems = [];
        ramHistory = [];
        qrPayload = "";
        saveFormRequested = false;
    }

    function touchActivity(): void {
        if (overlayVisible) autoLockTimer.restart();
    }

    function setStatus(msg: string, isErr: bool): void {
        if (isErr) {
            errorText = msg;
            statusText = "";
        } else {
            errorText = "";
            statusText = msg;
        }
        if (msg !== "") statusTimer.restart();
        else statusTimer.stop();
    }

    function pushRamHistory(val: string, modeName: string, bits: real): void {
        if (!val) return;
        const now = new Date();
        const hh = String(now.getHours()).padStart(2, "0");
        const mm = String(now.getMinutes()).padStart(2, "0");
        const ss = String(now.getSeconds()).padStart(2, "0");
        const next = [{
            value: val,
            mode: modeName,
            bits: Math.round(bits),
            time: hh + ":" + mm + ":" + ss
        }];
        for (let i = 0; i < ramHistory.length && next.length < 15; i++) {
            if (ramHistory[i].value !== val) next.push(ramHistory[i]);
        }
        ramHistory = next;
        ramExpireTimer.restart();
    }

    function open(): void {
        if (overlayVisible) {
            Qt.callLater(() => { if (root.overlayVisible) keyCatcher.forceActiveFocus(); });
            return;
        }
        overlayVisible = true;
        animShown = true;
        errorText = "";
        autoLockTimer.restart();
        refreshStatus();
        if (currentKey === "") {
            Qt.callLater(() => { if (root.overlayVisible && root.currentKey === "") root.generateKey({ mode: "password", length: 24, lower: true, upper: true, digits: true, symbols: true, excludeSimilar: true, count: 1 }); });
        }
        Qt.callLater(() => { if (root.overlayVisible) keyCatcher.forceActiveFocus(); });
        if (Theme.uiIsManga) {
            const mc = mangaLoader.item as MangaEditChrome_UI;
            if (mc) mc.triggerImpact();
        }
    }

    function openGenerator(): void {
        currentTab = 0;
        open();
    }

    function close(): void {
        overlayVisible = false;
        animShown = false;
        autoLockTimer.stop();
        if (statusProc.running) statusProc.running = false;
    }

    function toggle(): void {
        if (overlayVisible) close();
        else open();
    }

    function lock(): void {
        wipeSensitiveRam();
        wipeClipboardNow();
        setStatus("Vault locked · RAM & clipboard wiped", false);
    }

    function selectTab(idx: int): void {
        if (idx < 0 || idx > 2) return;
        currentTab = idx;
        touchActivity();
    }

    function openSaveFlow(): void {
        saveFormRequested = true;
        currentTab = 1;
        touchActivity();
    }

    function openQrFlow(text: string): void {
        qrPayload = text || currentKey;
        currentTab = 2;
        touchActivity();
    }

    function refreshStatus(): void {
        if (statusProc.running) return;
        statusProc.command = [root.helperPath, "--status"];
        statusProc.running = true;
    }

    function generateKey(cfgObj: var): void {
        if (genProc.running) genProc.running = false;
        touchActivity();
        busy = true;
        currentMode = String(cfgObj.mode || "password");
        _pendingGenStdin = JSON.stringify(cfgObj);
        genProc.stdinEnabled = true;
        genProc.command = [root.helperPath, "--gen-stdin"];
        genProc.running = true;
    }

    function copySecretSafe(secret: string, label: string): void {
        if (!secret) return;
        touchActivity();
        if (clipProc.running) clipProc.running = false;
        _pendingClipStdin = JSON.stringify({ secret: secret, ttl: root.clipTtlSec });
        clipProc.stdinEnabled = true;
        clipProc.command = [root.helperPath, "--copy-secret-stdin", String(root.clipTtlSec)];
        clipProc.running = true;
        clipCountdown = root.clipTtlSec;
        clipTimer.restart();
        setStatus((label || "Secret") + " copied safely (auto-wipe " + root.clipTtlSec + "s)", false);
    }

    function wipeClipboardNow(): void {
        clipCountdown = 0;
        clipTimer.stop();
        if (clipProc.running) clipProc.running = false;
        _pendingClipStdin = "";
        clipProc.stdinEnabled = false;
        clipProc.command = [root.helperPath, "--wipe-clip"];
        clipProc.running = true;
        setStatus("Clipboard wiped", false);
    }

    function runAutoType(userStr: string, passStr: string, modeStr: string, pressEnter: bool): void {
        if (!passStr && !userStr) return;
        _pendingAutoTypeStdin = JSON.stringify({
            user: userStr || "",
            pass: passStr || "",
            mode: modeStr || "pass",
            pressEnter: Boolean(pressEnter),
            delayMs: 220
        });
        root.close();
        if (autotypeProc.running) autotypeProc.running = false;
        autotypeProc.stdinEnabled = true;
        autotypeProc.command = [root.helperPath, "--autotype-stdin"];
        autotypeProc.running = true;
    }

    Timer {
        id: statusTimer
        interval: 3200
        onTriggered: {
            root.statusText = "";
            root.errorText = "";
        }
    }

    Timer {
        id: clipTimer
        interval: 1000
        repeat: true
        onTriggered: {
            if (root.clipCountdown > 1) {
                root.clipCountdown -= 1;
            } else {
                root.clipCountdown = 0;
                stop();
            }
        }
    }

    Timer {
        id: autoLockTimer
        interval: Math.max(1, root.autoLockMinutes) * 60000
        onTriggered: if (root.overlayVisible) root.lock()
    }

    Timer {
        id: ramExpireTimer
        interval: 300000 // 5 minutes
        onTriggered: root.ramHistory = []
    }

    Process {
        id: statusProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    root.keepassxcRunning = Boolean(d.keepassxcRunning);
                    root.secretServiceUnlocked = Boolean(d.secretServiceUnlocked);
                    if (d.activeWindow) {
                        root.activeWindowClass = String(d.activeWindow.class || "");
                        root.activeWindowTitle = String(d.activeWindow.title || "");
                    }
                    if (Array.isArray(d.kdbxCandidates)) {
                        root.kdbxCandidates = d.kdbxCandidates;
                        if (root.kdbxPath === "" && d.kdbxCandidates.length > 0) {
                            root.kdbxPath = String(d.kdbxCandidates[0]);
                        }
                    }
                    if (d.tools) root.toolsCaps = d.tools;
                } catch (e) {}
            }
        }
    }

    Process {
        id: genProc
        onStarted: {
            if (root._pendingGenStdin !== "") {
                write(root._pendingGenStdin);
                root._pendingGenStdin = "";
            }
            stdinEnabled = false;
        }
        onRunningChanged: if (!running) root.busy = false
        onExited: (exitCode) => {
            root.busy = false;
            root._pendingGenStdin = "";
            if (exitCode !== 0 && root.errorText === "") {
                root.setStatus("Generator exited (" + exitCode + ")", true);
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    if (d.ok) {
                        if (d.value !== undefined) root.currentKey = String(d.value);
                        if (d.entropyBits !== undefined) root.currentEntropyBits = Number(d.entropyBits) || 0;
                        if (d.strength !== undefined) root.currentStrength = String(d.strength);
                        if (d.crackTime !== undefined) root.currentCrackTime = String(d.crackTime);
                        if (Array.isArray(d.items)) {
                            if (d.items.length > 1) root.batchItems = d.items;
                        }
                        root.pushRamHistory(root.currentKey, root.currentMode, root.currentEntropyBits);
                    } else if (d.error) {
                        root.setStatus(String(d.error), true);
                    }
                } catch (e) {
                    root.setStatus("Generator parse error", true);
                }
            }
        }
    }

    Process {
        id: clipProc
        onStarted: {
            if (root._pendingClipStdin !== "") {
                write(root._pendingClipStdin);
                root._pendingClipStdin = "";
            }
            stdinEnabled = false;
        }
        onExited: root._pendingClipStdin = ""
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const d = JSON.parse(raw);
                    if (d.ok === false && d.error) root.setStatus(String(d.error), true);
                } catch (e) {}
            }
        }
    }

    Process {
        id: autotypeProc
        onStarted: {
            if (root._pendingAutoTypeStdin !== "") {
                write(root._pendingAutoTypeStdin);
                root._pendingAutoTypeStdin = "";
            }
            stdinEnabled = false;
        }
        onExited: root._pendingAutoTypeStdin = ""
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: {
            if (root.focusedInput !== null) {
                keyCatcher.forceActiveFocus();
            } else if (root.dbPanelOpen) {
                root.dbPanelOpen = false;
            } else if (root.currentTab === 1 && entriesLoader.item && (entriesLoader.item as VaultEntriesTab_UI).saveOpen) {
                (entriesLoader.item as VaultEntriesTab_UI).saveOpen = false;
            } else {
                root.close();
            }
        }
        Keys.onPressed: function(event) {
            root.touchActivity();
            const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;

            if (ctrl && event.key === Qt.Key_S) {
                root.openSaveFlow();
                event.accepted = true;
                return;
            }
            if (ctrl && event.key === Qt.Key_T) {
                if (root.currentKey !== "") root.runAutoType("", root.currentKey, "pass", false);
                event.accepted = true;
                return;
            }
            if (ctrl && event.key === Qt.Key_L) {
                root.lock();
                event.accepted = true;
                return;
            }

            if (root.textInputFocused) return;

            if (event.key === Qt.Key_1) {
                root.selectTab(0);
                event.accepted = true;
            } else if (event.key === Qt.Key_2) {
                root.selectTab(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_3) {
                root.selectTab(2);
                event.accepted = true;
            } else if (event.key === Qt.Key_Space && root.currentTab === 0) {
                if (forgeLoader.item) (forgeLoader.item as VaultForgeTab_UI).regenerateNow();
                event.accepted = true;
            } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.currentTab === 0) {
                if (root.currentKey !== "") root.copySecretSafe(root.currentKey, "Key");
                event.accepted = true;
            }
        }

        // Backdrop
        Rectangle {
            anchors.fill: parent
            color: root.cBackdrop
            opacity: winBox.opacity
            visible: opacity > 0.001
            MouseArea { anchors.fill: parent; hoverEnabled: false; onClicked: root.close() }
        }

        // Main Window
        Rectangle {
            id: winBox
            width: Math.round(root.isMaximized ? Math.max(640, parent.width - 24) : Math.max(760, Math.min(1180, parent.width - 40)))
            height: Math.round(root.isMaximized ? Math.max(520, parent.height - 28) : Math.max(580, Math.min(840, parent.height - 48)))
            anchors.centerIn: parent
            Behavior on width { enabled: root.animOn; NumberAnimation { duration: root.d(180); easing.type: Easing.OutCubic } }
            Behavior on height { enabled: root.animOn; NumberAnimation { duration: root.d(180); easing.type: Easing.OutCubic } }
            radius: root.rad22
            color: root.cPanelBg
            border.width: 1
            border.color: root.cBorder

            opacity: root.animShown ? 1.0 : 0.0
            scale: root.animShown ? 1.0 : Theme.uiOpenScale
            Behavior on opacity { NumberAnimation { id: winOpacityAnim; duration: root.d(170); easing.type: Theme.uiEaseStd } }
            Behavior on scale { NumberAnimation { id: winScaleAnim; duration: root.d(210); easing.type: Theme.uiEaseEmph; easing.overshoot: Theme.uiOvershoot * 0.5 } }
            layer.enabled: winOpacityAnim.running || winScaleAnim.running

            MouseArea {
                anchors.fill: parent
                hoverEnabled: false
                onPressed: {
                    root.touchActivity();
                    keyCatcher.forceActiveFocus();
                }
            }

            // Lazy Manga decorative layer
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
                        radius: root.rad22
                        isDark: root.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: "DEVX // VAULTLAB"
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10
                z: 2

                // 1. HEADER BAR
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    WindowControls_UI {
                        styleModuleId: "vaultlab"
                        styleModuleTitle: "VaultLab"
                        isMaximized: root.isMaximized
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: root.isMaximized = !root.isMaximized
                    }

                    Column {
                        spacing: 1
                        Text {
                            text: "VaultLab"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fDisplay
                            font.pixelSize: root.fs16
                            font.bold: true
                            color: root.cText
                        }
                        Text {
                            text: "KEY FORGE · KEEPASSXC · TOTP · AUDIT"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: 9
                            color: root.cTextDim
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Clipboard Auto-Wipe Countdown Badge
                    Rectangle {
                        visible: root.clipCountdown > 0
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: clipRow.implicitWidth + 16
                        radius: root.rad8
                        color: root.cWarnTint
                        border.width: 1
                        border.color: root.cWarning
                        scale: (root.animOn && wipeClipMa.pressed) ? 0.94 : 1.0
                        Behavior on scale { enabled: root.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                        Row {
                            id: clipRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "CLIP: " + root.clipCountdown + "s"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono
                                font.pixelSize: 10
                                font.bold: true
                                color: root.isDark ? root.cWarning : "#92400E"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "WIPE"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono
                                font.pixelSize: 9
                                font.bold: true
                                color: root.cDanger
                            }
                        }
                        MouseArea {
                            id: wipeClipMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.wipeClipboardNow()
                        }
                    }

                    // KeePassXC Status Pill (click launches KeePassXC)
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: kpxcRow.implicitWidth + 16
                        radius: root.rad8
                        color: root.secretServiceUnlocked ? root.cSuccessTint : root.cCard
                        border.width: 1
                        border.color: root.secretServiceUnlocked ? root.cSuccess : root.cBorder
                        scale: (root.animOn && kpxcMa.pressed) ? 0.94 : 1.0
                        Behavior on scale { enabled: root.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                        Row {
                            id: kpxcRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7; height: 7; radius: 4
                                color: root.secretServiceUnlocked ? root.cSuccess : (root.keepassxcRunning ? root.cWarning : root.cDanger)
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.secretServiceUnlocked
                                      ? "KeePassXC Ready"
                                      : (root.keepassxcRunning ? "KeePassXC Locked" : "Launch KeePassXC")
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono
                                font.pixelSize: 10
                                font.bold: true
                                color: root.secretServiceUnlocked
                                       ? (root.isDark ? root.cSuccess : "#15803D")
                                       : root.cText
                            }
                        }
                        MouseArea {
                            id: kpxcMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Quickshell.execDetached(["keepassxc"]);
                                root.setStatus("Opening KeePassXC…", false);
                            }
                        }
                    }

                    // .kdbx Profile Drawer Toggle
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: dbBtnT.implicitWidth + 14
                        radius: root.rad8
                        color: root.dbPanelOpen ? root.cAccentTint : root.cCard
                        border.width: 1
                        border.color: root.dbPanelOpen ? root.cAccent : root.cBorder
                        scale: (root.animOn && dbToggleMa.pressed) ? 0.94 : 1.0
                        Behavior on scale { enabled: root.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                        Text {
                            id: dbBtnT
                            anchors.centerIn: parent
                            text: root.kdbxPath !== "" ? "󰌋 .kdbx" : "󰌋 DB"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.dbPanelOpen ? root.cAccentFg : root.cText
                        }
                        MouseArea {
                            id: dbToggleMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.dbPanelOpen = !root.dbPanelOpen
                        }
                    }

                    // Auto-lock cycle pill (1m / 3m / 5m)
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: lockMinT.implicitWidth + 12
                        radius: root.rad8
                        color: root.cCard
                        border.width: 1
                        border.color: root.cBorder
                        Text {
                            id: lockMinT
                            anchors.centerIn: parent
                            text: "󰔟 " + root.autoLockMinutes + "m"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: 10
                            color: root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.autoLockMinutes = (root.autoLockMinutes === 1) ? 3 : (root.autoLockMinutes === 3 ? 5 : 1);
                                autoLockTimer.restart();
                                root.setStatus("Auto-lock set to " + root.autoLockMinutes + " min", false);
                            }
                        }
                    }

                    // Lock Vault Button
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: lockBtnT.implicitWidth + 14
                        radius: root.rad8
                        color: root.cDangerTint
                        border.width: 1
                        border.color: root.cDanger
                        scale: (root.animOn && lockMa.pressed) ? 0.94 : 1.0
                        Behavior on scale { enabled: root.animOn; NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                        Text {
                            id: lockBtnT
                            anchors.centerIn: parent
                            text: "󰌾 Lock"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: 10
                            font.bold: true
                            color: root.isDark ? root.cDanger : "#B91C1C"
                        }
                        MouseArea {
                            id: lockMa
                            anchors.fill: parent
                            hoverEnabled: false
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.lock()
                        }
                    }
                }

                // 2. COLLAPSIBLE .kdbx + .keyx PROFILE DRAWER (strictly RAM-only)
                Rectangle {
                    visible: root.dbPanelOpen
                    Layout.fillWidth: true
                    implicitHeight: dbCol.implicitHeight + 16
                    radius: root.rad12
                    color: root.cCard
                    border.width: 1
                    border.color: root.cBorder

                    ColumnLayout {
                        id: dbCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: root.rad8
                                color: root.cElevated
                                border.width: 1
                                border.color: kdbxInp.activeFocus ? root.cAccent : root.cBorder
                                TextInput {
                                    id: kdbxInp
                                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: root.kdbxPath
                                    color: root.cText
                                    font.family: root.fMono
                                    font.pixelSize: 10
                                    clip: true
                                    onTextEdited: root.kdbxPath = text
                                    onActiveFocusChanged: root.setInputFocus(this, activeFocus)
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        visible: kdbxInp.text === ""
                                        text: "Path to vault.kdbx (optional — leave empty for Secret Service)"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        color: root.cTextDim
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 190
                                Layout.preferredHeight: 30
                                radius: root.rad8
                                color: root.cElevated
                                border.width: 1
                                border.color: keyxInp.activeFocus ? root.cAccent : root.cBorder
                                TextInput {
                                    id: keyxInp
                                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: root.keyxPath
                                    color: root.cText
                                    font.family: root.fMono
                                    font.pixelSize: 10
                                    clip: true
                                    onTextEdited: root.keyxPath = text
                                    onActiveFocusChanged: root.setInputFocus(this, activeFocus)
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        visible: keyxInp.text === ""
                                        text: ".keyx file (optional)"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        color: root.cTextDim
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 170
                                Layout.preferredHeight: 30
                                radius: root.rad8
                                color: root.cElevated
                                border.width: 1
                                border.color: mpwInp.activeFocus ? root.cAccent : root.cBorder
                                TextInput {
                                    id: mpwInp
                                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    echoMode: TextInput.Password
                                    text: root.masterPassword
                                    color: root.cText
                                    font.family: root.fMono
                                    font.pixelSize: 10
                                    clip: true
                                    onTextEdited: root.masterPassword = text
                                    onActiveFocusChanged: root.setInputFocus(this, activeFocus)
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        visible: mpwInp.text === ""
                                        text: "Master pass (RAM only)"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono
                                        font.pixelSize: 10
                                        color: root.cTextDim
                                    }
                                }
                            }
                        }

                        // Quick candidate .kdbx chips if found on disk
                        Flow {
                            visible: root.kdbxCandidates.length > 0
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: root.kdbxCandidates
                                delegate: Rectangle {
                                    id: candChip
                                    required property string modelData
                                    height: 22
                                    width: candT.implicitWidth + 12
                                    radius: root.rad6
                                    color: root.kdbxPath === modelData ? root.cAccentTint : root.cElevated
                                    border.width: 1
                                    border.color: root.kdbxPath === modelData ? root.cAccent : root.cBorder
                                    Text {
                                        id: candT
                                        anchors.centerIn: parent
                                        text: candChip.modelData.split("/").pop()
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono
                                        font.pixelSize: 9
                                        color: root.cText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: false
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.kdbxPath = candChip.modelData
                                    }
                                }
                            }
                        }
                    }
                }

                // 3. 3-TAB SEGMENTED SWITCHER (GPU Translate iOS capsule, NO Liquid Glass)
                Rectangle {
                    id: tabBarBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: root.rad10
                    color: root.cCard
                    border.width: 1
                    border.color: root.cBorder

                    readonly property real segW: Math.max(0, (width - 8) / 3)

                    Rectangle {
                        x: 4; y: 4
                        width: Math.round(tabBarBox.segW)
                        height: tabBarBox.height - 8
                        radius: Math.max(6, root.rad10 - 2)
                        color: root.cAccent
                        transform: Translate {
                            x: Math.round(root.currentTab * tabBarBox.segW)
                            Behavior on x {
                                enabled: root.animOn
                                NumberAnimation { duration: root.d(240); easing.type: Easing.OutBack; easing.overshoot: 0.85 }
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 0

                        Repeater {
                            model: [
                                { idx: 0, label: "1 · Key Forge" },
                                { idx: 1, label: "2 · KeePassXC Vault" },
                                { idx: 2, label: "3 · Crypto & Audit" }
                            ]
                            delegate: Item {
                                id: tabBtn
                                required property var modelData
                                readonly property bool sel: root.currentTab === modelData.idx
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                scale: (root.animOn && tbMa.pressed) ? 0.94 : 1.0
                                Behavior on scale {
                                    enabled: root.animOn
                                    NumberAnimation {
                                        duration: tbMa.pressed ? 70 : root.d(170)
                                        easing.type: tbMa.pressed ? Easing.OutQuad : Easing.OutBack
                                        easing.overshoot: 1.3
                                    }
                                }

                                Text {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: tabBtn.modelData.label
                                    textFormat: Text.PlainText
                                    renderType: Text.QtRendering
                                    font.family: root.fMono
                                    font.pixelSize: root.fs10
                                    font.bold: tabBtn.sel
                                    color: tabBtn.sel ? root.cOnAccent : root.cTextDim
                                }

                                MouseArea {
                                    id: tbMa
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectTab(tabBtn.modelData.idx)
                                }
                            }
                        }
                    }
                }

                // 4. LAZY-LOADED TAB BODY (0% idle CPU/RAM for inactive tabs)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Loader {
                        id: forgeLoader
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 0
                        visible: active
                        sourceComponent: VaultForgeTab_UI { host: root }
                    }

                    Loader {
                        id: entriesLoader
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 1
                        visible: active
                        sourceComponent: VaultEntriesTab_UI { host: root }
                    }

                    Loader {
                        id: toolsLoader
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 2
                        visible: active
                        sourceComponent: VaultToolsTab_UI { host: root }
                    }
                }

                // 5. FOOTER STATUS & SHORTCUTS BAR
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.errorText !== ""
                              ? root.errorText
                              : (root.statusText !== ""
                                 ? root.statusText
                                 : "Space: Regenerate · Enter: Safe Copy · Ctrl+S: Save · Ctrl+T: Auto-Type · Ctrl+L: Lock")
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: root.fMono
                        font.pixelSize: 10
                        color: root.errorText !== "" ? root.cDanger : (root.statusText !== "" ? root.cAccentFg : root.cTextDim)
                    }

                    Text {
                        visible: root.activeWindowClass !== ""
                        text: "CTX: " + root.activeWindowClass
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: root.fMono
                        font.pixelSize: 9
                        color: root.cTextDim
                    }
                }
            }
        }
    }
}
