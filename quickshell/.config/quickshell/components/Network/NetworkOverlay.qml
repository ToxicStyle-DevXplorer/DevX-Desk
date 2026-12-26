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

    // IPC: quickshell ipc call network toggle | open | close
    //      quickshell ipc call blueteeth toggle | open | close
    property bool overlayVisible: false
    property bool animShown: false
    property int mainTab: 0             // 0 = Network, 1 = Bluetooth, 2 = VPN Hub
    property int currentTab: 0          // 0 = Wi-Fi, 1 = VPN & USB, 2 = QR Share
    property int selectedIdx: 0
    property bool _netTabLoaded: false
    property bool _btTabLoaded: false
    property bool _vpnTabLoaded: false

    signal sparkUpdated()
    signal scrollWifiRequested(int idx)

    readonly property bool allowAnims: !Theme.uiPerfMode && !Theme.uiReduceMotion

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/network_helper").toString().replace(/^file:\/\//, "")
    )
    readonly property var emptyList: []
    readonly property var mainTabMeta: [
        { idx: 0, icon: "󰤨", title: "Network" },
        { idx: 1, icon: "󰂯", title: "Bluetooth" },
        { idx: 2, icon: "󰦝", title: "VPN Hub" }
    ]
    readonly property var tabMeta: [
        { idx: 0, title: "Wi-Fi" },
        { idx: 1, title: "VPN & USB" },
        { idx: 2, title: "QR Share" }
    ]

    // Theme tokens (with per-component override)
    property var sty: Theme.resolveStyle("network")
    Connections {
        target: Theme
        function onComponentOverrideChanged(id: string): void {
            if (id === "" || id === "network") root.sty = Theme.resolveStyle("network");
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
    readonly property color cBorderActive: sty.borderActive
    readonly property color cDanger: sty.danger
    readonly property color cSuccess: sty.success
    readonly property color cWarning: sty.warning
    readonly property color cInfo: sty.info
    readonly property string fDisplay: sty.fontDisplay
    readonly property string fMono: sty.fontMono

    // Кэшированные полупрозрачные цвета, радиусы и шрифты
    readonly property color cBackdrop: Qt.alpha("#000000", isDark ? 0.48 : 0.24)
    readonly property color cPanelBg: Qt.alpha(cBg, sty.solid ? 1.0 : Math.max(0.84, sty.alpha))
    readonly property color cAccent14: Qt.alpha(cAccent, 0.14)
    readonly property color cAccent40: Qt.alpha(cAccent, 0.40)
    readonly property color cDanger14: Qt.alpha(cDanger, 0.14)
    readonly property color cDanger40: Qt.alpha(cDanger, 0.40)
    readonly property color cInfo12: Qt.alpha(cInfo, 0.12)
    readonly property color cInfo16: Qt.alpha(cInfo, 0.16)
    readonly property color cSuccess12: Qt.alpha(cSuccess, 0.12)
    readonly property color cSuccess18: Qt.alpha(cSuccess, 0.18)
    readonly property color cText08: Qt.alpha(cText, 0.08)
    readonly property color cActiveRowBg: Qt.alpha(cAccent, isDark ? 0.16 : 0.12)

    readonly property int rad4: r(4)
    readonly property int rad7: r(7)
    readonly property int rad8: r(8)
    readonly property int rad9: r(9)
    readonly property int rad10: r(10)
    readonly property int rad12: r(12)
    readonly property int rad22: r(22)
    readonly property int fs9: fs(9)
    readonly property int fs10: fs(10)
    readonly property int fs11: fs(11)
    readonly property int fs12: fs(12)
    readonly property int fs15: fs(15)
    readonly property int fs16: fs(16)

    function r(n: real): int { return sty.rad(n); }
    function d(ms: int): int { return sty.dur(ms); }
    function fs(n: real): int { return sty.fs(n); }

    // Network state
    property bool nmcliOk: true
    property bool qrencodeOk: true
    property bool wifiEnabled: true
    property bool flightMode: false
    property string wifiIface: ""
    property string activeIface: ""
    property var activeWifi: null
    property var networks: []
    property var vpns: []
    property var usbTether: ({ interfaces: [], phoneDetected: false, phoneNames: [] })

    property bool busy: false
    property string statusText: ""
    property string errorText: ""

    // Password prompt state (never passed on argv)
    property string pendingSsid: ""
    property string pendingSecurity: ""
    property string pendingConName: ""
    property bool pendingSaved: false
    property string forgetConfirmCon: ""
    property bool inputFocused: false

    // QR state
    property var qrMatrix: []
    property string qrLabel: ""
    property string qrError: ""
    property bool qrLoading: false
    property string customQrSsid: ""
    property string customQrPass: ""
    property string customQrAuth: "WPA"

    // Live RX/TX sparkline state (active ONLY when overlayVisible)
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

    property string _lastNetworksJson: ""
    property string _lastVpnsJson: ""
    property string _lastUsbJson: ""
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
        const alreadyOpen = overlayVisible;
        mainTab = target;
        if (target === 0) _netTabLoaded = true;
        else if (target === 1) _btTabLoaded = true;
        else _vpnTabLoaded = true;

        if (!alreadyOpen) {
            overlayVisible = true;
            animShown = true;
            errorText = "";
            armForget("");
            if (target === 0) openRefreshTimer.restart();
            Qt.callLater(() => {
                if (root.overlayVisible) keyCatcher.forceActiveFocus();
            });
            if (Theme.uiIsManga && mangaLoader.item) {
                const mc = mangaLoader.item as MangaEditChrome_UI;
                if (mc) mc.triggerImpact();
            }
        } else if (target === 0 && networks.length === 0) {
            openRefreshTimer.restart();
        }
    }

    function open(): void {
        openTab(0);
    }

    function close(): void {
        openRefreshTimer.stop();
        statusClearTimer.stop();
        forgetResetTimer.stop();
        sparkTimer.stop();
        qrProc.running = false;
        overlayVisible = false;
        animShown = false;
        pendingSsid = "";
        inputFocused = false;
        armForget("");
    }

    function toggleTab(idx: int): void {
        const target = (idx === 1 || idx === 2) ? idx : 0;
        if (overlayVisible && mainTab === target) close();
        else openTab(target);
    }

    function toggle(): void {
        toggleTab(0);
    }

    onMainTabChanged: {
        if (mainTab === 0) {
            _netTabLoaded = true;
            if (overlayVisible && networks.length === 0) openRefreshTimer.restart();
        } else if (mainTab === 1) {
            _btTabLoaded = true;
        } else {
            _vpnTabLoaded = true;
        }
    }

    function applyState(data: var): void {
        if (!data) return;
        nmcliOk = data.nmcliOk !== undefined ? !!data.nmcliOk : nmcliOk;
        qrencodeOk = data.qrencodeOk !== undefined ? !!data.qrencodeOk : qrencodeOk;
        wifiEnabled = !!data.wifiEnabled;
        flightMode = !!data.flightMode;
        wifiIface = data.wifiIface || "";
        activeIface = data.activeIface || data.wifiIface || "";
        activeWifi = data.activeWifi || null;

        if (Array.isArray(data.networks)) {
            const nj = JSON.stringify(data.networks);
            if (nj !== _lastNetworksJson) {
                _lastNetworksJson = nj;
                networks = data.networks;
            }
            if (selectedIdx >= networks.length) selectedIdx = Math.max(0, networks.length - 1);
        }
        if (Array.isArray(data.vpns)) {
            const vj = JSON.stringify(data.vpns);
            if (vj !== _lastVpnsJson) {
                _lastVpnsJson = vj;
                vpns = data.vpns;
            }
        }
        if (data.usbTether) {
            const uj = JSON.stringify(data.usbTether);
            if (uj !== _lastUsbJson) {
                _lastUsbJson = uj;
                usbTether = data.usbTether;
            }
        }
        if (data.message) setStatusMsg(String(data.message));
        errorText = data.error ? String(data.error) : "";
    }

    function runHelper(args: var, stdinObj: var): void {
        if (busy) return;
        busy = true;
        const hasStdin = (stdinObj !== null && stdinObj !== undefined);
        _pendingHelperStdin = hasStdin ? (JSON.stringify(stdinObj) + "\n") : "";
        helperProc.command = [root.helperPath].concat(args);
        helperProc.stdinEnabled = hasStdin;
        helperProc.running = true;
    }

    function refreshStatus(): void {
        runHelper(["status"], null);
    }

    function rescanWifi(): void {
        setStatusMsg("Scanning networks…");
        runHelper(["rescan"], null);
    }

    function connectNetwork(net: var): void {
        if (!net) return;
        if (net.active) {
            runHelper(["disconnect", net.conName || root.wifiIface], null);
            return;
        }
        if (net.saved || !net.secured) {
            setStatusMsg("Connecting to " + net.ssid + "…");
            runHelper(["connect-stdin"], {
                ssid: net.ssid,
                password: "",
                security: net.security,
                saved: net.saved,
                conName: net.conName || net.ssid
            });
        } else {
            pendingSsid = net.ssid;
            pendingSecurity = net.security;
            pendingConName = net.conName || net.ssid;
            pendingSaved = net.saved;
        }
    }

    function submitPassword(pw: string): void {
        if (pendingSsid === "") return;
        if (pw.length === 0) {
            errorText = "Enter Wi-Fi password";
            return;
        }
        const payload = {
            ssid: pendingSsid,
            password: pw,
            security: pendingSecurity,
            saved: false,
            conName: pendingConName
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

    function generateActiveQr(): void {
        if (!activeWifi) {
            qrError = "No active Wi-Fi connection";
            qrMatrix = [];
            return;
        }
        qrLabel = activeWifi.ssid;
        currentTab = 2;
        runQrRequest({
            mode: "active",
            conName: activeWifi.conName,
            ssid: activeWifi.ssid
        });
    }

    function generateCustomQr(): void {
        if (customQrSsid.trim() === "") {
            qrError = "Enter hotspot SSID";
            return;
        }
        runQrRequest({
            mode: "custom",
            ssid: customQrSsid.trim(),
            password: customQrPass,
            auth: customQrAuth
        });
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
            if (rH.length >= 28) { rH.shift(); tH.shift(); }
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
            if (overlayVisible && mainTab === 0 && rH.length >= 2) root.sparkUpdated();
        }
        prevRx = _curRxRaw;
        prevTx = _curTxRaw;
        prevSampleMs = now;
    }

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
                try {
                    const parsed = JSON.parse((text || "").trim() || "{}");
                    root.applyState(parsed);
                } catch (e) {
                    root.errorText = "Helper parse error";
                }
            }
        }
        onRunningChanged: {
            if (!running) root.busy = false;
        }
    }

    Process {
        id: qrProc
        command: [root.helperPath, "qr-stdin"]
        stdinEnabled: true
        onStarted: {
            if (root._pendingQrStdin !== "") {
                write(root._pendingQrStdin);
                root._pendingQrStdin = "";
            }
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
                        root.qrError = res.error || "QR generation failed";
                    }
                } catch (e) {
                    root.qrMatrix = [];
                    root.qrError = "QR parse error";
                }
            }
        }
        onRunningChanged: {
            if (!running) root.qrLoading = false;
        }
    }

    Timer {
        id: openRefreshTimer
        interval: 120
        repeat: false
        onTriggered: if (root.overlayVisible && root.mainTab === 0) root.refreshStatus()
    }

    Timer {
        id: statusClearTimer
        interval: 3000
        repeat: false
        onTriggered: root.statusText = ""
    }

    Timer {
        id: forgetResetTimer
        interval: 3500
        repeat: false
        onTriggered: root.forgetConfirmCon = ""
    }

    // Live RX/TX sampling via /sys/class/net/<iface>/statistics/{rx,tx}_bytes
    FileView {
        id: rxFile
        path: (root.overlayVisible && root.mainTab === 0 && root.activeIface !== "") ? ("/sys/class/net/" + root.activeIface + "/statistics/rx_bytes") : ""
        blockLoading: false
        onLoaded: {
            const v = parseFloat((text() || "").trim());
            if (!isNaN(v)) {
                root._curRxRaw = v;
                root._statsLoadedMask |= 1;
                if (root._statsLoadedMask === 3) {
                    root._statsLoadedMask = 0;
                    root.commitNetSample();
                }
            }
        }
    }
    FileView {
        id: txFile
        path: (root.overlayVisible && root.mainTab === 0 && root.activeIface !== "") ? ("/sys/class/net/" + root.activeIface + "/statistics/tx_bytes") : ""
        blockLoading: false
        onLoaded: {
            const v = parseFloat((text() || "").trim());
            if (!isNaN(v)) {
                root._curTxRaw = v;
                root._statsLoadedMask |= 2;
                if (root._statsLoadedMask === 3) {
                    root._statsLoadedMask = 0;
                    root.commitNetSample();
                }
            }
        }
    }

    Timer {
        id: sparkTimer
        interval: 1000
        repeat: true
        running: root.overlayVisible && root.mainTab === 0 && root.activeIface !== ""
        triggeredOnStart: true
        onTriggered: {
            root._statsLoadedMask = 0;
            rxFile.reload();
            txFile.reload();
        }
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
        sparkTimer.stop();
        helperProc.running = false;
        qrProc.running = false;
        busy = false;
        qrLoading = false;
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: {
            if (root.pendingSsid !== "") {
                root.pendingSsid = "";
                root.inputFocused = false;
            } else if (root.forgetConfirmCon !== "") {
                root.armForget("");
            } else {
                root.close();
            }
        }

        Keys.onPressed: (event) => {
            if (root.inputFocused) return;
            if (event.key === Qt.Key_J || event.key === Qt.Key_Down) {
                if (root.mainTab === 0 && root.currentTab === 0 && root.networks.length > 0) {
                    root.selectedIdx = Math.min(root.networks.length - 1, root.selectedIdx + 1);
                    root.scrollWifiRequested(root.selectedIdx);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_K || event.key === Qt.Key_Up) {
                if (root.mainTab === 0 && root.currentTab === 0 && root.networks.length > 0) {
                    root.selectedIdx = Math.max(0, root.selectedIdx - 1);
                    root.scrollWifiRequested(root.selectedIdx);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.mainTab === 0 && root.currentTab === 0 && root.networks[root.selectedIdx]) {
                    root.connectNetwork(root.networks[root.selectedIdx]);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                if (root.mainTab === 0) {
                    root.rescanWifi();
                } else if (bluetoothTabLoader.item) {
                    const bt = bluetoothTabLoader.item as BluetoothTab_UX;
                    if (bt) bt.startScan();
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_1) {
                if (root.mainTab === 0) root.currentTab = 0;
                else root.mainTab = 0;
                event.accepted = true;
            } else if (event.key === Qt.Key_2) {
                if (root.mainTab === 0) root.currentTab = 1;
                else root.mainTab = 1;
                event.accepted = true;
            } else if (event.key === Qt.Key_3) {
                if (root.mainTab === 0) root.currentTab = 2;
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                if (event.modifiers & Qt.ControlModifier) {
                    root.mainTab = (root.mainTab + 1) % 2;
                } else if (root.mainTab === 0) {
                    root.currentTab = (root.currentTab + 1) % 3;
                } else {
                    root.mainTab = 0;
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab) {
                if (root.mainTab === 0) root.currentTab = (root.currentTab + 2) % 3;
                else root.mainTab = 0;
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

        // Main panel (без clip: true + транзиентный layer.enabled на анимации)
        Rectangle {
            id: winBox
            property bool isMaximized: false
            width: Math.round(isMaximized ? Math.max(700, parent.width - 24) : Math.max(780, Math.min(1140, parent.width - 40)))
            height: Math.round(isMaximized ? Math.max(560, parent.height - 28) : Math.max(620, Math.min(860, parent.height - 48)))
            anchors.centerIn: parent
            Behavior on width { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            radius: root.rad22
            color: root.cPanelBg
            border.width: 1
            border.color: root.cBorder
            layer.enabled: winOpacityAnim.running || winScaleAnim.running

            opacity: root.animShown ? 1.0 : 0.0
            scale: root.animShown ? 1.0 : Theme.uiOpenScale
            Behavior on opacity {
                NumberAnimation { id: winOpacityAnim; duration: Theme.uiPerfMode ? 0 : root.d(170); easing.type: Theme.uiEaseStd }
            }
            Behavior on scale {
                NumberAnimation { id: winScaleAnim; duration: Theme.uiPerfMode ? 0 : root.d(210); easing.type: Theme.uiEaseEmph; easing.overshoot: Theme.uiOvershoot * 0.5 }
            }

            MouseArea { anchors.fill: parent; hoverEnabled: false }

            Loader {
                id: mangaLoader
                anchors.fill: parent
                active: root.overlayVisible && root.sty.isManga && !Theme.uiPerfMode
                asynchronous: true
                sourceComponent: Component {
                    MangaEditChrome_UI {
                        fxEnabled: root.overlayVisible && Theme.uiFxEnabled && !Theme.uiPerfMode
                        accent: root.cAccent
                        radius: winBox.radius
                        isDark: root.isDark
                        perfMode: Theme.uiPerfMode
                        tagText: root.mainTab === 0 ? "DEVX // NETWORK" : "DEVX // BLUETOOTH"
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12
                z: 2

                // 1. Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    WindowControls_UI {
                        styleModuleId: "network"
                        styleModuleTitle: "Network & Bluetooth"
                        isMaximized: winBox.isMaximized
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: winBox.isMaximized = !winBox.isMaximized
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: "Network & Bluetooth"
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fDisplay
                            font.pixelSize: root.fs16
                            font.bold: true
                            color: root.cText
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.mainTab === 0
                                  ? (root.activeWifi
                                     ? (root.activeWifi.ssid + (root.activeWifi.band ? " · " + root.activeWifi.band : "") + (root.activeWifi.ip ? " · " + root.activeWifi.ip : ""))
                                     : (root.flightMode ? "Airplane Mode" : (root.wifiEnabled ? "Disconnected" : "Wi-Fi Off")))
                                  : (root.mainTab === 1 ? "Bluetooth Devices & Audio Output" : "Tailscale · Cloudflare WARP · WireGuard · Panic Kill-Switch")
                            textFormat: Text.PlainText
                            renderType: Text.QtRendering
                            font.family: root.fMono
                            font.pixelSize: root.fs10
                            color: (root.mainTab === 0 && root.activeWifi) ? root.cAccent : root.cTextDim
                        }
                    }

                    // Network quick radio controls (visible on Network tab)
                    RowLayout {
                        visible: root.mainTab === 0
                        spacing: 8

                        // Wi-Fi toggle
                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: Math.ceil(wfTogTxt.implicitWidth) + 20
                            radius: root.rad9
                            color: root.wifiEnabled ? root.cAccent : root.cElevated
                            border.width: 1
                            border.color: root.wifiEnabled ? root.cAccent : root.cBorder
                            scale: wfTogMa.pressed ? 0.94 : 1.0
                            Behavior on scale { enabled: root.allowAnims; NumberAnimation { duration: root.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                            Behavior on color { enabled: root.allowAnims; ColorAnimation { duration: root.d(130) } }
                            Text {
                                id: wfTogTxt
                                anchors.centerIn: parent
                                text: root.wifiEnabled ? "󰤨 Wi-Fi ON" : "󰤭 Wi-Fi OFF"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono; font.pixelSize: root.fs10; font.bold: true
                                color: root.wifiEnabled ? root.cOnAccent : root.cTextDim
                            }
                            MouseArea {
                                id: wfTogMa
                                anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                onClicked: root.runHelper(["radio", root.wifiEnabled ? "wifi_off" : "wifi_on"], null)
                            }
                        }

                        // Airplane mode toggle
                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: Math.ceil(flTogTxt.implicitWidth) + 18
                            radius: root.rad9
                            color: root.flightMode ? root.cWarning : root.cElevated
                            border.width: 1
                            border.color: root.flightMode ? root.cWarning : root.cBorder
                            scale: flTogMa.pressed ? 0.94 : 1.0
                            Behavior on scale { enabled: root.allowAnims; NumberAnimation { duration: root.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                            Behavior on color { enabled: root.allowAnims; ColorAnimation { duration: root.d(130) } }
                            Text {
                                id: flTogTxt
                                anchors.centerIn: parent
                                text: root.flightMode ? "󰀝 Airplane" : "󰀝"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono; font.pixelSize: root.fs11; font.bold: root.flightMode
                                color: root.flightMode ? "#111216" : root.cTextDim
                            }
                            MouseArea {
                                id: flTogMa
                                anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                onClicked: root.runHelper(["radio", root.flightMode ? "flight_off" : "flight_on"], null)
                            }
                        }

                        // Rescan Wi-Fi
                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: Math.ceil(scTxt.implicitWidth) + 18
                            radius: root.rad9
                            color: root.cElevated
                            border.width: 1
                            border.color: scMa.containsMouse ? root.cAccent : root.cBorder
                            scale: scMa.pressed ? 0.94 : 1.0
                            Behavior on scale { enabled: root.allowAnims; NumberAnimation { duration: root.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                            Text {
                                id: scTxt
                                anchors.centerIn: parent
                                text: root.busy ? "…" : "󰑐 Scan"
                                textFormat: Text.PlainText
                                renderType: Text.QtRendering
                                font.family: root.fMono; font.pixelSize: root.fs10; font.bold: true
                                color: root.cText
                            }
                            MouseArea {
                                id: scMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.rescanWifi()
                            }
                        }
                    }
                }

                // 2. Top-level Network | Bluetooth | VPN Hub segmented switcher (GPU Translate iOS capsule, NO blur/glass)
                Rectangle {
                    id: mainTabTrack
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    radius: root.rad12
                    color: root.cCard
                    border.width: 1
                    border.color: root.cBorder

                    readonly property real innerW: Math.max(3, width - 8)
                    readonly property real slotW: innerW / 3.0

                    // Sliding active capsule
                    Rectangle {
                        id: mainTabPill
                        y: 4
                        height: parent.height - 8
                        width: Math.max(0, mainTabTrack.slotW)
                        radius: root.rad9
                        color: root.cAccent
                        transform: Translate {
                            x: 4 + root.mainTab * mainTabTrack.slotW
                            Behavior on x {
                                enabled: root.allowAnims
                                NumberAnimation {
                                    duration: root.d(240)
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 0.72
                                }
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 0

                        Repeater {
                            model: root.mainTabMeta
                            delegate: Item {
                                id: mainTabBtn
                                required property var modelData
                                readonly property bool sel: root.mainTab === modelData.idx
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                scale: mainTabMa.pressed ? 0.94 : 1.0
                                Behavior on scale {
                                    enabled: root.allowAnims
                                    NumberAnimation { duration: root.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                                }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 7
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: mainTabBtn.modelData.icon
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono
                                        font.pixelSize: root.fs12
                                        color: mainTabBtn.sel ? root.cOnAccent : root.cTextDim
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: mainTabBtn.modelData.title
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fDisplay
                                        font.pixelSize: root.fs12
                                        font.bold: true
                                        color: mainTabBtn.sel ? root.cOnAccent : root.cText
                                    }
                                }

                                MouseArea {
                                    id: mainTabMa
                                    anchors.fill: parent
                                    hoverEnabled: false
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.mainTab = mainTabBtn.modelData.idx
                                }
                            }
                        }
                    }
                }

                // 3. Lazy Tab Hosts (Network vs Bluetooth)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // TAB 0: Network (lazy-loaded)
                    Loader {
                        id: networkTabLoader
                        anchors.fill: parent
                        active: root.overlayVisible && (root.mainTab === 0 || root._netTabLoaded)
                        visible: root.mainTab === 0
                        sourceComponent: Component {
                            ColumnLayout {
                                id: netBody
                                spacing: 12

                                // Live RX/TX mini speed monitor
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 54
                                    radius: root.rad12
                                    color: root.cCard
                                    border.width: 1
                                    border.color: root.cBorder

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14
                                        anchors.rightMargin: 14
                                        spacing: 14

                                        Column {
                                            spacing: 2
                                            Text {
                                                text: root.activeIface !== "" ? root.activeIface.toUpperCase() : "OFFLINE"
                                                textFormat: Text.PlainText
                                                renderType: Text.QtRendering
                                                font.family: root.fMono; font.pixelSize: root.fs9; font.bold: true; color: root.cTextDim
                                            }
                                            Row {
                                                spacing: 12
                                                Text {
                                                    text: "↓ " + root.fmtRate(root.rxBps)
                                                    textFormat: Text.PlainText
                                                    renderType: Text.QtRendering
                                                    font.family: root.fMono; font.pixelSize: root.fs11; font.bold: true; color: root.cInfo
                                                }
                                                Text {
                                                    text: "↑ " + root.fmtRate(root.txBps)
                                                    textFormat: Text.PlainText
                                                    renderType: Text.QtRendering
                                                    font.family: root.fMono; font.pixelSize: root.fs11; font.bold: true; color: root.cSuccess
                                                }
                                            }
                                        }

                                        Canvas {
                                            id: sparkCanvas
                                            visible: root.overlayVisible && root.mainTab === 0 && root.activeIface !== ""
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.topMargin: 8
                                            Layout.bottomMargin: 8
                                            onWidthChanged: if (visible && root.rxHist.length >= 2) requestPaint()
                                            Connections {
                                                target: root
                                                function onSparkUpdated() {
                                                    if (sparkCanvas.visible) sparkCanvas.requestPaint();
                                                }
                                            }
                                            onPaint: {
                                                if (!visible || width <= 0 || height <= 0) return;
                                                const ctx = getContext("2d");
                                                ctx.clearRect(0, 0, width, height);
                                                const rH = root.rxHist;
                                                const tH = root.txHist;
                                                if (rH.length < 2) return;
                                                const maxV = root._histMaxV;
                                                const stepX = width / Math.max(1, rH.length - 1);
                                                const usableH = height - 2;

                                                ctx.beginPath();
                                                ctx.strokeStyle = root.cInfo;
                                                ctx.lineWidth = 1.6;
                                                for (let i = 0; i < rH.length; i++) {
                                                    const x = Math.round(i * stepX);
                                                    const y = Math.round(height - (rH[i] / maxV) * usableH - 1);
                                                    if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                                                }
                                                ctx.stroke();

                                                ctx.beginPath();
                                                ctx.strokeStyle = root.cSuccess;
                                                ctx.lineWidth = 1.2;
                                                for (let i = 0; i < tH.length; i++) {
                                                    const x = Math.round(i * stepX);
                                                    const y = Math.round(height - (tH[i] / maxV) * usableH - 1);
                                                    if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                                                }
                                                ctx.stroke();
                                            }
                                        }
                                    }
                                }

                                // Network sub-tabs (Wi-Fi | VPN & USB | QR Share) with GPU Translate capsule
                                Rectangle {
                                    id: subTabTrack
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: root.rad10
                                    color: root.cCard
                                    border.width: 1
                                    border.color: root.cBorder

                                    readonly property real innerW: Math.max(3, width - 6)
                                    readonly property real slotW: innerW / 3.0

                                    Rectangle {
                                        y: 3
                                        height: parent.height - 6
                                        width: Math.max(0, subTabTrack.slotW)
                                        radius: root.rad8
                                        color: root.cAccent
                                        transform: Translate {
                                            x: 3 + root.currentTab * subTabTrack.slotW
                                            Behavior on x {
                                                enabled: root.allowAnims
                                                NumberAnimation {
                                                    duration: root.d(230)
                                                    easing.type: Easing.OutBack
                                                    easing.overshoot: 0.72
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 3
                                        spacing: 0

                                        Repeater {
                                            model: root.tabMeta
                                            delegate: Item {
                                                id: tabBtn
                                                required property var modelData
                                                readonly property bool sel: root.currentTab === modelData.idx
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                scale: subTabMa.pressed ? 0.94 : 1.0
                                                Behavior on scale {
                                                    enabled: root.allowAnims
                                                    NumberAnimation { duration: root.d(170); easing.type: Easing.OutBack; easing.overshoot: 1.15 }
                                                }

                                                Text {
                                                    anchors.fill: parent
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    text: tabBtn.modelData.idx === 0
                                                          ? ("Wi-Fi (" + root.networks.length + ")")
                                                          : tabBtn.modelData.title
                                                    textFormat: Text.PlainText
                                                    renderType: Text.QtRendering
                                                    font.family: root.fMono; font.pixelSize: root.fs10; font.bold: tabBtn.sel
                                                    color: tabBtn.sel ? root.cOnAccent : root.cTextDim
                                                }
                                                MouseArea {
                                                    id: subTabMa
                                                    anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.currentTab = tabBtn.modelData.idx
                                                }
                                            }
                                        }
                                    }
                                }

                                // Status / error line
                                Rectangle {
                                    visible: root.errorText !== "" || root.statusText !== ""
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: root.rad8
                                    color: root.errorText !== "" ? root.cDanger14 : root.cAccent14
                                    border.width: 1
                                    border.color: root.errorText !== "" ? root.cDanger40 : root.cAccent40

                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10; anchors.rightMargin: 10
                                        verticalAlignment: Text.AlignVCenter
                                        elide: Text.ElideRight
                                        text: root.errorText !== "" ? root.errorText : root.statusText
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono; font.pixelSize: root.fs10
                                        color: root.errorText !== "" ? root.cDanger : root.cText
                                    }
                                }

                // Ленивый Inline password prompt (создаётся только когда pendingSsid !== "")
                Loader {
                    id: passBoxLoader
                    Layout.fillWidth: true
                    Layout.preferredHeight: active ? 74 : 0
                    active: root.pendingSsid !== ""
                    visible: active
                    sourceComponent: Component {
                        Rectangle {
                            id: passCard
                            radius: root.rad12
                            color: root.cElevated
                            border.width: 1
                            border.color: root.cAccent

                            property bool showPass: false
                            Component.onCompleted: Qt.callLater(() => passInput.forceActiveFocus())

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        text: "Password for " + root.pendingSsid + " (" + root.pendingSecurity + ")"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono; font.pixelSize: root.fs10; font.bold: true
                                        color: root.cText; elide: Text.ElideRight
                                    }
                                    Text {
                                        text: "Cancel"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono; font.pixelSize: root.fs10; color: root.cTextDim
                                        MouseArea {
                                            anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                passInput.text = "";
                                                root.pendingSsid = "";
                                                root.inputFocused = false;
                                                keyCatcher.forceActiveFocus();
                                            }
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    TextField {
                                        id: passInput
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 30
                                        echoMode: passCard.showPass ? TextInput.Normal : TextInput.Password
                                        placeholderText: "Enter WPA/PSK password…"
                                        selectByMouse: true
                                        clip: true
                                        font.family: root.fMono; font.pixelSize: root.fs11
                                        color: root.cText
                                        placeholderTextColor: root.cTextDim
                                        background: Rectangle {
                                            radius: root.rad8; color: root.cCard; border.width: 1
                                            border.color: passInput.activeFocus ? root.cAccent : root.cBorder
                                        }
                                        onActiveFocusChanged: root.inputFocused = activeFocus
                                        onAccepted: {
                                            const pw = text;
                                            text = "";
                                            root.submitPassword(pw);
                                        }
                                        Keys.onEscapePressed: {
                                            text = "";
                                            root.pendingSsid = "";
                                            root.inputFocused = false;
                                            keyCatcher.forceActiveFocus();
                                        }
                                    }
                                    Rectangle {
                                        Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: root.rad8
                                        color: root.cCard; border.width: 1; border.color: root.cBorder
                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            text: passCard.showPass ? "󰈉" : "󰈈"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono; font.pixelSize: root.fs11; color: root.cTextDim
                                        }
                                        MouseArea {
                                            anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                            onClicked: passCard.showPass = !passCard.showPass
                                        }
                                    }
                                    Rectangle {
                                        Layout.preferredWidth: 84; Layout.preferredHeight: 30; radius: root.rad8
                                        color: root.cAccent
                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            text: "CONNECT"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono; font.pixelSize: root.fs10; font.bold: true; color: root.cOnAccent
                                        }
                                        MouseArea {
                                            anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                const pw = passInput.text;
                                                passInput.text = "";
                                                root.submitPassword(pw);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 4. Tab content host
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // TAB 0: Wi-Fi list
                    ListView {
                        id: wifiList
                        visible: root.currentTab === 0
                        anchors.fill: parent
                        clip: true
                        spacing: 7
                        model: root.networks
                        reuseItems: true
                        cacheBuffer: 320
                        pixelAligned: true
                        interactive: contentHeight > height
                        boundsBehavior: Flickable.StopAtBounds

                        Connections {
                            target: root
                            function onScrollWifiRequested(idx: int): void {
                                wifiList.positionViewAtIndex(idx, ListView.Contain);
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.networks.length === 0
                            text: root.nmcliOk
                                  ? (root.wifiEnabled ? "No networks found — press R to scan" : "Wi-Fi is disabled")
                                  : "nmcli not installed (sudo pacman -S networkmanager)"
                            textFormat: Text.PlainText
                            font.family: root.fMono; font.pixelSize: root.fs11; color: root.cTextDim
                        }

                        delegate: Rectangle {
                            id: netRow
                            required property var modelData
                            required property int index
                            readonly property bool isSel: root.selectedIdx === index
                            readonly property bool isAct: Boolean(modelData && modelData.active)
                            readonly property bool isSaved: Boolean(modelData && modelData.saved)
                            readonly property string subLine: modelData
                                ? (modelData.signal + "% · " + modelData.security + (modelData.freq ? " · " + modelData.freq : ""))
                                : ""

                            width: ListView.view ? ListView.view.width : 0
                            height: 58
                            radius: root.rad12
                            color: isAct ? root.cActiveRowBg : (isSel || rowMa.containsMouse ? root.cElevated : root.cCard)
                            border.width: 1
                            border.color: isAct ? root.cAccent : (isSel ? root.cBorderActive : root.cBorder)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12; anchors.rightMargin: 10
                                spacing: 10

                                Text {
                                    text: {
                                        const s = netRow.modelData ? netRow.modelData.signal : 0;
                                        return s >= 75 ? "󰤨" : (s >= 50 ? "󰤥" : (s >= 25 ? "󰤢" : "󰤟"));
                                    }
                                    textFormat: Text.PlainText
                                    font.family: root.fMono; font.pixelSize: root.fs15
                                    color: netRow.isAct ? root.cAccent : root.cText
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text {
                                            Layout.fillWidth: true
                                            text: netRow.modelData ? netRow.modelData.ssid : ""
                                            textFormat: Text.PlainText
                                            renderType: Text.QtRendering
                                            font.family: root.fDisplay; font.pixelSize: root.fs12; font.bold: true
                                            color: root.cText; elide: Text.ElideRight
                                        }
                                        Rectangle {
                                            visible: Boolean(netRow.modelData && netRow.modelData.band !== "")
                                            Layout.preferredHeight: 16; Layout.preferredWidth: bandT.implicitWidth + 8
                                            radius: root.rad4; color: root.cInfo16
                                            Text {
                                                id: bandT; anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                text: netRow.modelData ? netRow.modelData.band : ""
                                                textFormat: Text.PlainText
                                                font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cInfo
                                            }
                                        }
                                        Rectangle {
                                            visible: netRow.isAct
                                            Layout.preferredHeight: 16; Layout.preferredWidth: actT.implicitWidth + 8
                                            radius: root.rad4; color: root.cSuccess18
                                            Text {
                                                id: actT; anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                text: "ACTIVE"; textFormat: Text.PlainText
                                                font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cSuccess
                                            }
                                        }
                                        Rectangle {
                                            visible: netRow.isSaved && !netRow.isAct
                                            Layout.preferredHeight: 16; Layout.preferredWidth: savT.implicitWidth + 8
                                            radius: root.rad4; color: root.cText08
                                            Text {
                                                id: savT; anchors.fill: parent
                                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                text: "SAVED"; textFormat: Text.PlainText
                                                font.family: root.fMono; font.pixelSize: 9; color: root.cTextDim
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: netRow.subLine
                                        textFormat: Text.PlainText
                                        font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                    }
                                }

                                // QR button for active network
                                Rectangle {
                                    visible: netRow.isAct
                                    Layout.preferredHeight: 26; Layout.preferredWidth: 36; radius: root.rad7
                                    color: root.cElevated; border.width: 1; border.color: root.cBorder
                                    Text {
                                        anchors.fill: parent
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                        text: "QR"; textFormat: Text.PlainText
                                        font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent
                                    }
                                    MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: root.generateActiveQr() }
                                }

                                // Forget button (2-step)
                                Rectangle {
                                    id: fgBtn
                                    visible: netRow.isSaved
                                    readonly property bool armed: netRow.modelData && root.forgetConfirmCon === netRow.modelData.conName
                                    Layout.preferredHeight: 28; Layout.preferredWidth: Math.ceil(fgT.implicitWidth) + 14; radius: root.rad7
                                    color: armed ? root.cDanger : "transparent"
                                    border.width: 1; border.color: armed ? root.cDanger : root.cBorder
                                    scale: fgMa.pressed ? 0.94 : 1.0
                                    Behavior on scale { enabled: root.allowAnims; NumberAnimation { duration: root.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                                    Text {
                                        id: fgT; anchors.centerIn: parent
                                        text: fgBtn.armed ? "Confirm?" : "󰆴"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono; font.pixelSize: root.fs10; font.bold: fgBtn.armed
                                        color: fgBtn.armed ? "#FFFFFF" : root.cTextDim
                                    }
                                    MouseArea {
                                        id: fgMa
                                        anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const cn = netRow.modelData.conName;
                                            if (root.forgetConfirmCon === cn) {
                                                root.armForget("");
                                                root.runHelper(["forget", cn], null);
                                            } else {
                                                root.armForget(cn);
                                            }
                                        }
                                    }
                                }

                                // Connect / Disconnect button
                                Rectangle {
                                    Layout.preferredHeight: 28; Layout.preferredWidth: Math.ceil(cnT.implicitWidth) + 18; radius: root.rad7
                                    color: netRow.isAct ? root.cElevated : root.cAccent
                                    border.width: 1; border.color: netRow.isAct ? root.cBorder : root.cAccent
                                    scale: cnMa.pressed ? 0.94 : 1.0
                                    Behavior on scale { enabled: root.allowAnims; NumberAnimation { duration: root.d(180); easing.type: Easing.OutBack; easing.overshoot: 1.15 } }
                                    Text {
                                        id: cnT; anchors.centerIn: parent
                                        text: netRow.isAct ? "Disconnect" : "Connect"
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono; font.pixelSize: root.fs10; font.bold: true
                                        color: netRow.isAct ? root.cText : root.cOnAccent
                                    }
                                    MouseArea {
                                        id: cnMa
                                        anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.connectNetwork(netRow.modelData)
                                    }
                                }
                            }

                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                z: -1
                                hoverEnabled: true
                                onClicked: {
                                    root.selectedIdx = netRow.index;
                                    keyCatcher.forceActiveFocus();
                                }
                                onDoubleClicked: root.connectNetwork(netRow.modelData)
                            }
                        }
                    }

                    // TAB 1: Ленивый VPN & USB Tethering
                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 1
                        visible: active
                        sourceComponent: Component {
                            Flickable {
                                contentHeight: vuCol.implicitHeight
                                clip: true
                                pixelAligned: true
                                boundsBehavior: Flickable.StopAtBounds
                                interactive: contentHeight > height

                                ColumnLayout {
                                    id: vuCol
                                    width: parent.width
                                    spacing: 10

                                    Text {
                                        text: "VPN & TUNNELS"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent
                                    }

                                    Rectangle {
                                        visible: root.vpns.length === 0
                                        Layout.fillWidth: true; Layout.preferredHeight: 46; radius: root.rad10
                                        color: root.cCard; border.width: 1; border.color: root.cBorder
                                        Text {
                                            anchors.fill: parent
                                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            text: "No VPN profiles or active wg/tun/tailscale interfaces"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                        }
                                    }

                                    Repeater {
                                        model: root.vpns
                                        delegate: Rectangle {
                                            id: vpnCard
                                            required property var modelData
                                            readonly property bool isAct: Boolean(modelData && modelData.active)
                                            Layout.fillWidth: true; Layout.preferredHeight: 54; radius: root.rad12
                                            color: isAct ? root.cSuccess12 : root.cCard
                                            border.width: 1; border.color: isAct ? root.cSuccess : root.cBorder

                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                                                Text {
                                                    text: "󰦝"; textFormat: Text.PlainText
                                                    font.family: root.fMono; font.pixelSize: 15
                                                    color: vpnCard.isAct ? root.cSuccess : root.cTextDim
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 2
                                                    Text {
                                                        Layout.fillWidth: true; elide: Text.ElideRight
                                                        text: vpnCard.modelData.name + "  [" + vpnCard.modelData.type.toUpperCase() + "]"
                                                        textFormat: Text.PlainText
                                                        font.family: root.fDisplay; font.pixelSize: root.fs12; font.bold: true; color: root.cText
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true; elide: Text.ElideRight
                                                        text: vpnCard.isAct
                                                              ? ((vpnCard.modelData.ip || "active") + (vpnCard.modelData.uptime ? " · up " + vpnCard.modelData.uptime : ""))
                                                              : "Configured · inactive"
                                                        textFormat: Text.PlainText
                                                        font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                                    }
                                                }
                                                Rectangle {
                                                    visible: vpnCard.modelData.source === "nm"
                                                    Layout.preferredHeight: 26; Layout.preferredWidth: 58; radius: root.rad7
                                                    color: vpnCard.isAct ? root.cCard : root.cAccent
                                                    border.width: 1; border.color: vpnCard.isAct ? root.cBorder : root.cAccent
                                                    Text {
                                                        anchors.fill: parent
                                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                        text: vpnCard.isAct ? "DOWN" : "UP"
                                                        textFormat: Text.PlainText
                                                        font.family: root.fMono; font.pixelSize: 10; font.bold: true
                                                        color: vpnCard.isAct ? root.cText : root.cOnAccent
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.runHelper(["vpn-toggle", vpnCard.modelData.name, vpnCard.isAct ? "down" : "up"], null)
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.topMargin: 6
                                        text: "USB TETHERING (ANDROID / IPHONE)"
                                        textFormat: Text.PlainText
                                        font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent
                                    }

                                    Rectangle {
                                        visible: !root.usbTether.interfaces || root.usbTether.interfaces.length === 0
                                        Layout.fillWidth: true; Layout.preferredHeight: 62; radius: root.rad12
                                        color: root.cCard; border.width: 1
                                        border.color: root.usbTether.phoneDetected ? root.cWarning : root.cBorder

                                        Column {
                                            anchors.centerIn: parent; width: parent.width - 20; spacing: 3
                                            Text {
                                                width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                                text: root.usbTether.phoneDetected
                                                      ? ("Phone detected: " + (root.usbTether.phoneNames || root.emptyList).join(", "))
                                                      : "No USB tethering interface detected"
                                                textFormat: Text.PlainText
                                                font.family: root.fDisplay; font.pixelSize: root.fs12; font.bold: true
                                                color: root.usbTether.phoneDetected ? root.cWarning : root.cTextDim
                                            }
                                            Text {
                                                width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                                text: root.usbTether.phoneDetected
                                                      ? "Cable connected — enable USB Tethering on the phone"
                                                      : "Plug in Android/iPhone and enable USB Tethering"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                            }
                                        }
                                    }

                                    Repeater {
                                        model: root.usbTether.interfaces || root.emptyList
                                        delegate: Rectangle {
                                            id: usbCard
                                            required property var modelData
                                            readonly property bool isConn: Boolean(modelData && modelData.connected)
                                            Layout.fillWidth: true; Layout.preferredHeight: 60; radius: root.rad12
                                            color: isConn ? root.cInfo12 : root.cCard
                                            border.width: 1; border.color: isConn ? root.cInfo : root.cBorder

                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                                                Text {
                                                    text: "󰄜"; textFormat: Text.PlainText
                                                    font.family: root.fMono; font.pixelSize: 16
                                                    color: usbCard.isConn ? root.cInfo : root.cTextDim
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 2
                                                    Text {
                                                        Layout.fillWidth: true; elide: Text.ElideRight
                                                        text: usbCard.modelData.kind + " · " + usbCard.modelData.iface + " (" + usbCard.modelData.driver + ")"
                                                        textFormat: Text.PlainText
                                                        font.family: root.fDisplay; font.pixelSize: root.fs12; font.bold: true; color: root.cText
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true; elide: Text.ElideRight
                                                        text: "Link: " + usbCard.modelData.linkState
                                                              + (usbCard.modelData.ip ? " · IP " + usbCard.modelData.ip : "")
                                                              + (usbCard.modelData.gateway ? " · GW " + usbCard.modelData.gateway : "")
                                                        textFormat: Text.PlainText
                                                        font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                                    }
                                                }
                                                Rectangle {
                                                    Layout.preferredHeight: 26; Layout.preferredWidth: 68; radius: root.rad7
                                                    color: usbCard.isConn ? root.cCard : root.cAccent
                                                    border.width: 1; border.color: usbCard.isConn ? root.cBorder : root.cAccent
                                                    Text {
                                                        anchors.fill: parent
                                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                        text: usbCard.isConn ? "OFF" : "CONNECT"
                                                        textFormat: Text.PlainText
                                                        font.family: root.fMono; font.pixelSize: 10; font.bold: true
                                                        color: usbCard.isConn ? root.cText : root.cOnAccent
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.runHelper(["usb-toggle", usbCard.modelData.iface, usbCard.isConn ? "down" : "up"], null)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // TAB 2: Ленивый QR Share
                    Loader {
                        anchors.fill: parent
                        active: root.overlayVisible && root.currentTab === 2
                        visible: active
                        sourceComponent: Component {
                            Flickable {
                                contentHeight: qrCol.implicitHeight
                                clip: true
                                pixelAligned: true
                                boundsBehavior: Flickable.StopAtBounds
                                interactive: contentHeight > height

                                ColumnLayout {
                                    id: qrCol
                                    width: parent.width
                                    spacing: 12

                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 32; radius: root.rad9
                                        color: root.cAccent
                                        opacity: root.activeWifi ? 1.0 : 0.45
                                        Text {
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            elide: Text.ElideRight
                                            text: root.activeWifi ? ("QR FOR ACTIVE: " + root.activeWifi.ssid) : "NO ACTIVE WI-FI"
                                            textFormat: Text.PlainText
                                            font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cOnAccent
                                        }
                                        MouseArea {
                                            anchors.fill: parent; hoverEnabled: false
                                            enabled: root.activeWifi !== null && !root.qrLoading
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: root.generateActiveQr()
                                        }
                                    }

                                    // Custom Hotspot QR generator
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: custCol.implicitHeight + 20; radius: root.rad12
                                        color: root.cCard; border.width: 1; border.color: root.cBorder
                                        ColumnLayout {
                                            id: custCol
                                            anchors.fill: parent; anchors.margins: 10; spacing: 8
                                            Text {
                                                text: "CUSTOM / HOTSPOT QR"
                                                textFormat: Text.PlainText
                                                font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cTextDim
                                            }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: 8
                                                TextField {
                                                    id: customSsidField
                                                    Layout.fillWidth: true; Layout.preferredHeight: 30
                                                    placeholderText: "Hotspot SSID"
                                                    selectByMouse: true; clip: true
                                                    Component.onCompleted: text = root.customQrSsid
                                                    onTextEdited: root.customQrSsid = text
                                                    onActiveFocusChanged: root.inputFocused = activeFocus || customPassField.activeFocus
                                                    onAccepted: root.generateCustomQr()
                                                    Keys.onEscapePressed: { focus = false; keyCatcher.forceActiveFocus(); }
                                                    font.family: root.fMono; font.pixelSize: 11; color: root.cText; placeholderTextColor: root.cTextDim
                                                    background: Rectangle { radius: root.rad8; color: root.cElevated; border.width: 1; border.color: customSsidField.activeFocus ? root.cAccent : root.cBorder }
                                                }
                                                TextField {
                                                    id: customPassField
                                                    Layout.fillWidth: true; Layout.preferredHeight: 30
                                                    echoMode: TextInput.Password
                                                    placeholderText: "Password"
                                                    selectByMouse: true; clip: true
                                                    Component.onCompleted: text = root.customQrPass
                                                    onTextEdited: root.customQrPass = text
                                                    onActiveFocusChanged: root.inputFocused = activeFocus || customSsidField.activeFocus
                                                    onAccepted: root.generateCustomQr()
                                                    Keys.onEscapePressed: { focus = false; keyCatcher.forceActiveFocus(); }
                                                    font.family: root.fMono; font.pixelSize: 11; color: root.cText; placeholderTextColor: root.cTextDim
                                                    background: Rectangle { radius: root.rad8; color: root.cElevated; border.width: 1; border.color: customPassField.activeFocus ? root.cAccent : root.cBorder }
                                                }
                                                Rectangle {
                                                    Layout.preferredWidth: 74; Layout.preferredHeight: 30; radius: root.rad8
                                                    color: root.cElevated; border.width: 1; border.color: root.cBorder
                                                    Text {
                                                        anchors.fill: parent
                                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                        text: "BUILD"; textFormat: Text.PlainText
                                                        font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cText
                                                    }
                                                    MouseArea { anchors.fill: parent; hoverEnabled: false; cursorShape: Qt.PointingHandCursor; onClicked: root.generateCustomQr() }
                                                }
                                            }
                                        }
                                    }

                                    NetworkQrCanvas_UI {
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.preferredWidth: 236
                                        Layout.preferredHeight: 236
                                        visible: root.qrMatrix.length > 0
                                        matrix: root.qrMatrix
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        visible: root.qrLabel !== "" || root.qrError !== "" || root.qrLoading
                                        text: root.qrLoading ? "Generating QR…" : (root.qrError !== "" ? root.qrError : root.qrLabel)
                                        textFormat: Text.PlainText
                                        renderType: Text.QtRendering
                                        font.family: root.fMono; font.pixelSize: 11
                                        color: root.qrError !== "" ? root.cDanger : root.cTextDim
                                    }
                                }
                            }
                        }
                    }
                }
                            }
                        }
                    }

                    // TAB 1: Bluetooth (lazy-loaded)
                    Loader {
                        id: bluetoothTabLoader
                        anchors.fill: parent
                        active: root.overlayVisible && (root.mainTab === 1 || root._btTabLoaded)
                        visible: root.mainTab === 1
                        sourceComponent: Component {
                            BluetoothTab_UX {
                                host: root
                                tabActive: root.overlayVisible && root.mainTab === 1
                            }
                        }
                    }

                    // TAB 2: VPN Hub & Panic Kill-Switch (strictly lazy-loaded)
                    Loader {
                        id: vpnTabLoader
                        anchors.fill: parent
                        active: root.overlayVisible && (root.mainTab === 2 || root._vpnTabLoaded)
                        visible: root.mainTab === 2
                        sourceComponent: Component {
                            VpnHubTab_UI {
                                host: root
                                tabActive: root.overlayVisible && root.mainTab === 2
                            }
                        }
                    }
                }
            }
        }
    }
}
