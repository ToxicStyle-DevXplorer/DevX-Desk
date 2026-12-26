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
    property alias qrGenProc: _qrGenProc
    property alias wifiScanProc: _wifiScanProc
    property string filterId: "network"
    property string icon: airplaneMode ? "󰀝" : (usbTetherActive ? "󰕓" : (ethActive ? "󰈀" : "󰤨"))
    property string label: "NET"
    property bool expanded: false
    property bool isCurrentTab: false
    property bool isCompactTab: false
    readonly property bool hasActiveDrawer: activeDrawer !== ""
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    readonly property string islandHelperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/island_helper"

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: root.sty.dur(150)
    readonly property int animSmooth: root.sty.dur(280)

    // --- Динамическая высота: 88 компактный -> 144 с панелью инструментов ---
    property string activeDrawer: "" // "", "wifi", "qr", "dev"
    property string _lastDrawer: ""
    readonly property real expandedHeight: activeDrawer !== "" ? 144 : 88

    onActiveDrawerChanged: {
        if (activeDrawer !== "") _lastDrawer = activeDrawer;
    }

    // --- 1. Скорость трафика, пинг, джиттер и дневной лимит ---
    property real rxBytesPerSec: 0
    property real txBytesPerSec: 0
    property string rxRateText: "0K"
    property string txRateText: "0K"
    readonly property bool hasActiveTraffic: (rxBytesPerSec + txBytesPerSec) > 102400
    readonly property real channelLoadRatio: Math.min(1.0, (rxBytesPerSec + txBytesPerSec) / 12500000.0)
    property real _prevRxBytes: -1
    property real _prevTxBytes: -1
    property double _lastSampleMs: 0
    property real logoSpinAngle: 0

    Behavior on logoSpinAngle {
        enabled: root.sty.allowAnims
        NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
    }

    property int pingMs: 18
    property int gwPingMs: 2
    property int jitterMs: 2
    property bool internetOnline: true
    property bool captivePortalDetected: false
    property string portalUrl: "http://nmcheck.gnome.org/check_network_status.txt"
    readonly property color pingColor: !internetOnline ? root.sty.dangerSolid : (pingMs < 40 ? root.sty.successSolid : (pingMs <= 120 ? root.sty.warningSolid : root.sty.dangerSolid))

    property string todayRxText: "0.0G"
    property string todayTxText: "0M"

    // --- 2. Интерфейсы, Wi-Fi эфир, USB-тетеринг, Hotspot ---
    property bool airplaneMode: false
    property bool usbTetherActive: false
    property string usbIfaceName: ""
    property bool ethActive: false
    property string ethLinkSpeed: "1000Mb/s"
    property string activeIface: "wlan0"
    property string wifiIface: "wlan0"
    property string ssidName: SystemState.wifiSsid || "Offline"
    property string bssidAddr: "--:--:--:--:--:--"
    property int signalDbm: -54
    property int signalPct: 86
    property string wifiBand: "5 GHz"
    property string wifiStandard: "Wi-Fi 6"
    property string wifiChanWidth: "CH 149"
    property int rxTxDrops: 0
    property int reconnectsHour: 0
    readonly property bool isEduroam: {
        let s = ssidName.toLowerCase();
        for (let i = 0; i < Config.enterpriseSsidKeywords.length; i++) {
            if (s.indexOf(String(Config.enterpriseSsidKeywords[i]).toLowerCase()) !== -1) return true;
        }
        return false;
    }

    property bool isMetered: false
    property bool hotspotActive: false
    property string hotspotPass: Config.hotspotDefaultPass || "devx2026"
    property bool autoOffWifiOnCable: true
    property var nearbyNetworks: []
    property var qrMatrix: []
    property string qrPlainText: ""
    property bool qrNoPsk: false

    // --- 3. IP, Gateway, WAN, VPN, DNS, Proxy, Firewall, DevOps ---
    property string localIp: "127.0.0.1"
    property string subnetMask: "/24"
    property string gatewayIp: "192.168.1.1"
    property string wanIpMasked: "--.--.*.*"
    property string wanCountry: "UZ"
    property string wanIsp: "ISP"
    property string _lastWanFetchKey: ""
    property int ifaceMtu: 1500

    property bool vpnActive: false
    property string vpnName: "VPN OFF"
    property bool killSwitchActive: false
    readonly property var dnsModes: ["Auto", "1.1.1.1", "AdGuard", "8.8.8.8"]
    property int dnsModeIdx: 0
    property bool proxyActive: false
    property bool gitProxyActive: false
    property bool ipv6Disabled: false
    property bool firewallActive: true
    property bool mdnsActive: true
    property bool syncthingActive: false
    property int sshSessionCount: 0

    onExpandedChanged: {
        if (expanded && isCurrentTab) {
            if (!fastNetProc.running) fastNetProc.running = true;
            if (!slowNetProc.running) slowNetProc.running = true;
            if (activeDrawer === "wifi" && !_wifiScanProc.running) _wifiScanProc.running = true;
            if (activeDrawer === "qr" && !_qrGenProc.running) _qrGenProc.running = true;
        } else if (!expanded && activeDrawer !== "") {
            activeDrawer = "";
        }
    }

    onIsCurrentTabChanged: {
        if (isCurrentTab) {
            if (!fastNetProc.running) fastNetProc.running = true;
            if (!slowNetProc.running) slowNetProc.running = true;
        }
    }

    Component.onDestruction: {
        fastNetProc.running = false;
        pingProc.running = false;
        slowNetProc.running = false;
        _wifiScanProc.running = false;
        _qrGenProc.running = false;
        fastNetTimer.stop();
        pingTimer.stop();
        slowNetTimer.stop();
    }

    function fmtBytesRate(bps: real): string {
        if (bps >= 1048576) return (bps / 1048576).toFixed(1) + "M";
        if (bps >= 1024) return Math.round(bps / 1024) + "K";
        return Math.round(bps) + "B";
    }

    function refreshAllNet(showBurst: bool): void {
        root.logoSpinAngle += 360;
        if (!fastNetProc.running) fastNetProc.running = true;
        if (!pingProc.running) {
            pingProc.gw = root.gatewayIp;
            pingProc.checkGw = true;
            pingProc.running = true;
        }
        if (showBurst) {
            root.requestBurst("󰑐", "NET SYNCED", root.sty.accent, 1600, "");
        }
    }

    function onMiddleAction(): void {
        root.requestCollapse();
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "open-tui"]);
    }

    function copyText(txt, badge: string): void {
        Quickshell.execDetached(["wl-copy", "--", String(txt)]);
        root.requestBurst("󰆏", badge, root.sty.successSolid, 2500, "");
    }

    function toggleAirplaneMode(): void {
        airplaneMode = !airplaneMode;
        Quickshell.execDetached(["rfkill", airplaneMode ? "block" : "unblock", "all"]);
        root.requestBurst(airplaneMode ? "󰀝" : "󰤨", airplaneMode ? "AIRPLANE ON" : "RADIO ON", airplaneMode ? root.sty.warningSolid : root.sty.successSolid, 2800, "");
    }

    function toggleMetered(): void {
        isMetered = !isMetered;
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "metered", isMetered ? "yes" : "no"]);
        root.requestBurst("󰓅", isMetered ? "METERED ON" : "UNLIMITED", isMetered ? root.sty.warningSolid : root.sty.successSolid, 2800, "");
    }

    function toggleHotspot(): void {
        hotspotActive = !hotspotActive;
        if (hotspotActive) {
            Quickshell.execDetached([root.islandHelperPath, "--net-action", "hotspot-on", root.wifiIface, root.hotspotPass, Config.hotspotSsid || "DevX-Hotspot"]);
            root.requestBurst("󰀃", "HOTSPOT ON", "#06B6D4", 3000, "");
        } else {
            Quickshell.execDetached([root.islandHelperPath, "--net-action", "hotspot-off"]);
            root.requestBurst("󰀃", "HOTSPOT OFF", root.sty.textDim, 2500, "");
        }
    }

    function regenHotspotPass(): void {
        hotspotPass = "net" + Math.floor(1000 + Math.random() * 9000);
        if (hotspotActive) {
            Quickshell.execDetached([root.islandHelperPath, "--net-action", "hotspot-regen", root.wifiIface, root.hotspotPass, Config.hotspotSsid || "DevX-Hotspot"]);
        }
        copyText(hotspotPass, "PASS: " + hotspotPass);
    }

    function reconnectWifi(): void {
        reconnectsHour++;
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "reconnect-wifi"]);
        root.requestBurst("󰑐", "RECONNECTING", root.sty.accent, 2800, "");
    }

    function toggleVpn(): void {
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "toggle-vpn"]);
        if (!fastNetProc.running) fastNetProc.running = true;
    }

    function cycleDns(): void {
        dnsModeIdx = (dnsModeIdx + 1) % dnsModes.length;
        let m = dnsModes[dnsModeIdx];
        let cmd = [root.islandHelperPath, "--net-action", "set-dns"];
        if (m === "1.1.1.1") cmd.push("1.1.1.1", "1.0.0.1");
        else if (m === "AdGuard") cmd.push("94.140.14.14", "94.140.15.15");
        else if (m === "8.8.8.8") cmd.push("8.8.8.8", "8.8.4.4");
        else cmd.push("auto");
        Quickshell.execDetached(cmd);
        root.requestBurst("󰇖", "DNS: " + m, root.sty.accent, 2500, "");
    }

    function runAutoHeal(): void {
        root.logoSpinAngle += 360;
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "auto-heal"]);
        root.requestBurst("󰁨", "NET HEALED", root.sty.successSolid, 3000, "");
        if (!fastNetProc.running) fastNetProc.running = true;
        if (!pingProc.running) pingProc.running = true;
    }

    function toggleProxy(): void {
        proxyActive = !proxyActive;
        Quickshell.execDetached([root.islandHelperPath, "--net-action", proxyActive ? "proxy-on" : "proxy-off"]);
        root.requestBurst("󰒍", proxyActive ? "PROXY :2080" : "PROXY OFF", proxyActive ? "#A855F7" : root.sty.textDim, 2500, "");
    }

    function toggleGitProxy(): void {
        gitProxyActive = !gitProxyActive;
        if (gitProxyActive) {
            Quickshell.execDetached(["git", "config", "--global", "http.proxy", "socks5h://127.0.0.1:1080"]);
        } else {
            Quickshell.execDetached(["git", "config", "--global", "--unset", "http.proxy"]);
        }
        root.requestBurst("󰊢", gitProxyActive ? "GIT PROXY ON" : "GIT DIRECT", root.sty.accent, 2500, "");
    }

    function spoofMacAddress(): void {
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "spoof-mac", root.wifiIface]);
        root.requestBurst("󰑓", "MAC SPOOFED", "#A855F7", 3000, "");
    }

    function toggleIpv6(): void {
        ipv6Disabled = !ipv6Disabled;
        Quickshell.execDetached(["pkexec", "sysctl", "-w", "net.ipv6.conf.all.disable_ipv6=" + (ipv6Disabled ? "1" : "0")]);
        root.requestBurst("󰩠", ipv6Disabled ? "IPv6 OFF" : "IPv6 ON", root.sty.accent, 2500, "");
    }

    function toggleKillSwitch(): void {
        killSwitchActive = !killSwitchActive;
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "killswitch", killSwitchActive ? "on" : "off"]);
        root.requestBurst("󰌾", killSwitchActive ? "KILLSWITCH ON" : "KILLSWITCH OFF", killSwitchActive ? root.sty.dangerSolid : root.sty.successSolid, 3000, "");
    }

    function toggleSyncthing(): void {
        let nextState = !syncthingActive;
        syncthingActive = nextState;
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "syncthing", nextState ? "on" : "off"]);
        root.requestBurst("󰓦", nextState ? "SYNCTHING ON" : "SYNCTHING OFF", nextState ? root.sty.successSolid : root.sty.textDim, 2500, "");
    }

    function connectAdbWifi(): void {
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "adb-wifi", root.activeIface, root.gatewayIp]);
        root.requestBurst("󰀲", "ADB WIFI SENT", root.sty.successSolid, 2500, "");
    }

    function sendClipboardToPhone(): void {
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "send-clip-phone"]);
        root.requestBurst("󰄜", "SENT TO PHONE", root.sty.info, 2500, "");
    }

    function startQuickTunnel(): void {
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "quick-tunnel"]);
        root.requestBurst("󰅟", "TUNNEL :3000", "#06B6D4", 3500, "");
    }

    function exportDiagnostics(): void {
        Quickshell.execDetached([root.islandHelperPath, "--net-action", "export-diag"]);
        root.requestBurst("󰆏", "DIAG COPIED", root.sty.successSolid, 3000, "");
    }

    // =========================================================================
    // 1. БЫСТРЫЙ ОПРОС (C++20 /proc/net/route + /sys/class/net + getifaddrs)
    // =========================================================================
    Process {
        id: fastNetProc
        command: [root.islandHelperPath, "--net-fast", root.isCurrentTab ? "1" : "0"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    root.activeIface = d.iface || "wlan0";
                    let rx = Number(d.rx) || 0;
                    let tx = Number(d.tx) || 0;
                    let usbIf = String(d.usbIf || "");
                    let newUsb = usbIf.length > 0;

                    let nowMs = Date.now();
                    if (root._prevRxBytes >= 0 && rx >= root._prevRxBytes && root._lastSampleMs > 0) {
                        let dt = Math.max(0.5, (nowMs - root._lastSampleMs) / 1000.0);
                        root.rxBytesPerSec = (rx - root._prevRxBytes) / dt;
                        root.txBytesPerSec = (tx - root._prevTxBytes) / dt;
                        root.rxRateText = root.fmtBytesRate(root.rxBytesPerSec);
                        root.txRateText = root.fmtBytesRate(root.txBytesPerSec);
                    }
                    root._prevRxBytes = rx;
                    root._prevTxBytes = tx;
                    root._lastSampleMs = nowMs;

                    if (newUsb && !root.usbTetherActive) {
                        root.requestBurst("󰕓", "USB NET READY", "#06B6D4", 3500, "");
                        if (root.autoOffWifiOnCable && SystemState.wifiEnabled) {
                            SystemState.toggleWifi();
                        }
                    }
                    root.usbTetherActive = newUsb;
                    root.usbIfaceName = usbIf;
                    root.ethActive = /^(en|eth)/.test(root.activeIface) && !newUsb;

                    if (!d.full) return;

                    root.wifiIface = d.wif || "wlan0";
                    root.rxTxDrops = Number(d.drops) || 0;
                    root.ifaceMtu = Number(d.mtu) || 1500;
                    let spdVal = Number(d.speed) || 1000;
                    root.ethLinkSpeed = (spdVal > 0 ? spdVal : 1000) + "Mb/s";
                    root.localIp = d.ip || "127.0.0.1";
                    root.subnetMask = d.mask || "/24";
                    root.gatewayIp = d.gw || "192.168.1.1";

                    if (d.ssid && String(d.ssid).length > 0) root.ssidName = String(d.ssid);
                    else if (SystemState.wifiSsid) root.ssidName = SystemState.wifiSsid;
                    root.bssidAddr = d.bssid || "--";
                    let dbm = Number(d.dbm);
                    if (!isNaN(dbm) && dbm < 0) {
                        root.signalDbm = dbm;
                        root.signalPct = Math.max(0, Math.min(100, 2 * (dbm + 100)));
                    }
                    let freq = Number(d.freq) || 5180;
                    root.wifiBand = freq > 5900 ? "6 GHz" : (freq > 4900 ? "5 GHz" : "2.4 GHz");
                    root.wifiStandard = freq > 5900 ? "Wi-Fi 6E" : (freq > 4900 ? "Wi-Fi 6" : "Wi-Fi 4");
                    root.wifiChanWidth = d.chan || "CH 36";

                    let vpnStr = String(d.vpn || "");
                    root.vpnActive = vpnStr.length > 0;
                    root.vpnName = root.vpnActive ? vpnStr.toUpperCase() : "VPN OFF";
                    root.isMetered = Boolean(d.metered);
                    root.sshSessionCount = Number(d.sshCount) || 0;
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // 2. ОПРОС ПИНГА И CAPTIVE PORTAL (C++20, 0 /tmp)
    // =========================================================================
    Process {
        id: pingProc
        property string gw: "192.168.1.1"
        property bool checkGw: false
        command: [root.islandHelperPath, "--net-ping", pingProc.gw, pingProc.checkGw ? "1" : "0"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    let extP = Number(d.ext);
                    if (pingProc.checkGw) root.gwPingMs = Number(d.gw) || 1;
                    root.captivePortalDetected = String(d.conn || "") === "portal";
                    if (!isNaN(extP) && extP >= 0) {
                        root.internetOnline = true;
                        root.jitterMs = Math.abs(extP - root.pingMs);
                        root.pingMs = extP;
                    } else {
                        root.internetOnline = false;
                    }
                } catch (e) {}
            }
        }
    }

    // =========================================================================
    // 3. МЕДЛЕННЫЙ ОПРОС: ЛОКАЛЬНЫЕ СЕРВИСЫ + LIBCURL GEOIP (C++20)
    // =========================================================================
    Process {
        id: slowNetProc
        property bool fetchGeo: false
        command: [root.islandHelperPath, "--net-slow", slowNetProc.fetchGeo ? "1" : "0"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    if (d.geo && d.wan) {
                        root.wanIpMasked = d.wan;
                        root.wanCountry = d.cc;
                        root.wanIsp = d.isp;
                    }
                    root.todayRxText = d.rxT || "0.0G";
                    root.todayTxText = d.txT || "0M";
                    root.firewallActive = Boolean(d.fw);
                    root.mdnsActive = Boolean(d.mdns);
                    root.syncthingActive = Boolean(d.sync);
                } catch (e) {}
            }
        }
    }

    Process {
        id: _wifiScanProc
        command: [root.islandHelperPath, "--net-wifi-scan"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    root.nearbyNetworks = Array.isArray(d.networks) ? d.networks : [];
                } catch (e) {}
            }
        }
    }

    Process {
        id: _qrGenProc
        command: [root.islandHelperPath, "--net-qr"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    root.qrPlainText = d.txt || "";
                    root.qrMatrix = Array.isArray(d.mat) ? d.mat : [];
                    root.qrNoPsk = Boolean(d.noPsk);
                } catch (e) {}
            }
        }
    }

    Timer {
        id: fastNetTimer
        interval: root.isCurrentTab ? 1500 : 3000
        running: root.isCurrentTab || root.isCompactTab
        repeat: true
        triggeredOnStart: true
        onTriggered: { if (!fastNetProc.running) fastNetProc.running = true; }
    }

    Timer {
        id: pingTimer
        interval: root.isCurrentTab ? 3000 : 6000
        running: !root.airplaneMode && (root.isCurrentTab || root.isCompactTab)
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!pingProc.running) {
                pingProc.gw = root.gatewayIp;
                pingProc.checkGw = root.isCurrentTab;
                pingProc.running = true;
            }
        }
    }

    Timer {
        id: slowNetTimer
        interval: 30000
        running: root.isCurrentTab
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!slowNetProc.running) {
                let netKey = root.activeIface + "|" + root.localIp + "|" + root.vpnName;
                slowNetProc.fetchGeo = (netKey !== root._lastWanFetchKey) && root.internetOnline;
                if (slowNetProc.fetchGeo) root._lastWanFetchKey = netKey;
                slowNetProc.running = true;
            }
        }
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД
    // =========================================================================
    property Component compactView: Row {
        spacing: 5

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.internetOnline || root.captivePortalDetected
            width: 5
            height: 5
            radius: 2.5
            color: root.sty.dangerSolid
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.hasActiveTraffic && !root.airplaneMode
            spacing: 4

            Text {
                text: "↓" + root.rxRateText
                textFormat: Text.PlainText
                font.family: root.sty.fontMono; font.pixelSize: 10; font.bold: true
                color: root.sty.info
            }

            Text {
                text: "↑" + root.txRateText
                textFormat: Text.PlainText
                font.family: root.sty.fontMono; font.pixelSize: 10; font.bold: true
                color: root.sty.isDark ? "#A855F7" : "#7C3AED"
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.hasActiveTraffic || root.airplaneMode
            width: Math.min(82, implicitWidth)
            elide: Text.ElideRight
            text: root.airplaneMode ? "AIRPLANE" : (root.usbTetherActive ? "USB NET" : (root.ethActive ? "ETHERNET" : root.ssidName))
            textFormat: Text.PlainText
            font.family: root.sty.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.usbTetherActive ? root.sty.info : root.sty.text
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.airplaneMode
            height: 14
            width: cmpPingTxt.implicitWidth + 6
            radius: root.sty.rad(4)
            color: Qt.alpha(root.pingColor, 0.18)
            border.width: 1
            border.color: root.pingColor
            Behavior on border.color { enabled: root.sty.allowAnims; ColorAnimation { duration: root.animSmooth } }

            Text {
                id: cmpPingTxt
                anchors.centerIn: parent
                text: root.internetOnline ? (root.pingMs + "ms") : "LOSS"
                textFormat: Text.PlainText
                font.family: root.sty.fontMono
                font.pixelSize: 7
                font.bold: true
                color: root.pingColor
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + (root.gridGap * 2)
        focus: root.isCurrentTab
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_W) { SystemState.toggleWifi(); event.accepted = true; }
            else if (event.key === Qt.Key_B) { SystemState.toggleBluetooth(); event.accepted = true; }
            else if (event.key === Qt.Key_V) { root.toggleVpn(); event.accepted = true; }
            else if (event.key === Qt.Key_C) { root.copyText(root.localIp, "IP COPIED"); event.accepted = true; }
            else if (event.key === Qt.Key_R) { root.refreshAllNet(true); event.accepted = true; }
        }

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.gridGap
            spacing: root.gridGap

            NetworkTopRow {
                netRoot: root
            }

            NetworkMetaRow {
                netRoot: root
            }

            // ЛЕНИВЫЕ ВЫДВИЖНЫЕ ПАНЕЛИ (WI-FI / QR / DEV TOOLS)
            Loader {
                Layout.fillWidth: true
                Layout.preferredHeight: active ? 50 : 0
                active: root.isCurrentTab && root.activeDrawer !== ""
                visible: active
                sourceComponent: netDrawersComp
            }

            Component {
                id: netDrawersComp
                NetworkDrawers {
                    netRoot: root
                }
            }
        }
    }
}
