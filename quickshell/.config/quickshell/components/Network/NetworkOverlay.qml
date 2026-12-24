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
    property bool overlayVisible: false
    property bool animShown: false
    property int currentTab: 0          // 0 = Wi-Fi, 1 = VPN & USB, 2 = QR Share
    property int selectedIdx: 0

    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../../scripts/network_helper.py").toString().replace(/^file:\/\//, "")
    )

    // Theme tokens (100% live from Theme)
    readonly property bool isDark: Theme.uiIsDark
    readonly property color cBg: Theme.uiBg
    readonly property color cCard: Theme.uiCard
    readonly property color cElevated: Theme.uiElevated
    readonly property color cText: Theme.uiText
    readonly property color cTextDim: Theme.uiTextDim
    readonly property color cAccent: Theme.uiAccent
    readonly property color cOnAccent: Theme.uiOnAccent
    readonly property color cBorder: Theme.uiBorder
    readonly property color cBorderActive: Theme.uiBorderActive
    readonly property color cDanger: Theme.uiDanger
    readonly property color cSuccess: Theme.uiSuccess
    readonly property color cWarning: Theme.uiWarning
    readonly property color cInfo: Theme.uiInfo
    readonly property string fDisplay: Theme.uiFontDisplay
    readonly property string fMono: Theme.uiFontMono
    function r(n) { return Theme.uiRad(n); }
    function d(ms) { return Theme.uiDur(ms); }
    function fs(n) { return Math.max(9, Math.round(n * Theme.uiFontScale)); }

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

    visible: overlayVisible || winBox.opacity > 0.01
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "devx-network"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: overlayVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    function fmtRate(bytesPerSec) {
        if (bytesPerSec >= 1048576) return (bytesPerSec / 1048576.0).toFixed(1) + " MB/s";
        if (bytesPerSec >= 1024) return Math.round(bytesPerSec / 1024.0) + " KB/s";
        return Math.round(bytesPerSec) + " B/s";
    }

    function open() {
        overlayVisible = true;
        animShown = true;
        errorText = "";
        forgetConfirmCon = "";
        refreshStatus();
        keyCatcher.forceActiveFocus();
        if (Theme.uiIsManga) mangaChrome.triggerImpact();
    }

    function close() {
        overlayVisible = false;
        animShown = false;
        pendingSsid = "";
        passInput.text = "";
        forgetConfirmCon = "";
    }

    function toggle() {
        if (overlayVisible) close();
        else open();
    }

    function applyState(data) {
        if (!data) return;
        nmcliOk = data.nmcliOk !== undefined ? !!data.nmcliOk : nmcliOk;
        qrencodeOk = data.qrencodeOk !== undefined ? !!data.qrencodeOk : qrencodeOk;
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
        if (data.usbTether) usbTether = data.usbTether;
        if (data.message) statusText = String(data.message);
        errorText = data.error ? String(data.error) : "";
    }

    function runHelper(args, stdinObj, cb) {
        if (busy) return;
        busy = true;
        const p = procFactory.createObject(root, {
            command: ["python3", root.helperPath].concat(args),
            stdinEnabled: stdinObj !== null && stdinObj !== undefined
        });
        p.done.connect(out => {
            busy = false;
            try {
                const parsed = JSON.parse((out || "").trim() || "{}");
                if (cb) cb(parsed);
                else applyState(parsed);
            } catch (e) {
                errorText = "Helper parse error";
            }
            p.destroy();
        });
        if (stdinObj !== null && stdinObj !== undefined) {
            p.started.connect(() => {
                p.write(JSON.stringify(stdinObj) + "\n");
            });
        }
        p.running = true;
    }

    function refreshStatus() {
        runHelper(["status"], null, null);
    }

    function rescanWifi() {
        statusText = "Scanning networks…";
        runHelper(["rescan"], null, null);
    }

    function connectNetwork(net) {
        if (!net) return;
        if (net.active) {
            runHelper(["disconnect", net.conName || root.wifiIface], null, null);
            return;
        }
        if (net.saved || !net.secured) {
            statusText = "Connecting to " + net.ssid + "…";
            runHelper(["connect-stdin"], {
                ssid: net.ssid,
                password: "",
                security: net.security,
                saved: net.saved,
                conName: net.conName || net.ssid
            }, null);
        } else {
            pendingSsid = net.ssid;
            pendingSecurity = net.security;
            pendingConName = net.conName || net.ssid;
            pendingSaved = net.saved;
            passInput.text = "";
            Qt.callLater(() => passInput.forceActiveFocus());
        }
    }

    function submitPassword() {
        if (pendingSsid === "") return;
        const pw = passInput.text;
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
        passInput.text = "";
        statusText = "Connecting securely…";
        runHelper(["connect-stdin"], payload, null);
        keyCatcher.forceActiveFocus();
    }

    function generateActiveQr() {
        if (!activeWifi) {
            qrError = "No active Wi-Fi connection";
            qrMatrix = [];
            return;
        }
        qrLoading = true;
        qrError = "";
        qrLabel = activeWifi.ssid;
        currentTab = 2;
        const p = procFactory.createObject(root, {
            command: ["python3", root.helperPath, "qr-stdin"],
            stdinEnabled: true
        });
        p.done.connect(out => {
            qrLoading = false;
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                if (res.ok && Array.isArray(res.matrix)) {
                    qrMatrix = res.matrix;
                    qrLabel = res.ssid + " · " + res.auth;
                    qrError = "";
                } else {
                    qrMatrix = [];
                    qrError = res.error || "QR generation failed";
                }
            } catch (e) {
                qrMatrix = [];
                qrError = "QR parse error";
            }
            p.destroy();
        });
        p.started.connect(() => {
            p.write(JSON.stringify({
                mode: "active",
                conName: activeWifi.conName,
                ssid: activeWifi.ssid
            }) + "\n");
        });
        p.running = true;
    }

    function generateCustomQr() {
        if (customQrSsid.trim() === "") {
            qrError = "Enter hotspot SSID";
            return;
        }
        qrLoading = true;
        qrError = "";
        const p = procFactory.createObject(root, {
            command: ["python3", root.helperPath, "qr-stdin"],
            stdinEnabled: true
        });
        p.done.connect(out => {
            qrLoading = false;
            try {
                const res = JSON.parse((out || "").trim() || "{}");
                if (res.ok && Array.isArray(res.matrix)) {
                    qrMatrix = res.matrix;
                    qrLabel = res.ssid + " · " + res.auth;
                    qrError = "";
                } else {
                    qrMatrix = [];
                    qrError = res.error || "QR generation failed";
                }
            } catch (e) {
                qrMatrix = [];
                qrError = "QR parse error";
            }
            p.destroy();
        });
        p.started.connect(() => {
            p.write(JSON.stringify({
                mode: "custom",
                ssid: customQrSsid.trim(),
                password: customQrPass,
                auth: customQrAuth
            }) + "\n");
        });
        p.running = true;
    }

    Component {
        id: procFactory
        Process {
            id: p
            property string buf: ""
            signal done(string output)
            stdout: SplitParser {
                splitMarker: ""
                onRead: chunk => { p.buf += chunk; }
            }
            onExited: p.done(p.buf)
        }
    }

    // Live RX/TX sampling via /sys/class/net/<iface>/statistics/{rx,tx}_bytes (ONLY while open)
    FileView {
        id: rxFile
        path: (root.overlayVisible && root.activeIface !== "") ? ("/sys/class/net/" + root.activeIface + "/statistics/rx_bytes") : ""
        blockLoading: false
        onLoaded: {
            const v = parseFloat((text() || "").trim());
            if (!isNaN(v)) root._curRxRaw = v;
        }
    }
    FileView {
        id: txFile
        path: (root.overlayVisible && root.activeIface !== "") ? ("/sys/class/net/" + root.activeIface + "/statistics/tx_bytes") : ""
        blockLoading: false
        onLoaded: {
            const v = parseFloat((text() || "").trim());
            if (!isNaN(v)) root._curTxRaw = v;
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.overlayVisible && root.activeIface !== ""
        triggeredOnStart: true
        onTriggered: {
            rxFile.reload();
            txFile.reload();
            const now = Date.now();
            if (root._curRxRaw >= 0 && root._curTxRaw >= 0) {
                if (root.prevRx >= 0 && root.prevSampleMs > 0) {
                    const dt = Math.max(0.25, (now - root.prevSampleMs) / 1000.0);
                    root.rxBps = Math.max(0, (root._curRxRaw - root.prevRx) / dt);
                    root.txBps = Math.max(0, (root._curTxRaw - root.prevTx) / dt);
                    let rH = root.rxHist.slice(-27);
                    let tH = root.txHist.slice(-27);
                    rH.push(root.rxBps);
                    tH.push(root.txBps);
                    root.rxHist = rH;
                    root.txHist = tH;
                    sparkCanvas.requestPaint();
                }
                root.prevRx = root._curRxRaw;
                root.prevTx = root._curTxRaw;
                root.prevSampleMs = now;
            }
        }
    }

    onActiveIfaceChanged: {
        prevRx = -1; prevTx = -1; prevSampleMs = 0;
        _curRxRaw = -1; _curTxRaw = -1;
    }

    Component.onDestruction: {
        busy = false;
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.overlayVisible

        Keys.onEscapePressed: {
            if (root.pendingSsid !== "") {
                root.pendingSsid = "";
                passInput.text = "";
            } else if (root.forgetConfirmCon !== "") {
                root.forgetConfirmCon = "";
            } else {
                root.close();
            }
        }

        Keys.onPressed: (event) => {
            if (passInput.activeFocus || customSsidField.activeFocus || customPassField.activeFocus) return;
            if (event.key === Qt.Key_J || event.key === Qt.Key_Down) {
                if (root.currentTab === 0 && root.networks.length > 0) {
                    root.selectedIdx = Math.min(root.networks.length - 1, root.selectedIdx + 1);
                    wifiList.positionViewAtIndex(root.selectedIdx, ListView.Contain);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_K || event.key === Qt.Key_Up) {
                if (root.currentTab === 0 && root.networks.length > 0) {
                    root.selectedIdx = Math.max(0, root.selectedIdx - 1);
                    wifiList.positionViewAtIndex(root.selectedIdx, ListView.Contain);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.currentTab === 0 && root.networks[root.selectedIdx]) {
                    root.connectNetwork(root.networks[root.selectedIdx]);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                root.rescanWifi();
                event.accepted = true;
            } else if (event.key === Qt.Key_1) {
                root.currentTab = 0; event.accepted = true;
            } else if (event.key === Qt.Key_2) {
                root.currentTab = 1; event.accepted = true;
            } else if (event.key === Qt.Key_3) {
                root.currentTab = 2; event.accepted = true;
            }
        }

        // Backdrop
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("#000000", root.isDark ? 0.48 : 0.24)
            opacity: winBox.opacity
            MouseArea { anchors.fill: parent; onClicked: root.close() }
        }

        // Main panel
        Rectangle {
            id: winBox
            width: Math.min(620, parent.width - 36)
            height: Math.min(720, parent.height - 44)
            anchors.centerIn: parent
            radius: root.r(22)
            color: Qt.alpha(root.cBg, Theme.uiSolid ? 1.0 : Math.max(0.84, Theme.uiAlpha))
            border.width: 1
            border.color: root.cBorder
            clip: true

            opacity: root.animShown ? 1.0 : 0.0
            scale: root.animShown ? 1.0 : Theme.uiOpenScale
            Behavior on opacity { NumberAnimation { duration: root.d(170); easing.type: Theme.uiEaseStd } }
            Behavior on scale { NumberAnimation { duration: root.d(210); easing.type: Theme.uiEaseEmph; easing.overshoot: Theme.uiOvershoot * 0.5 } }

            MouseArea { anchors.fill: parent }

            MangaEditChrome_UI {
                id: mangaChrome
                visible: root.overlayVisible && Theme.uiIsManga
                fxEnabled: root.overlayVisible && Theme.uiFxEnabled
                accent: root.cAccent
                radius: winBox.radius
                isDark: root.isDark
                perfMode: Theme.uiPerfMode
                tagText: "DEVX // NETWORK"
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12
                z: 2

                // 1. Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    WindowControls_UI {
                        onCloseRequested: root.close()
                        onMinimizeRequested: root.close()
                        onMaximizeToggled: {}
                    }

                    Column {
                        spacing: 1
                        Text {
                            text: "Network"
                            font.family: root.fDisplay
                            font.pixelSize: root.fs(16)
                            font.bold: true
                            color: root.cText
                        }
                        Text {
                            text: root.activeWifi
                                  ? (root.activeWifi.ssid + (root.activeWifi.band ? " · " + root.activeWifi.band : "") + (root.activeWifi.ip ? " · " + root.activeWifi.ip : ""))
                                  : (root.flightMode ? "FLIGHT MODE" : (root.wifiEnabled ? "DISCONNECTED" : "WI-FI OFF"))
                            font.family: root.fMono
                            font.pixelSize: root.fs(10)
                            color: root.activeWifi ? root.cAccent : root.cTextDim
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Wi-Fi toggle
                    Rectangle {
                        height: 28; width: wfTogTxt.implicitWidth + 18; radius: root.r(9)
                        color: root.wifiEnabled ? root.cAccent : root.cElevated
                        border.width: 1; border.color: root.wifiEnabled ? root.cAccent : root.cBorder
                        Text {
                            id: wfTogTxt; anchors.centerIn: parent
                            text: root.wifiEnabled ? "󰤨 ON" : "󰤭 OFF"
                            font.family: root.fMono; font.pixelSize: root.fs(10); font.bold: true
                            color: root.wifiEnabled ? root.cOnAccent : root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: root.runHelper(["radio", root.wifiEnabled ? "wifi_off" : "wifi_on"], null, null)
                        }
                    }

                    // Flight mode toggle
                    Rectangle {
                        height: 28; width: flTogTxt.implicitWidth + 14; radius: root.r(9)
                        color: root.flightMode ? root.cWarning : root.cElevated
                        border.width: 1; border.color: root.flightMode ? root.cWarning : root.cBorder
                        Text {
                            id: flTogTxt; anchors.centerIn: parent
                            text: "󰀝"
                            font.family: root.fMono; font.pixelSize: root.fs(12)
                            color: root.flightMode ? "#111216" : root.cTextDim
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: root.runHelper(["radio", root.flightMode ? "flight_off" : "flight_on"], null, null)
                        }
                    }

                    // Rescan
                    Rectangle {
                        height: 28; width: scTxt.implicitWidth + 16; radius: root.r(9)
                        color: root.cElevated; border.width: 1; border.color: scMa.containsMouse ? root.cAccent : root.cBorder
                        Text {
                            id: scTxt; anchors.centerIn: parent
                            text: root.busy ? "…" : "󰑐"
                            font.family: root.fMono; font.pixelSize: root.fs(12)
                            color: root.cText
                        }
                        MouseArea {
                            id: scMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.rescanWifi()
                        }
                    }
                }

                // 2. Live RX/TX mini speed monitor
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    radius: root.r(12)
                    color: root.cCard
                    border.width: 1
                    border.color: root.cBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Column {
                            spacing: 2
                            Text {
                                text: root.activeIface !== "" ? root.activeIface.toUpperCase() : "OFFLINE"
                                font.family: root.fMono; font.pixelSize: root.fs(9); font.bold: true; color: root.cTextDim
                            }
                            Row {
                                spacing: 10
                                Text {
                                    text: "↓ " + root.fmtRate(root.rxBps)
                                    font.family: root.fMono; font.pixelSize: root.fs(11); font.bold: true; color: root.cInfo
                                }
                                Text {
                                    text: "↑ " + root.fmtRate(root.txBps)
                                    font.family: root.fMono; font.pixelSize: root.fs(11); font.bold: true; color: root.cSuccess
                                }
                            }
                        }

                        Canvas {
                            id: sparkCanvas
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.topMargin: 8
                            Layout.bottomMargin: 8
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                const rH = root.rxHist;
                                const tH = root.txHist;
                                if (rH.length < 2) return;
                                let maxV = 1024;
                                for (let i = 0; i < rH.length; i++) maxV = Math.max(maxV, rH[i], tH[i] || 0);
                                const stepX = width / Math.max(1, rH.length - 1);

                                ctx.beginPath();
                                ctx.strokeStyle = root.cInfo;
                                ctx.lineWidth = 1.6;
                                for (let i = 0; i < rH.length; i++) {
                                    const x = i * stepX;
                                    const y = height - (rH[i] / maxV) * (height - 2) - 1;
                                    if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                                }
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.strokeStyle = root.cSuccess;
                                ctx.lineWidth = 1.2;
                                for (let i = 0; i < tH.length; i++) {
                                    const x = i * stepX;
                                    const y = height - (tH[i] / maxV) * (height - 2) - 1;
                                    if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                                }
                                ctx.stroke();
                            }
                        }
                    }
                }

                // 3. Tabs
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [
                            { idx: 0, label: "Wi-Fi (" + root.networks.length + ")" },
                            { idx: 1, label: "VPN & USB" },
                            { idx: 2, label: "QR Share" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: root.currentTab === modelData.idx
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: root.r(10)
                            color: sel ? root.cAccent : root.cCard
                            border.width: 1
                            border.color: sel ? root.cAccent : root.cBorder
                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: root.fMono; font.pixelSize: root.fs(10); font.bold: sel
                                color: sel ? root.cOnAccent : root.cTextDim
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.currentTab = modelData.idx
                            }
                        }
                    }
                }

                // Status / error line
                Rectangle {
                    visible: root.errorText !== "" || root.statusText !== ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: root.r(8)
                    color: Qt.alpha(root.errorText !== "" ? root.cDanger : root.cAccent, 0.14)
                    border.width: 1
                    border.color: Qt.alpha(root.errorText !== "" ? root.cDanger : root.cAccent, 0.40)

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 10; anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: root.errorText !== "" ? root.errorText : root.statusText
                        font.family: root.fMono; font.pixelSize: root.fs(10)
                        color: root.errorText !== "" ? root.cDanger : root.cText
                    }
                }

                // Inline password prompt
                Rectangle {
                    id: passBox
                    visible: root.pendingSsid !== ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: 74
                    radius: root.r(12)
                    color: root.cElevated
                    border.width: 1
                    border.color: root.cAccent

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: "Password for " + root.pendingSsid + " (" + root.pendingSecurity + ")"
                                font.family: root.fMono; font.pixelSize: root.fs(10); font.bold: true
                                color: root.cText; elide: Text.ElideRight
                            }
                            Text {
                                text: "Cancel"
                                font.family: root.fMono; font.pixelSize: root.fs(10); color: root.cTextDim
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.pendingSsid = ""; passInput.text = ""; }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            TextField {
                                id: passInput
                                Layout.fillWidth: true
                                implicitHeight: 30
                                echoMode: TextInput.Password
                                placeholderText: "Enter WPA/PSK password…"
                                font.family: root.fMono; font.pixelSize: root.fs(11)
                                color: root.cText
                                placeholderTextColor: root.cTextDim
                                background: Rectangle {
                                    radius: root.r(8); color: root.cCard; border.width: 1
                                    border.color: passInput.activeFocus ? root.cAccent : root.cBorder
                                }
                                onAccepted: root.submitPassword()
                            }
                            Rectangle {
                                Layout.preferredWidth: 84; Layout.preferredHeight: 30; radius: root.r(8)
                                color: root.cAccent
                                Text {
                                    anchors.centerIn: parent; text: "CONNECT"
                                    font.family: root.fMono; font.pixelSize: root.fs(10); font.bold: true; color: root.cOnAccent
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.submitPassword() }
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
                        spacing: 6
                        model: root.networks
                        boundsBehavior: Flickable.StopAtBounds

                        Text {
                            anchors.centerIn: parent
                            visible: root.networks.length === 0
                            text: root.nmcliOk
                                  ? (root.wifiEnabled ? "No networks found — press R to scan" : "Wi-Fi is disabled")
                                  : "nmcli not installed (sudo pacman -S networkmanager)"
                            font.family: root.fMono; font.pixelSize: root.fs(11); color: root.cTextDim
                        }

                        delegate: Rectangle {
                            id: netRow
                            required property var modelData
                            required property int index
                            readonly property bool isSel: root.selectedIdx === index
                            width: wifiList.width
                            height: 58
                            radius: root.r(12)
                            color: modelData.active
                                   ? Qt.alpha(root.cAccent, root.isDark ? 0.16 : 0.12)
                                   : (isSel || rowMa.containsMouse ? root.cElevated : root.cCard)
                            border.width: 1
                            border.color: modelData.active ? root.cAccent : (isSel ? root.cBorderActive : root.cBorder)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12; anchors.rightMargin: 10
                                spacing: 10

                                // Signal bars
                                Text {
                                    text: modelData.signal >= 75 ? "󰤨" : (modelData.signal >= 50 ? "󰤥" : (modelData.signal >= 25 ? "󰤢" : "󰤟"))
                                    font.family: root.fMono; font.pixelSize: root.fs(15)
                                    color: modelData.active ? root.cAccent : root.cText
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    RowLayout {
                                        spacing: 6
                                        Text {
                                            text: modelData.ssid
                                            font.family: root.fDisplay; font.pixelSize: root.fs(12); font.bold: true
                                            color: root.cText; elide: Text.ElideRight; Layout.maximumWidth: 230
                                        }
                                        Rectangle {
                                            visible: modelData.band !== ""
                                            height: 16; width: bandT.implicitWidth + 8; radius: root.r(4)
                                            color: Qt.alpha(root.cInfo, 0.16)
                                            Text { id: bandT; anchors.centerIn: parent; text: modelData.band; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cInfo }
                                        }
                                        Rectangle {
                                            visible: modelData.active
                                            height: 16; width: actT.implicitWidth + 8; radius: root.r(4)
                                            color: Qt.alpha(root.cSuccess, 0.18)
                                            Text { id: actT; anchors.centerIn: parent; text: "ACTIVE"; font.family: root.fMono; font.pixelSize: 9; font.bold: true; color: root.cSuccess }
                                        }
                                        Rectangle {
                                            visible: modelData.saved && !modelData.active
                                            height: 16; width: savT.implicitWidth + 8; radius: root.r(4)
                                            color: Qt.alpha(root.cText, 0.08)
                                            Text { id: savT; anchors.centerIn: parent; text: "SAVED"; font.family: root.fMono; font.pixelSize: 9; color: root.cTextDim }
                                        }
                                    }
                                    Text {
                                        text: modelData.signal + "% · " + modelData.security + (modelData.freq ? " · " + modelData.freq : "")
                                        font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                    }
                                }

                                // QR button for active network
                                Rectangle {
                                    visible: modelData.active
                                    height: 26; width: 36; radius: root.r(7)
                                    color: root.cElevated; border.width: 1; border.color: root.cBorder
                                    Text { anchors.centerIn: parent; text: "QR"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.generateActiveQr() }
                                }

                                // Forget button (2-step)
                                Rectangle {
                                    id: fgBtn
                                    visible: modelData.saved
                                    readonly property bool armed: root.forgetConfirmCon === modelData.conName
                                    height: 26; width: fgT.implicitWidth + 12; radius: root.r(7)
                                    color: armed ? root.cDanger : "transparent"
                                    border.width: 1; border.color: armed ? root.cDanger : root.cBorder
                                    Text {
                                        id: fgT; anchors.centerIn: parent
                                        text: fgBtn.armed ? "DEL?" : "󰆴"
                                        font.family: root.fMono; font.pixelSize: 10
                                        color: fgBtn.armed ? "#FFFFFF" : root.cTextDim
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.forgetConfirmCon === netRow.modelData.conName) {
                                                root.forgetConfirmCon = "";
                                                root.runHelper(["forget", netRow.modelData.conName], null, null);
                                            } else {
                                                root.forgetConfirmCon = netRow.modelData.conName;
                                            }
                                        }
                                    }
                                }

                                // Connect / Disconnect button
                                Rectangle {
                                    height: 26; width: cnT.implicitWidth + 14; radius: root.r(7)
                                    color: modelData.active ? root.cCard : root.cAccent
                                    border.width: 1; border.color: modelData.active ? root.cBorder : root.cAccent
                                    Text {
                                        id: cnT; anchors.centerIn: parent
                                        text: modelData.active ? "OFF" : "JOIN"
                                        font.family: root.fMono; font.pixelSize: 10; font.bold: true
                                        color: modelData.active ? root.cText : root.cOnAccent
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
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

                    // TAB 1: VPN & USB Tethering
                    Flickable {
                        visible: root.currentTab === 1
                        anchors.fill: parent
                        contentHeight: vuCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: vuCol
                            width: parent.width
                            spacing: 10

                            // VPN Section
                            Text {
                                text: "VPN & TUNNELS"
                                font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent
                            }

                            Rectangle {
                                visible: root.vpns.length === 0
                                Layout.fillWidth: true; Layout.preferredHeight: 46; radius: root.r(10)
                                color: root.cCard; border.width: 1; border.color: root.cBorder
                                Text {
                                    anchors.centerIn: parent
                                    text: "No VPN profiles or active wg/tun/tailscale interfaces"
                                    font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                }
                            }

                            Repeater {
                                model: root.vpns
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true; Layout.preferredHeight: 54; radius: root.r(12)
                                    color: modelData.active ? Qt.alpha(root.cSuccess, 0.12) : root.cCard
                                    border.width: 1; border.color: modelData.active ? root.cSuccess : root.cBorder

                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                                        Text {
                                            text: "󰦝"; font.family: root.fMono; font.pixelSize: 15
                                            color: modelData.active ? root.cSuccess : root.cTextDim
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 2
                                            Text {
                                                text: modelData.name + "  [" + modelData.type.toUpperCase() + "]"
                                                font.family: root.fDisplay; font.pixelSize: root.fs(12); font.bold: true; color: root.cText
                                            }
                                            Text {
                                                text: modelData.active
                                                      ? ((modelData.ip || "active") + (modelData.uptime ? " · up " + modelData.uptime : ""))
                                                      : "Configured · inactive"
                                                font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                            }
                                        }
                                        Rectangle {
                                            visible: modelData.source === "nm"
                                            height: 26; width: 58; radius: root.r(7)
                                            color: modelData.active ? root.cCard : root.cAccent
                                            border.width: 1; border.color: modelData.active ? root.cBorder : root.cAccent
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.active ? "DOWN" : "UP"
                                                font.family: root.fMono; font.pixelSize: 10; font.bold: true
                                                color: modelData.active ? root.cText : root.cOnAccent
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runHelper(["vpn-toggle", modelData.name, modelData.active ? "down" : "up"], null, null)
                                            }
                                        }
                                    }
                                }
                            }

                            // USB Tethering Section
                            Text {
                                Layout.topMargin: 6
                                text: "USB TETHERING (ANDROID / IPHONE)"
                                font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cAccent
                            }

                            Rectangle {
                                visible: !root.usbTether.interfaces || root.usbTether.interfaces.length === 0
                                Layout.fillWidth: true; Layout.preferredHeight: 62; radius: root.r(12)
                                color: root.cCard; border.width: 1
                                border.color: root.usbTether.phoneDetected ? root.cWarning : root.cBorder

                                Column {
                                    anchors.centerIn: parent; spacing: 3
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: root.usbTether.phoneDetected
                                              ? ("Phone detected: " + (root.usbTether.phoneNames || []).join(", "))
                                              : "No USB tethering interface detected"
                                        font.family: root.fDisplay; font.pixelSize: root.fs(12); font.bold: true
                                        color: root.usbTether.phoneDetected ? root.cWarning : root.cTextDim
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: root.usbTether.phoneDetected
                                              ? "Cable connected — enable USB Tethering on the phone"
                                              : "Plug in Android/iPhone and enable USB Tethering"
                                        font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                    }
                                }
                            }

                            Repeater {
                                model: root.usbTether.interfaces || []
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true; Layout.preferredHeight: 60; radius: root.r(12)
                                    color: modelData.connected ? Qt.alpha(root.cInfo, 0.12) : root.cCard
                                    border.width: 1; border.color: modelData.connected ? root.cInfo : root.cBorder

                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                                        Text { text: "󰄜"; font.family: root.fMono; font.pixelSize: 16; color: modelData.connected ? root.cInfo : root.cTextDim }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 2
                                            Text {
                                                text: modelData.kind + " · " + modelData.iface + " (" + modelData.driver + ")"
                                                font.family: root.fDisplay; font.pixelSize: root.fs(12); font.bold: true; color: root.cText
                                            }
                                            Text {
                                                text: "Link: " + modelData.linkState
                                                      + (modelData.ip ? " · IP " + modelData.ip : "")
                                                      + (modelData.gateway ? " · GW " + modelData.gateway : "")
                                                font.family: root.fMono; font.pixelSize: 10; color: root.cTextDim
                                            }
                                        }
                                        Rectangle {
                                            height: 26; width: 68; radius: root.r(7)
                                            color: modelData.connected ? root.cCard : root.cAccent
                                            border.width: 1; border.color: modelData.connected ? root.cBorder : root.cAccent
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.connected ? "OFF" : "CONNECT"
                                                font.family: root.fMono; font.pixelSize: 10; font.bold: true
                                                color: modelData.connected ? root.cText : root.cOnAccent
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runHelper(["usb-toggle", modelData.iface, modelData.connected ? "down" : "up"], null, null)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // TAB 2: QR Share (Active Wi-Fi or Custom Hotspot)
                    Flickable {
                        visible: root.currentTab === 2
                        anchors.fill: parent
                        contentHeight: qrCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: qrCol
                            width: parent.width
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 32; radius: root.r(9)
                                    color: root.cAccent
                                    Text {
                                        anchors.centerIn: parent
                                        text: root.activeWifi ? ("QR FOR ACTIVE: " + root.activeWifi.ssid) : "NO ACTIVE WI-FI"
                                        font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cOnAccent
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.generateActiveQr() }
                                }
                            }

                            // Custom Hotspot QR generator
                            Rectangle {
                                Layout.fillWidth: true; implicitHeight: custCol.implicitHeight + 20; radius: root.r(12)
                                color: root.cCard; border.width: 1; border.color: root.cBorder
                                ColumnLayout {
                                    id: custCol
                                    anchors.fill: parent; anchors.margins: 10; spacing: 8
                                    Text { text: "CUSTOM / HOTSPOT QR"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cTextDim }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        TextField {
                                            id: customSsidField
                                            Layout.fillWidth: true; implicitHeight: 30
                                            placeholderText: "Hotspot SSID"
                                            text: root.customQrSsid
                                            onTextChanged: root.customQrSsid = text
                                            font.family: root.fMono; font.pixelSize: 11; color: root.cText; placeholderTextColor: root.cTextDim
                                            background: Rectangle { radius: root.r(8); color: root.cElevated; border.width: 1; border.color: customSsidField.activeFocus ? root.cAccent : root.cBorder }
                                        }
                                        TextField {
                                            id: customPassField
                                            Layout.fillWidth: true; implicitHeight: 30
                                            echoMode: TextInput.Password
                                            placeholderText: "Password"
                                            text: root.customQrPass
                                            onTextChanged: root.customQrPass = text
                                            font.family: root.fMono; font.pixelSize: 11; color: root.cText; placeholderTextColor: root.cTextDim
                                            background: Rectangle { radius: root.r(8); color: root.cElevated; border.width: 1; border.color: customPassField.activeFocus ? root.cAccent : root.cBorder }
                                        }
                                        Rectangle {
                                            Layout.preferredWidth: 74; Layout.preferredHeight: 30; radius: root.r(8)
                                            color: root.cElevated; border.width: 1; border.color: root.cBorder
                                            Text { anchors.centerIn: parent; text: "BUILD"; font.family: root.fMono; font.pixelSize: 10; font.bold: true; color: root.cText }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.generateCustomQr() }
                                        }
                                    }
                                }
                            }

                            // QR Canvas Preview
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
