pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../../../theme"

PanelWindow {
    id: root

    // IPC: quickshell ipc call network toggle | open | close
    property bool overlayVisible: false
    property bool animShown: false
    property int mainTab: 0             // 0 = Network, 1 = Bluetooth, 2 = VPN Hub
    property int selectedIdx: 0
    property bool _btTabLoaded: false
    property bool _vpnTabLoaded: false

    // Состояние анимации переключения вкладок (закладка)
    property int _curTab: 0
    property int _prevTab: 0
    property bool _tabAnimRunning: false
    property real _tabUnfurl: 1.0
    property real _bookmarkPop: 1.0

    signal sparkUpdated()
    signal scrollWifiRequested(int idx)

    readonly property bool allowAnims: !Theme.uiPerfMode && !Theme.uiReduceMotion

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../../../scripts/network_helper").toString().replace(/^file:\/\//, "")
    )
    readonly property string btHelperPath: decodeURIComponent(
        Qt.resolvedUrl("../../../../scripts/blueteeth_helper").toString().replace(/^file:\/\//, "")
    )

    // Токены палитры Windmill (подхватываются также BluetoothTab_UX и VpnHubTab_UI)
    readonly property bool isDark: false
    readonly property color cBg: "#F5E9CE"
    readonly property color cCard: "#F8EED8"
    readonly property color cElevated: "#EFE0BE"
    readonly property color cText: "#2E1A0C"
    readonly property color cTextDim: "#765E3F"
    readonly property color cAccent: "#74A14C"
    readonly property color cOnAccent: "#FFFDF5"
    readonly property color cBorder: "#C4AC82"
    readonly property color cBorderActive: "#8B5A2B"
    readonly property color cDanger: "#BA3B2C"
    readonly property color cSuccess: "#538632"
    readonly property color cWarning: "#D89A3C"
    readonly property color cInfo: "#4679B5"
    readonly property string fDisplay: "Inter"
    readonly property string fMono: "JetBrainsMono Nerd Font"

    readonly property color cBackdrop: Qt.rgba(0.08, 0.05, 0.03, 0.55)
    readonly property color cPanelBg: "#F5E9CE"
    readonly property color cAccent14: Qt.alpha(cAccent, 0.16)
    readonly property color cAccent40: Qt.alpha(cAccent, 0.42)
    readonly property color cDanger14: Qt.alpha(cDanger, 0.16)
    readonly property color cDanger40: Qt.alpha(cDanger, 0.45)
    readonly property color cInfo12: Qt.alpha(cInfo, 0.14)
    readonly property color cInfo16: Qt.alpha(cInfo, 0.18)
    readonly property color cSuccess12: Qt.alpha(cSuccess, 0.14)
    readonly property color cSuccess18: Qt.alpha(cSuccess, 0.20)
    readonly property color cText08: Qt.alpha(cText, 0.08)
    readonly property color cActiveRowBg: "#F3DDA6"

    readonly property int rad4: 4
    readonly property int rad7: 5
    readonly property int rad8: 5
    readonly property int rad9: 6
    readonly property int rad10: 6
    readonly property int rad12: 7
    readonly property int rad22: 10
    readonly property int fs9: 9
    readonly property int fs10: 10
    readonly property int fs11: 11
    readonly property int fs12: 12
    readonly property int fs15: 15
    readonly property int fs16: 16

    function r(n: real): int { return Math.round(n); }
    function d(ms: int): int { return allowAnims ? ms : 0; }
    function fs(n: real): int { return Math.round(n); }

    function _tabColor(idx: int): color {
        if (idx === 1) return "#4679B5";
        if (idx === 2) return "#C88A30";
        return "#639642";
    }

    function _tabColorLight(idx: int): color {
        if (idx === 1) return "#78AFE6";
        if (idx === 2) return "#F0BD68";
        return "#96C470";
    }

    function _tabColorDark(idx: int): color {
        if (idx === 1) return "#294F7A";
        if (idx === 2) return "#855519";
        return "#3D6324";
    }

    // Состояние сети
    property bool nmcliOk: true
    property bool wifiEnabled: true
    property bool flightMode: false
    property string wifiIface: ""
    property string activeIface: ""
    property var activeWifi: null
    property var networks: []
    property var vpns: []
    property bool busy: false
    property string statusText: ""
    property string errorText: ""

    property string pendingSsid: ""
    property string pendingSecurity: ""
    property string pendingConName: ""
    property string forgetConfirmCon: ""
    property bool inputFocused: false

    // QR
    property var qrMatrix: []
    property string qrLabel: ""
    property string qrError: ""
    property bool qrLoading: false

    // Телеметрия RX/TX
    property real prevRx: -1
    property real prevTx: -1
    property real prevSampleMs: 0
    property real rxBps: 0
    property real txBps: 0
    property var rxHist: []
    property var txHist: []
    property real _curRxRaw: -1
    property real _curTxRaw: -1
    property int _statsLoadedMask: 0
    property real _histMaxV: 1024

    // Быстрый док: Bluetooth + Audio + Panic VPN
    property var dockBtDevice: null
    property var dockSinks: []
    property var dockActiveSink: null
    property int dockVol: 72
    property bool _dockVolDragging: false
    property bool panicArmed: false

    property string _pendingHelperStdin: ""
    property string _pendingQrStdin: ""

    visible: overlayVisible || winOpacityAnim.running || winBox.opacity > 0.01
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-network"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    function fmtRate(bytesPerSec: real): string {
        if (bytesPerSec >= 1048576) return (bytesPerSec / 1048576.0).toFixed(1) + " MB/s";
        if (bytesPerSec >= 1024) return Math.round(bytesPerSec / 1024.0) + " KB/s";
        return Math.round(bytesPerSec) + " B/s";
    }

    function setStatusMsg(msg: string): void {
        statusText = msg;
        if (msg !== "") statusClearTimer.restart();
        else statusClearTimer.stop();
    }

    function armForget(conName: string): void {
        forgetConfirmCon = conName;
        if (conName !== "") forgetResetTimer.restart();
        else forgetResetTimer.stop();
    }

    function openTab(idx: int): void {
        const target = (idx === 1 || idx === 2) ? idx : 0;
        if (!overlayVisible) {
            _prevTab = target;
            _curTab = target;
            _tabAnimRunning = false;
            _tabUnfurl = 1.0;
            _bookmarkPop = 1.0;
            mainTab = target;
            if (mainTab === 1) _btTabLoaded = true;
            if (mainTab === 2) _vpnTabLoaded = true;
            overlayVisible = true;
            animShown = true;
            errorText = "";
            armForget("");
            openRefreshTimer.restart();
            Qt.callLater(() => { if (root.overlayVisible) keyCatcher.forceActiveFocus(); });
        } else {
            mainTab = target;
        }
    }

    function open(): void { openTab(0); }
    function toggle(): void { toggleTab(0); }
    function toggleTab(idx: int): void {
        const target = (idx === 1 || idx === 2) ? idx : 0;
        if (overlayVisible && mainTab === target) close();
        else openTab(target);
    }

    function close(): void {
        openRefreshTimer.stop();
        statusClearTimer.stop();
        forgetResetTimer.stop();
        panicResetTimer.stop();
        sparkTimer.stop();
        tabRevealAnim.stop();
        _tabAnimRunning = false;
        _tabUnfurl = 1.0;
        _bookmarkPop = 1.0;
        panicArmed = false;
        overlayVisible = false;
        animShown = false;
        pendingSsid = "";
        inputFocused = false;
        armForget("");
    }

    onMainTabChanged: {
        if (mainTab === 1) _btTabLoaded = true;
        else if (mainTab === 2) _vpnTabLoaded = true;

        if (!overlayVisible || !allowAnims || mainTab === _curTab) {
            _prevTab = mainTab;
            _curTab = mainTab;
            _tabAnimRunning = false;
            _tabUnfurl = 1.0;
            _bookmarkPop = 1.0;
            return;
        }

        _prevTab = _curTab;
        _curTab = mainTab;
        tabRevealAnim.stop();
        _tabAnimRunning = true;
        _tabUnfurl = 0.0;
        _bookmarkPop = 0.0;
        tabRevealAnim.start();
    }

    ParallelAnimation {
        id: tabRevealAnim
        onFinished: {
            root._tabAnimRunning = false;
            root._tabUnfurl = 1.0;
            root._bookmarkPop = 1.0;
        }
        NumberAnimation {
            target: root
            property: "_tabUnfurl"
            from: 0.0
            to: 1.0
            duration: root.d(320)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "_bookmarkPop"
            from: 0.0
            to: 1.0
            duration: root.d(420)
            easing.type: Easing.OutBack
            easing.overshoot: 1.35
        }
    }

    function applyState(data: var): void {
        if (!data) return;
        nmcliOk = data.nmcliOk !== undefined ? !!data.nmcliOk : nmcliOk;
        wifiEnabled = !!data.wifiEnabled;
        flightMode = !!data.flightMode;
        wifiIface = data.wifiIface || "";
        activeIface = data.activeIface || data.wifiIface || "";
        activeWifi = data.activeWifi || null;
        if (Array.isArray(data.networks)) {
            networks = data.networks;
            if (selectedIdx >= networks.length) selectedIdx = Math.max(0, networks.length - 1);
        }
        if (Array.isArray(data.vpns)) vpns = data.vpns;
        if (data.message) setStatusMsg(String(data.message));
        errorText = data.error ? String(data.error) : "";
    }

    function _execHelper(args: var, stdinObj: var): void {
        busy = true;
        const hasStdin = (stdinObj !== null && stdinObj !== undefined);
        _pendingHelperStdin = hasStdin ? (JSON.stringify(stdinObj) + "\n") : "";
        helperProc.command = [root.helperPath].concat(args);
        helperProc.stdinEnabled = hasStdin;
        helperProc.running = true;
    }

    function runHelper(args: var, stdinObj: var): void {
        if (busy) return;
        _execHelper(args, stdinObj);
    }

    function refreshStatus(): void { runHelper(["status"], null); }
    function rescanWifi(): void { setStatusMsg("Scanning networks…"); runHelper(["rescan"], null); }

    function connectNetwork(net: var): void {
        if (!net) return;
        if (net.active) {
            runHelper(["disconnect", net.conName || root.wifiIface], null);
            return;
        }
        if (net.saved || !net.secured) {
            setStatusMsg("Connecting to " + net.ssid + "…");
            runHelper(["connect-stdin"], {
                ssid: net.ssid, password: "", security: net.security,
                saved: net.saved, conName: net.conName || net.ssid
            });
        } else {
            pendingSsid = net.ssid;
            pendingSecurity = net.security;
            pendingConName = net.conName || net.ssid;
        }
    }

    function submitPassword(pw: string): void {
        if (pendingSsid === "" || pw.length === 0) return;
        const payload = {
            ssid: pendingSsid, password: pw, security: pendingSecurity,
            saved: false, conName: pendingConName
        };
        pendingSsid = "";
        inputFocused = false;
        setStatusMsg("Connecting securely…");
        runHelper(["connect-stdin"], payload);
        keyCatcher.forceActiveFocus();
    }

    function runQrRequest(payload: var): void {
        if (qrProc.running) qrProc.running = false;
        qrLoading = true;
        qrError = "";
        _pendingQrStdin = JSON.stringify(payload) + "\n";
        qrProc.stdinEnabled = true;
        qrProc.running = true;
    }

    function refreshDockAudio(): void {
        if (btDockProc.running) return;
        btDockProc.command = [root.btHelperPath, "status"];
        btDockProc.running = true;
    }

    function dockSwitchSink(sink: var): void {
        if (!sink || sink.isDefault) return;
        if (btDockActProc.running) btDockActProc.running = false;
        btDockActProc.command = [root.btHelperPath, "set-sink", String(sink.id), "--audio-only"];
        btDockActProc.running = true;
    }

    function dockSetVolume(pct: real): void {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        dockVol = clamped;
        if (btDockActProc.running) btDockActProc.running = false;
        btDockActProc.command = [root.btHelperPath, "set-volume", String(clamped), "--audio-only"];
        btDockActProc.running = true;
    }

    function triggerPanicKill(): void {
        if (!panicArmed) {
            panicArmed = true;
            panicResetTimer.restart();
            return;
        }
        panicResetTimer.stop();
        panicArmed = false;
        setStatusMsg("Executing PANIC: KILL ALL VPN…");
        if (helperProc.running) helperProc.running = false;
        _execHelper(["--vpn-panic-kill"], null);
    }

    function commitNetSample(): void {
        const now = Date.now();
        if (_curRxRaw < 0 || _curTxRaw < 0) return;
        if (prevRx >= 0 && prevSampleMs > 0) {
            const dt = Math.max(0.25, (now - prevSampleMs) / 1000.0);
            rxBps = Math.max(0, (_curRxRaw - prevRx) / dt);
            txBps = Math.max(0, (_curTxRaw - prevTx) / dt);
            let rH = rxHist;
            let tH = txHist;
            if (rH.length >= 24) { rH.shift(); tH.shift(); }
            rH.push(rxBps);
            tH.push(txBps);
            let mv = 1024;
            for (let i = 0; i < rH.length; i++) {
                if (rH[i] > mv) mv = rH[i];
                if (tH[i] > mv) mv = tH[i];
            }
            _histMaxV = mv;
            rxHist = rH;
            txHist = tH;
            if (overlayVisible && rH.length >= 2) root.sparkUpdated();
        }
        prevRx = _curRxRaw;
        prevTx = _curTxRaw;
        prevSampleMs = now;
    }

    // Процессы
    Process {
        id: helperProc
        onStarted: {
            if (root._pendingHelperStdin !== "") {
                write(root._pendingHelperStdin);
                root._pendingHelperStdin = "";
                stdinEnabled = false;
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.applyState(JSON.parse((text || "").trim() || "{}")); }
                catch (e) { root.errorText = "Helper parse error"; }
            }
        }
        onRunningChanged: if (!running) root.busy = false
    }

    Process {
        id: qrProc
        command: [root.helperPath, "qr-stdin"]
        stdinEnabled: true
        onStarted: {
            if (root._pendingQrStdin !== "") { write(root._pendingQrStdin); root._pendingQrStdin = ""; }
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse((text || "").trim() || "{}");
                    if (res.ok && Array.isArray(res.matrix)) {
                        root.qrMatrix = res.matrix;
                        root.qrLabel = res.ssid + " · " + res.auth;
                        root.qrError = "";
                    } else {
                        root.qrMatrix = [];
                        root.qrError = res.error || "QR failed";
                    }
                } catch (e) { root.qrError = "QR parse error"; }
            }
        }
        onRunningChanged: if (!running) root.qrLoading = false
    }

    Process {
        id: btDockProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((text || "").trim() || "{}");
                    if (Array.isArray(d.devices)) {
                        let found = null;
                        for (let i = 0; i < d.devices.length; i++) {
                            if (d.devices[i] && d.devices[i].connected) { found = d.devices[i]; break; }
                        }
                        root.dockBtDevice = found;
                    }
                    if (Array.isArray(d.sinks)) root.dockSinks = d.sinks.slice(0, 3);
                    if (d.activeSink) {
                        root.dockActiveSink = d.activeSink;
                        if (!root._dockVolDragging) root.dockVol = Math.min(100, Number(d.activeSink.volume) || 0);
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: btDockActProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((text || "").trim() || "{}");
                    if (Array.isArray(d.sinks)) root.dockSinks = d.sinks.slice(0, 3);
                    if (d.activeSink) {
                        root.dockActiveSink = d.activeSink;
                        if (!root._dockVolDragging) root.dockVol = Math.min(100, Number(d.activeSink.volume) || 0);
                    }
                } catch (e) {}
            }
        }
    }

    // Таймеры и чтение /sys/class/net
    Timer {
        id: openRefreshTimer; interval: 90; repeat: false
        onTriggered: if (root.overlayVisible) { root.refreshStatus(); root.refreshDockAudio(); }
    }
    Timer { id: statusClearTimer; interval: 3200; repeat: false; onTriggered: root.statusText = "" }
    Timer { id: forgetResetTimer; interval: 3500; repeat: false; onTriggered: root.forgetConfirmCon = "" }
    Timer { id: panicResetTimer; interval: 3500; repeat: false; onTriggered: root.panicArmed = false }

    FileView {
        id: rxFile
        path: (root.overlayVisible && root.activeIface !== "") ? ("/sys/class/net/" + root.activeIface + "/statistics/rx_bytes") : ""
        blockLoading: false
        onLoaded: {
            const v = parseFloat((text() || "").trim());
            if (!isNaN(v)) {
                root._curRxRaw = v; root._statsLoadedMask |= 1;
                if (root._statsLoadedMask === 3) { root._statsLoadedMask = 0; root.commitNetSample(); }
            }
        }
    }
    FileView {
        id: txFile
        path: (root.overlayVisible && root.activeIface !== "") ? ("/sys/class/net/" + root.activeIface + "/statistics/tx_bytes") : ""
        blockLoading: false
        onLoaded: {
            const v = parseFloat((text() || "").trim());
            if (!isNaN(v)) {
                root._curTxRaw = v; root._statsLoadedMask |= 2;
                if (root._statsLoadedMask === 3) { root._statsLoadedMask = 0; root.commitNetSample(); }
            }
        }
    }
    Timer {
        id: sparkTimer; interval: 1000; repeat: true; triggeredOnStart: true
        running: root.overlayVisible && root.activeIface !== ""
        onTriggered: { root._statsLoadedMask = 0; rxFile.reload(); txFile.reload(); }
    }

    onActiveIfaceChanged: {
        prevRx = -1; prevTx = -1; prevSampleMs = 0;
        _curRxRaw = -1; _curTxRaw = -1; _statsLoadedMask = 0;
        rxHist = []; txHist = []; _histMaxV = 1024;
    }

    Component.onDestruction: {
        openRefreshTimer.stop();
        statusClearTimer.stop();
        forgetResetTimer.stop();
        panicResetTimer.stop();
        sparkTimer.stop();
        tabRevealAnim.stop();
        helperProc.running = false;
        qrProc.running = false;
        btDockProc.running = false;
        btDockActProc.running = false;
    }

    // Клавиатура и корневой контейнер
    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: {
            if (root.pendingSsid !== "") {
                root.pendingSsid = "";
                root.inputFocused = false;
            } else if (wifiPanel.qrModalOpen) {
                wifiPanel.qrModalOpen = false;
            } else if (root.forgetConfirmCon !== "") {
                root.armForget("");
            } else if (root.panicArmed) {
                root.panicArmed = false;
            } else {
                root.close();
            }
        }
        Keys.onPressed: (event) => {
            if (root.inputFocused) return;
            if (event.key === Qt.Key_R) {
                if (root.mainTab === 0) {
                    root.rescanWifi();
                } else if (root.mainTab === 1 && bluetoothTabLoader.item) {
                    const bt = bluetoothTabLoader.item as BluetoothTab_UX;
                    if (bt) bt.startScan();
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_1) {
                root.mainTab = 0; event.accepted = true;
            } else if (event.key === Qt.Key_2) {
                root.mainTab = 1; event.accepted = true;
            } else if (event.key === Qt.Key_3) {
                root.mainTab = 2; event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                root.mainTab = (root.mainTab + 1) % 3; event.accepted = true;
            } else if (event.key === Qt.Key_Backtab) {
                root.mainTab = (root.mainTab + 2) % 3; event.accepted = true;
            } else if ((event.key === Qt.Key_J || event.key === Qt.Key_Down) && root.mainTab === 0 && root.networks.length > 0) {
                root.selectedIdx = Math.min(root.networks.length - 1, root.selectedIdx + 1);
                root.scrollWifiRequested(root.selectedIdx);
                event.accepted = true;
            } else if ((event.key === Qt.Key_K || event.key === Qt.Key_Up) && root.mainTab === 0 && root.networks.length > 0) {
                root.selectedIdx = Math.max(0, root.selectedIdx - 1);
                root.scrollWifiRequested(root.selectedIdx);
                event.accepted = true;
            } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.mainTab === 0 && root.networks[root.selectedIdx]) {
                root.connectNetwork(root.networks[root.selectedIdx]);
                event.accepted = true;
            }
        }

        // Подложка на случай анимации появления
        Rectangle {
            anchors.fill: parent
            color: root.cBackdrop
            opacity: winBox.opacity
        }

        // Основное полноэкранное окно в деревянной рамке
        Item {
            id: winBox
            anchors.fill: parent

            opacity: root.animShown ? 1.0 : 0.0
            scale: root.animShown ? 1.0 : 0.985
            Behavior on opacity { NumberAnimation { id: winOpacityAnim; duration: root.d(170); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: root.d(200); easing.type: Easing.OutCubic } }

            MouseArea { anchors.fill: parent }

            WindmillFrame_UI {
                anchors.fill: parent
                frameThickness: 12
                headerSplitY: 224
                outerRadius: 0
                showPixelLeaves: true
                z: 0
            }

            // Пиксельная кнопка закрытия (справа вверху, мимо листьев)
            Item {
                id: closeBtn
                width: 28
                height: 28
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 28
                anchors.rightMargin: 32
                z: 10

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: closeMa.pressed ? 2 : 0
                    radius: 0
                    color: closeMa.containsMouse ? "#C94E3C" : "#8B5A2B"
                    border.width: 2
                    border.color: "#2C180B"

                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        anchors.margins: 2; height: 2
                        color: closeMa.containsMouse ? "#EB8070" : "#B47B42"
                    }
                    Rectangle {
                        visible: !closeMa.pressed
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        anchors.margins: 2; height: 2
                        color: closeMa.containsMouse ? "#802418" : "#5C3717"
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        textFormat: Text.PlainText
                        renderType: Text.QtRendering
                        font.family: root.fMono
                        font.pixelSize: 12
                        font.bold: true
                        color: "#FFF8E6"
                    }
                }

                MouseArea {
                    id: closeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.close()
                }
            }

            // Внутренняя область окна
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 0
                z: 2

                // 1. Шапка с мельницами и вкладками
                WindmillBanner_UI {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 212
                    mainTab: root.mainTab
                    allowAnims: root.allowAnims
                    windSpeedFactor: 1.0 + Math.min(2.5, (root.rxBps + root.txBps) / 1048576.0)
                    onTabSelected: (idx) => root.mainTab = idx
                }

                // 2. Нижняя двухколоночная область
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 8
                    spacing: 10

                    // Левая панель телеметрии
                    WindmillTelemetry_UI {
                        Layout.preferredWidth: Math.round(Math.min(300, Math.max(256, winBox.width * 0.21)))
                        Layout.fillHeight: true
                        host: root
                    }

                    // Правая пергаментная панель (контент вкладок + нижний пиксельный док)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 0
                        color: "#F5E9CE"
                        border.width: 2
                        border.color: "#4A2E17"

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 0
                            color: "transparent"
                            border.width: 1
                            border.color: "#C9B38B"
                        }

                        // Небольшой торчащий корешок активной закладки сверху (не перекрывает кнопки)
                        Rectangle {
                            anchors.top: parent.top
                            anchors.topMargin: 2
                            anchors.right: parent.right
                            anchors.rightMargin: 24
                            width: 28
                            height: Math.round(8 + 2 * Math.max(0, Math.min(1.5, root._bookmarkPop)))
                            radius: 0
                            color: root._tabColor(root.mainTab)
                            border.width: 1
                            border.color: "#2E1A0C"
                            z: 4

                            Rectangle {
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                anchors.margins: 1; height: 2
                                color: root._tabColorLight(root.mainTab)
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 10

                            // Область активной вкладки с анимацией раскрытия в виде закладки
                            Item {
                                id: tabStage
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true

                                // 0: Network (Wi-Fi)
                                Item {
                                    id: wifiWrap
                                    readonly property bool isIncoming: root._tabAnimRunning && root.mainTab === 0
                                    readonly property bool isOutgoing: root._tabAnimRunning && root._prevTab === 0
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    height: isIncoming ? Math.round(tabStage.height * root._tabUnfurl) : tabStage.height
                                    visible: root.mainTab === 0 || isOutgoing
                                    z: root.mainTab === 0 ? 2 : (isOutgoing ? 1 : 0)
                                    clip: isIncoming

                                    Rectangle {
                                        visible: wifiWrap.isIncoming
                                        width: tabStage.width
                                        height: tabStage.height
                                        color: "#F5E9CE"
                                    }

                                    WindmillWifiPanel_UI {
                                        id: wifiPanel
                                        width: tabStage.width
                                        height: tabStage.height
                                        y: wifiWrap.isIncoming ? Math.round((1.0 - root._tabUnfurl) * -18) : 0
                                        host: root
                                    }
                                }

                                // 1: Bluetooth
                                Item {
                                    id: btWrap
                                    readonly property bool isIncoming: root._tabAnimRunning && root.mainTab === 1
                                    readonly property bool isOutgoing: root._tabAnimRunning && root._prevTab === 1
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    height: isIncoming ? Math.round(tabStage.height * root._tabUnfurl) : tabStage.height
                                    visible: root.mainTab === 1 || isOutgoing
                                    z: root.mainTab === 1 ? 2 : (isOutgoing ? 1 : 0)
                                    clip: isIncoming

                                    Rectangle {
                                        visible: btWrap.isIncoming
                                        width: tabStage.width
                                        height: tabStage.height
                                        color: "#F5E9CE"
                                    }

                                    Loader {
                                        id: bluetoothTabLoader
                                        width: tabStage.width
                                        height: tabStage.height
                                        y: btWrap.isIncoming ? Math.round((1.0 - root._tabUnfurl) * -18) : 0
                                        active: root.overlayVisible && (root.mainTab === 1 || root._btTabLoaded || btWrap.isOutgoing)
                                        sourceComponent: Component {
                                            BluetoothTab_UX {
                                                host: root
                                                tabActive: root.overlayVisible && root.mainTab === 1
                                            }
                                        }
                                    }
                                }

                                // 2: VPN Hub
                                Item {
                                    id: vpnWrap
                                    readonly property bool isIncoming: root._tabAnimRunning && root.mainTab === 2
                                    readonly property bool isOutgoing: root._tabAnimRunning && root._prevTab === 2
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    height: isIncoming ? Math.round(tabStage.height * root._tabUnfurl) : tabStage.height
                                    visible: root.mainTab === 2 || isOutgoing
                                    z: root.mainTab === 2 ? 2 : (isOutgoing ? 1 : 0)
                                    clip: isIncoming

                                    Rectangle {
                                        visible: vpnWrap.isIncoming
                                        width: tabStage.width
                                        height: tabStage.height
                                        color: "#F5E9CE"
                                    }

                                    Loader {
                                        width: tabStage.width
                                        height: tabStage.height
                                        y: vpnWrap.isIncoming ? Math.round((1.0 - root._tabUnfurl) * -18) : 0
                                        active: root.overlayVisible && (root.mainTab === 2 || root._vpnTabLoaded || vpnWrap.isOutgoing)
                                        sourceComponent: Component {
                                            VpnHubTab_UI {
                                                host: root
                                                tabActive: root.overlayVisible && root.mainTab === 2
                                            }
                                        }
                                    }
                                }

                                // Скользящий край закладки с пиксельным хвостом при переключении вкладок
                                Item {
                                    visible: root._tabAnimRunning
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    y: Math.round(tabStage.height * root._tabUnfurl) - 4
                                    height: 6
                                    z: 6

                                    // Тень под раскрывающейся страницей
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.bottom
                                        height: 6
                                        color: Qt.rgba(0.18, 0.11, 0.05, 0.22 * (1.0 - root._tabUnfurl))
                                    }

                                    // Цветная кромка ленты закладки
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 0
                                        color: root._tabColor(root.mainTab)
                                        border.width: 1
                                        border.color: "#2E1A0C"
                                        opacity: 1.0 - Math.max(0, (root._tabUnfurl - 0.82) / 0.18)

                                        Rectangle {
                                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                            anchors.margins: 1; height: 1
                                            color: root._tabColorLight(root.mainTab)
                                        }
                                    }

                                    // Пиксельный язычок закладки (ласточкин хвост)
                                    Canvas {
                                        id: bookmarkTail
                                        width: 28
                                        height: 30
                                        anchors.right: parent.right
                                        anchors.rightMargin: 12
                                        anchors.top: parent.top
                                        anchors.topMargin: -2
                                        antialiasing: false
                                        property color fillCol: root._tabColor(root.mainTab)
                                        onFillColChanged: requestPaint()
                                        Component.onCompleted: requestPaint()

                                        onPaint: {
                                            const ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            const px = 2;
                                            const w = Math.floor(width / px);
                                            const h = Math.floor(height / px);
                                            for (let y = 0; y < h; y++) {
                                                for (let x = 0; x < w; x++) {
                                                    const dy = y - (h - 5);
                                                    if (dy > 0) {
                                                        const distFromCenter = Math.abs(x - (w - 1) / 2);
                                                        if (distFromCenter < dy * 1.15) continue;
                                                    }
                                                    const isEdge = (
                                                        x === 0 || x === w - 1 || y === 0 || y === h - 1 ||
                                                        (dy >= 0 && Math.abs(x - (w - 1) / 2) < (dy + 1) * 1.15)
                                                    );
                                                    if (isEdge) {
                                                        ctx.fillStyle = "#2E1A0C";
                                                    } else if (x === 1 || x === 2) {
                                                        ctx.fillStyle = Qt.lighter(fillCol, 1.25).toString();
                                                    } else if (x === w - 2) {
                                                        ctx.fillStyle = Qt.darker(fillCol, 1.28).toString();
                                                    } else {
                                                        ctx.fillStyle = fillCol.toString();
                                                    }
                                                    ctx.fillRect(x * px, y * px, px, px);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // 3. Нижний док в пиксельном стиле (Bluetooth + Аудиовыходы + Громкость + PANIC KILL ALL VPN)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 58
                                radius: 0
                                color: "#E9D6B0"
                                border.width: 2
                                border.color: "#4A2E17"

                                // Верхняя светлая и нижняя тёмная пиксельная фаска панели
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                    anchors.margins: 2; height: 2; color: "#F8EED8"
                                }
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                    anchors.margins: 2; height: 2; color: "#C4AC82"
                                }

                                // Угловые пиксельные точки-заклёпки
                                Rectangle { x: 4; y: 4; width: 2; height: 2; color: "#8B5A2B" }
                                Rectangle { x: parent.width - 6; y: 4; width: 2; height: 2; color: "#8B5A2B" }
                                Rectangle { x: 4; y: parent.height - 6; width: 2; height: 2; color: "#8B5A2B" }
                                Rectangle { x: parent.width - 6; y: parent.height - 6; width: 2; height: 2; color: "#8B5A2B" }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    // Карточка подключённого Bluetooth-устройства
                                    Item {
                                        Layout.preferredHeight: 40
                                        Layout.preferredWidth: 196

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.topMargin: btCardMa.pressed ? 2 : 0
                                            radius: 0
                                            color: btCardMa.containsMouse ? "#FFF7E3" : "#F8EED8"
                                            border.width: 2
                                            border.color: "#4A2E17"

                                            Rectangle {
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                anchors.margins: 2; height: 2; color: "#FFFDF5"
                                            }
                                            Rectangle {
                                                visible: !btCardMa.pressed
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                                anchors.margins: 2; height: 2; color: "#D3BE97"
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 7
                                                anchors.rightMargin: 8
                                                spacing: 8

                                                // Пиксельный значок-щит Bluetooth
                                                Rectangle {
                                                    Layout.preferredWidth: 26
                                                    Layout.preferredHeight: 26
                                                    radius: 0
                                                    color: root.dockBtDevice ? "#4679B5" : "#DFCFAF"
                                                    border.width: 2
                                                    border.color: root.dockBtDevice ? "#294F7A" : "#6B4E2E"

                                                    Rectangle {
                                                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                        anchors.margins: 2; height: 2
                                                        color: root.dockBtDevice ? "#78AFE6" : "#F5E9CE"
                                                    }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰂯"
                                                        textFormat: Text.PlainText
                                                        renderType: Text.QtRendering
                                                        font.family: root.fMono
                                                        font.pixelSize: 13
                                                        color: root.dockBtDevice ? "#FFFDF5" : "#4A311B"
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 2

                                                    Text {
                                                        Layout.fillWidth: true
                                                        elide: Text.ElideRight
                                                        text: root.dockBtDevice ? root.dockBtDevice.name : "Bluetooth"
                                                        textFormat: Text.PlainText
                                                        renderType: Text.QtRendering
                                                        font.family: root.fDisplay
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                        color: "#2E1A0C"
                                                    }

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 5

                                                        Text {
                                                            Layout.fillWidth: true
                                                            elide: Text.ElideRight
                                                            text: root.dockBtDevice
                                                                  ? ((root.dockBtDevice.battery !== undefined && root.dockBtDevice.battery !== null
                                                                      ? (root.dockBtDevice.battery + "% · ") : "") + "CONNECTED")
                                                                  : "NO DEVICE"
                                                            textFormat: Text.PlainText
                                                            renderType: Text.QtRendering
                                                            font.family: root.fMono
                                                            font.pixelSize: 9
                                                            font.bold: root.dockBtDevice !== null
                                                            color: root.dockBtDevice ? "#538632" : "#7A6344"
                                                        }

                                                        // Мини пиксель-бар батареи
                                                        Row {
                                                            visible: Boolean(root.dockBtDevice && root.dockBtDevice.battery !== undefined && root.dockBtDevice.battery !== null)
                                                            spacing: 0
                                                            Rectangle {
                                                                width: 20; height: 7; radius: 0
                                                                color: "#D3BE97"; border.width: 1; border.color: "#2E1A0C"
                                                                Rectangle {
                                                                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                                                    anchors.margins: 1
                                                                    width: {
                                                                        const b = root.dockBtDevice ? Number(root.dockBtDevice.battery || 0) : 0;
                                                                        return Math.round((Math.max(0, Math.min(100, b)) / 100) * 18 / 2) * 2;
                                                                    }
                                                                    color: (root.dockBtDevice && Number(root.dockBtDevice.battery) <= 20) ? "#BA3B2C" : "#6D9C48"
                                                                }
                                                            }
                                                            Rectangle {
                                                                width: 2; height: 3; anchors.verticalCenter: parent.verticalCenter
                                                                color: "#2E1A0C"
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: btCardMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.mainTab = 1
                                        }
                                    }

                                    // Пиксельные кнопки аудиовыходов
                                    Row {
                                        spacing: 6
                                        Repeater {
                                            model: root.dockSinks
                                            delegate: Item {
                                                id: sinkBtn
                                                required property var modelData
                                                readonly property bool isDef: Boolean(sinkBtn.modelData && sinkBtn.modelData.isDefault)
                                                height: 32
                                                width: Math.min(winBox.width >= 1200 ? 156 : 108, Math.ceil(sinkLbl.implicitWidth) + 22)

                                                Rectangle {
                                                    anchors.fill: parent
                                                    anchors.topMargin: sinkMa.pressed ? 2 : 0
                                                    radius: 0
                                                    color: sinkBtn.isDef
                                                           ? "#4A81BC"
                                                           : (sinkMa.containsMouse ? "#FAF0D7" : "#F3E5C4")
                                                    border.width: 2
                                                    border.color: sinkBtn.isDef ? "#234469" : "#4A2E17"

                                                    Rectangle {
                                                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                        anchors.margins: 2; height: 2
                                                        color: sinkBtn.isDef ? "#7FB2E6" : "#FFF8E6"
                                                    }
                                                    Rectangle {
                                                        visible: !sinkMa.pressed
                                                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                                        anchors.margins: 2; height: 3
                                                        color: sinkBtn.isDef ? "#2E5A8A" : "#C9B38B"
                                                    }

                                                    Text {
                                                        id: sinkLbl
                                                        anchors.centerIn: parent
                                                        anchors.verticalCenterOffset: sinkMa.pressed ? 0 : -1
                                                        width: parent.width - 14
                                                        horizontalAlignment: Text.AlignHCenter
                                                        elide: Text.ElideRight
                                                        text: sinkBtn.modelData ? sinkBtn.modelData.name : ""
                                                        textFormat: Text.PlainText
                                                        renderType: Text.QtRendering
                                                        font.family: root.fDisplay
                                                        font.pixelSize: 10
                                                        font.bold: true
                                                        color: sinkBtn.isDef ? "#FFFDF5" : "#36200F"
                                                    }
                                                }

                                                MouseArea {
                                                    id: sinkMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.dockSwitchSink(sinkBtn.modelData)
                                                }
                                            }
                                        }
                                    }

                                    // Сегментированный пиксельный ползунок громкости
                                    Slider {
                                        id: dockVolSlider
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 80
                                        Layout.preferredHeight: 24
                                        from: 0; to: 100; stepSize: 1
                                        value: root.dockVol
                                        onPressedChanged: {
                                            root._dockVolDragging = pressed;
                                            if (!pressed) root.dockSetVolume(value);
                                        }
                                        onMoved: root.dockVol = Math.round(value)

                                        background: Rectangle {
                                            x: dockVolSlider.leftPadding
                                            y: Math.round(dockVolSlider.topPadding + dockVolSlider.availableHeight / 2 - height / 2)
                                            width: dockVolSlider.availableWidth
                                            height: 12
                                            radius: 0
                                            color: "#CBB58B"
                                            border.width: 2
                                            border.color: "#3A2210"

                                            // Внутренняя верхняя тень канавки
                                            Rectangle {
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                anchors.margins: 2; height: 2
                                                color: "#9F8862"
                                            }

                                            // Заполненная пиксельная полоса (кратна 2 px)
                                            Rectangle {
                                                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                                anchors.margins: 2
                                                width: Math.max(0, Math.round(dockVolSlider.visualPosition * (parent.width - 4) / 2) * 2)
                                                radius: 0
                                                color: "#D89436"

                                                Rectangle {
                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                    height: 2; color: "#F2C16B"
                                                }
                                            }

                                            // Деления шкалы каждые 10%
                                            Repeater {
                                                model: 9
                                                delegate: Rectangle {
                                                    required property int index
                                                    x: Math.round((index + 1) * parent.width / 10)
                                                    y: 2
                                                    width: 1
                                                    height: parent.height - 4
                                                    color: Qt.rgba(0.23, 0.13, 0.06, 0.32)
                                                }
                                            }
                                        }

                                        handle: Rectangle {
                                            x: Math.round(dockVolSlider.leftPadding + dockVolSlider.visualPosition * (dockVolSlider.availableWidth - width))
                                            y: Math.round(dockVolSlider.topPadding + dockVolSlider.availableHeight / 2 - height / 2)
                                            width: 12
                                            height: 20
                                            radius: 0
                                            color: "#8C5A2B"
                                            border.width: 2
                                            border.color: "#2C180B"

                                            Rectangle {
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                anchors.margins: 2; height: 2; color: "#C2854B"
                                            }
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 4; height: 6; color: "#E6B454"
                                                border.width: 1; border.color: "#3A2210"
                                            }
                                        }
                                    }

                                    // Пиксельный счётчик процентов громкости
                                    Rectangle {
                                        Layout.preferredWidth: 46
                                        Layout.preferredHeight: 28
                                        radius: 0
                                        color: "#F8EED8"
                                        border.width: 2
                                        border.color: "#4A2E17"

                                        Rectangle {
                                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                            anchors.margins: 2; height: 2; color: "#FFFDF5"
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: root.dockVol + "%"
                                            textFormat: Text.PlainText
                                            renderType: Text.QtRendering
                                            font.family: root.fMono
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: "#3A2311"
                                        }
                                    }

                                    // Пиксельная кнопка PANIC: KILL ALL VPN
                                    Item {
                                        Layout.preferredHeight: 36
                                        Layout.preferredWidth: Math.ceil(panicRow.implicitWidth) + 28

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.topMargin: panicMa.pressed ? 2 : 0
                                            radius: 0
                                            color: root.panicArmed ? "#D43B29" : (panicMa.containsMouse ? "#CC4535" : "#BA3B2C")
                                            border.width: 2
                                            border.color: root.panicArmed ? "#FFF4D6" : "#4A110B"

                                            Rectangle {
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                                anchors.margins: 2; height: 2
                                                color: "#E87061"
                                            }
                                            Rectangle {
                                                visible: !panicMa.pressed
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                                anchors.margins: 2; height: 3
                                                color: "#7E2118"
                                            }

                                            Row {
                                                id: panicRow
                                                anchors.centerIn: parent
                                                anchors.verticalCenterOffset: panicMa.pressed ? 0 : -1
                                                spacing: 7

                                                Rectangle {
                                                    width: 18; height: 18; radius: 0
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    color: "#7E2118"
                                                    border.width: 1
                                                    border.color: "#FFF4D6"

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰀨"
                                                        textFormat: Text.PlainText
                                                        renderType: Text.QtRendering
                                                        font.family: root.fMono
                                                        font.pixelSize: 10
                                                        color: "#FFFDF5"
                                                    }
                                                }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: root.panicArmed ? "CONFIRM KILL ALL" : "PANIC: KILL ALL VPN"
                                                    textFormat: Text.PlainText
                                                    renderType: Text.QtRendering
                                                    font.family: root.fDisplay
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    color: "#FFFDF5"
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: panicMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.triggerPanicKill()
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
}