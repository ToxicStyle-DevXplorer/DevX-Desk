import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "network"
    property string icon: airplaneMode ? "󰀝" : (usbTetherActive ? "󰕓" : (ethActive ? "󰈀" : "󰤨"))
    property string label: "NET"
    property bool expanded: false
    signal requestCollapse()
    signal requestBurst(string burstIcon, string burstText, color burstColor, int durationMs, string actionCmd)

    // --- Единая сетка отступов и таймингов ---
    readonly property int gridGap: 6
    readonly property int animFast: 150
    readonly property int animSmooth: 280

    // --- Динамическая высота ---
    property string activeDrawer: "" // "", "wifi", "qr", "dev"
    property string _lastDrawer: ""
    readonly property real expandedHeight: activeDrawer !== "" ? 186 : 128

    onActiveDrawerChanged: {
        if (activeDrawer !== "") _lastDrawer = activeDrawer;
    }

    // --- 1. Скорость трафика, пинг, джиттер, спарклайн и дневной лимит ---
    property real rxBytesPerSec: 0
    property real txBytesPerSec: 0
    property string rxRateText: "0K"
    property string txRateText: "0K"
    readonly property bool hasActiveTraffic: (rxBytesPerSec + txBytesPerSec) > 102400
    readonly property real channelLoadRatio: Math.min(1.0, (rxBytesPerSec + txBytesPerSec) / 12500000.0)
    property var trafficHistory: [5,8,12,10,15,22,18,14,10,8,6,12,25,30,22,15,12,10,8,9,14,18,12,10,8,7,9,11,8,6]
    property real _prevRxBytes: -1
    property real _prevTxBytes: -1
    property double _lastSampleMs: 0

    property int pingMs: 18
    property int gwPingMs: 2
    property int jitterMs: 2
    property bool internetOnline: true
    property bool captivePortalDetected: false
    property string portalUrl: "http://nmcheck.gnome.org/check_network_status.txt"
    readonly property color pingColor: !internetOnline ? "#F43F5E" : (pingMs < 40 ? "#22C55E" : (pingMs <= 120 ? "#F59E0B" : "#F43F5E"))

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
    property string wifiChanWidth: "CH 149 (80MHz)"
    property int rxTxDrops: 0
    property int reconnectsHour: 0
    readonly property bool isEduroam: ssidName.toLowerCase().indexOf("eduroam") !== -1 || ssidName.toLowerCase().indexOf("inha") !== -1

    property bool isMetered: false
    property bool hotspotActive: false
    property string hotspotPass: "arch2026"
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
        if (expanded) {
            if (!fastNetProc.running) fastNetProc.running = true;
            if (!slowNetProc.running) slowNetProc.running = true;
            if (activeDrawer === "wifi" && !wifiScanProc.running) wifiScanProc.running = true;
            if (activeDrawer === "qr" && !qrGenProc.running) qrGenProc.running = true;
        } else if (activeDrawer !== "") {
            activeDrawer = "";
        }
    }

    function fmtBytesRate(bps) {
        if (bps >= 1048576) return (bps / 1048576).toFixed(1) + "M";
        if (bps >= 1024) return Math.round(bps / 1024) + "K";
        return Math.round(bps) + "B";
    }

    function onMiddleAction() {
        root.requestCollapse();
        Quickshell.execDetached(["sh", "-c", "kitty -e bandwhich || kitty -e nmtui || foot nmtui"]);
    }

    function copyText(txt, badge) {
        Quickshell.execDetached(["wl-copy", String(txt)]);
        root.requestBurst("󰆏", badge, "#22C55E", 2500, "");
    }

    function toggleAirplaneMode() {
        airplaneMode = !airplaneMode;
        Quickshell.execDetached(["rfkill", airplaneMode ? "block" : "unblock", "all"]);
        root.requestBurst(airplaneMode ? "󰀝" : "󰤨", airplaneMode ? "AIRPLANE ON" : "RADIO ON", airplaneMode ? "#F59E0B" : "#22C55E", 2800, "");
    }

    function toggleMetered() {
        isMetered = !isMetered;
        let val = isMetered ? "yes" : "no";
        Quickshell.execDetached(["sh", "-c",
            "CON=$(nmcli -t -f NAME,DEVICE con show --active | head -n1 | cut -d: -f1); " +
            "[ -n \"$CON\" ] && nmcli con mod \"$CON\" connection.metered \"$1\"",
            "sh", val
        ]);
        root.requestBurst("󰓅", isMetered ? "METERED ON" : "UNLIMITED", isMetered ? "#F59E0B" : "#22C55E", 2800, "");
    }

    function toggleHotspot() {
        hotspotActive = !hotspotActive;
        if (hotspotActive) {
            Quickshell.execDetached(["sh", "-c",
                "WIF=\"$1\"; [ -z \"$WIF\" ] && WIF=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
                "[ -n \"$WIF\" ] && nmcli dev wifi hotspot ifname \"$WIF\" ssid Arch-Node password \"$2\"",
                "sh", root.wifiIface, root.hotspotPass
            ]);
            root.requestBurst("󰀃", "HOTSPOT ON", "#06B6D4", 3000, "");
        } else {
            Quickshell.execDetached(["sh", "-c", "nmcli con down Hotspot 2>/dev/null || true"]);
            root.requestBurst("󰀃", "HOTSPOT OFF", Theme.textSecondary, 2500, "");
        }
    }

    function regenHotspotPass() {
        hotspotPass = "net" + Math.floor(1000 + Math.random() * 9000);
        if (hotspotActive) {
            Quickshell.execDetached(["sh", "-c",
                "nmcli con down Hotspot 2>/dev/null || true; sleep 0.4; " +
                "WIF=\"$1\"; [ -z \"$WIF\" ] && WIF=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
                "[ -n \"$WIF\" ] && nmcli dev wifi hotspot ifname \"$WIF\" ssid Arch-Node password \"$2\"",
                "sh", root.wifiIface, root.hotspotPass
            ]);
        }
        copyText(hotspotPass, "PASS: " + hotspotPass);
    }

    function reconnectWifi() {
        reconnectsHour++;
        Quickshell.execDetached(["sh", "-c",
            "CON=$(nmcli -t -f NAME,TYPE con show --active | awk -F: '$2~/wireless/{print $1; exit}'); " +
            "[ -n \"$CON\" ] && (nmcli con down \"$CON\"; sleep 0.8; nmcli con up \"$CON\")"
        ]);
        root.requestBurst("󰑐", "RECONNECTING", Theme.accentPrimary, 2800, "");
    }

    function toggleVpn() {
        Quickshell.execDetached(["sh", "-c",
            "if command -v warp-cli >/dev/null && warp-cli status 2>/dev/null | grep -q Connected; then warp-cli disconnect; " +
            "elif nmcli -t -f TYPE,STATE con show --active | grep -qE '^(wireguard|vpn|tun):activated'; then " +
            "  V=$(nmcli -t -f NAME,TYPE con show --active | awk -F: '$2~/^(wireguard|vpn|tun)$/{print $1; exit}'); nmcli con down \"$V\"; " +
            "else " +
            "  V=$(nmcli -t -f NAME,TYPE con show | awk -F: '$2~/^(wireguard|vpn|tun)$/{print $1; exit}'); " +
            "  [ -n \"$V\" ] && nmcli con up \"$V\" || (command -v warp-cli >/dev/null && warp-cli connect); " +
            "fi"
        ]);
        if (!fastNetProc.running) fastNetProc.running = true;
    }

    function cycleDns() {
        dnsModeIdx = (dnsModeIdx + 1) % dnsModes.length;
        let m = dnsModes[dnsModeIdx];
        let ip = m === "1.1.1.1" ? "1.1.1.1 1.0.0.1" : (m === "AdGuard" ? "94.140.14.14 94.140.15.15" : (m === "8.8.8.8" ? "8.8.8.8 8.8.4.4" : ""));
        Quickshell.execDetached(["sh", "-c",
            "IF=$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i==\"dev\") {print $(i+1); exit}}'); " +
            "if [ -n \"$IF\" ]; then " +
            "  if [ -n \"$1\" ]; then resolvectl dns \"$IF\" $1 2>/dev/null; else resolvectl revert \"$IF\" 2>/dev/null; fi; " +
            "fi; " +
            "resolvectl flush-caches 2>/dev/null || true",
            "sh", ip
        ]);
        root.requestBurst("󰇖", "DNS: " + m, Theme.accentPrimary, 2500, "");
    }

    function runAutoHeal() {
        Quickshell.execDetached(["sh", "-c",
            "resolvectl flush-caches 2>/dev/null; ip neigh flush all 2>/dev/null; " +
            "IF=$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i==\"dev\") {print $(i+1); exit}}'); " +
            "[ -n \"$IF\" ] && nmcli dev reapply \"$IF\" 2>/dev/null || true"
        ]);
        root.requestBurst("󰁨", "NET HEALED", "#22C55E", 3000, "");
        if (!fastNetProc.running) fastNetProc.running = true;
        if (!pingProc.running) pingProc.running = true;
    }

    function toggleProxy() {
        proxyActive = !proxyActive;
        let stateFile = Quickshell.env("HOME") + "/.cache/devx_proxy.env";
        if (proxyActive) {
            Quickshell.execDetached(["sh", "-c",
                "printf 'export http_proxy=http://127.0.0.1:2080\\nexport https_proxy=http://127.0.0.1:2080\\nexport all_proxy=socks5://127.0.0.1:1080\\n' > \"$1\"",
                "sh", stateFile
            ]);
        } else {
            Quickshell.execDetached(["rm", "-f", stateFile]);
        }
        root.requestBurst("󰒍", proxyActive ? "PROXY :2080" : "PROXY OFF", proxyActive ? "#A855F7" : Theme.textSecondary, 2500, "");
    }

    function toggleGitProxy() {
        gitProxyActive = !gitProxyActive;
        if (gitProxyActive) {
            Quickshell.execDetached(["git", "config", "--global", "http.proxy", "socks5h://127.0.0.1:1080"]);
        } else {
            Quickshell.execDetached(["git", "config", "--global", "--unset", "http.proxy"]);
        }
        root.requestBurst("󰊢", gitProxyActive ? "GIT PROXY ON" : "GIT DIRECT", Theme.accentPrimary, 2500, "");
    }

    function spoofMacAddress() {
        Quickshell.execDetached(["sh", "-c",
            "WIF=\"$1\"; [ -z \"$WIF\" ] && WIF=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "[ -z \"$WIF\" ] && exit 1; " +
            "nmcli radio wifi off; sleep 0.5; " +
            "macchanger -r \"$WIF\" 2>/dev/null || ip link set \"$WIF\" address $(printf '02:%02x:%02x:%02x:%02x:%02x' $((RANDOM%256)) $((RANDOM%256)) $((RANDOM%256)) $((RANDOM%256)) $((RANDOM%256))); " +
            "nmcli radio wifi on",
            "sh", root.wifiIface
        ]);
        root.requestBurst("󰑓", "MAC SPOOFED", "#A855F7", 3000, "");
    }

    function toggleIpv6() {
        ipv6Disabled = !ipv6Disabled;
        Quickshell.execDetached(["pkexec", "sysctl", "-w", "net.ipv6.conf.all.disable_ipv6=" + (ipv6Disabled ? "1" : "0")]);
        root.requestBurst("󰩠", ipv6Disabled ? "IPv6 OFF" : "IPv6 ON", Theme.accentPrimary, 2500, "");
    }

    function toggleKillSwitch() {
        killSwitchActive = !killSwitchActive;
        if (killSwitchActive) {
            Quickshell.execDetached(["sh", "-c",
                "VPN_IF=$(ip -o link show | awk -F': ' '{print $2}' | grep -E '^(wg|tun|tap|warp|tailscale|proton)' | head -n1); " +
                "if [ -n \"$VPN_IF\" ]; then " +
                "  pkexec sh -c \"ufw default deny outgoing && ufw allow out to 192.168.0.0/16 && ufw allow out on $VPN_IF\" >/dev/null 2>&1 || true; " +
                "else " +
                "  pkexec sh -c 'ufw default deny outgoing && ufw allow out to 192.168.0.0/16' >/dev/null 2>&1 || true; " +
                "fi"
            ]);
        } else {
            Quickshell.execDetached(["sh", "-c", "pkexec ufw default allow outgoing >/dev/null 2>&1 || true"]);
        }
        root.requestBurst("󰌾", killSwitchActive ? "KILLSWITCH ON" : "KILLSWITCH OFF", killSwitchActive ? "#F43F5E" : "#22C55E", 3000, "");
    }

    function toggleSyncthing() {
        let nextState = !syncthingActive;
        syncthingActive = nextState;
        if (nextState) {
            Quickshell.execDetached(["sh", "-c", "systemctl --user start syncthing 2>/dev/null || nohup syncthing --no-browser >/dev/null 2>&1 &"]);
        } else {
            Quickshell.execDetached(["sh", "-c", "systemctl --user stop syncthing 2>/dev/null || pkill -x syncthing 2>/dev/null || true"]);
        }
        root.requestBurst("󰓦", nextState ? "SYNCTHING ON" : "SYNCTHING OFF", nextState ? "#22C55E" : Theme.textSecondary, 2500, "");
    }

    function connectAdbWifi() {
        Quickshell.execDetached(["sh", "-c",
            "IF=\"$1\"; GW=\"$2\"; [ -z \"$IF\" ] && IF=$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i==\"dev\") {print $(i+1); exit}}'); " +
            "PHONE=$(ip neigh show dev \"$IF\" 2>/dev/null | awk -v gw=\"$GW\" '$1 != gw && /REACHABLE|STALE/ {print $1; exit}'); " +
            "[ -n \"$PHONE\" ] && adb connect \"$PHONE:5555\" >/dev/null 2>&1 || true",
            "sh", root.activeIface, root.gatewayIp
        ]);
        root.requestBurst("󰀲", "ADB WIFI SENT", "#22C55E", 2500, "");
    }

    function sendClipboardToPhone() {
        Quickshell.execDetached(["sh", "-c",
            "URL=$(wl-paste 2>/dev/null); [ -z \"$URL\" ] && exit 0; " +
            "if command -v kdeconnect-cli >/dev/null; then DEV=$(kdeconnect-cli -a --id-only | head -n1); [ -n \"$DEV\" ] && kdeconnect-cli -d \"$DEV\" --share-text \"$URL\"; fi"
        ]);
        root.requestBurst("󰄜", "SENT TO PHONE", "#38BDF8", 2500, "");
    }

    function startQuickTunnel() {
        Quickshell.execDetached(["sh", "-c",
            "pkill -x cloudflared 2>/dev/null || true; " +
            "nohup cloudflared tunnel --url http://localhost:3000 > /tmp/devx_cf.log 2>&1 & " +
            "sleep 3; URL=$(grep -oE 'https://[a-z0-9-]+\\.trycloudflare\\.com' /tmp/devx_cf.log | head -n1); " +
            "[ -n \"$URL\" ] && printf '%s' \"$URL\" | wl-copy"
        ]);
        root.requestBurst("󰅟", "TUNNEL :3000", "#06B6D4", 3500, "");
    }

    function exportDiagnostics() {
        Quickshell.execDetached(["sh", "-c",
            "{ echo '=== IP ==='; ip -brief a; echo '=== ROUTE ==='; ip r; echo '=== DNS ==='; resolvectl status 2>/dev/null | head -n 20; echo '=== PING ==='; ping -c 2 -W 1 1.1.1.1; } | wl-copy"
        ]);
        root.requestBurst("󰆏", "DIAG COPIED", "#22C55E", 3000, "");
    }

    // =========================================================================
    // 1. БЫСТРЫЙ ОПРОС (ЛЁГКИЙ В ФОНЕ, ПОЛНЫЙ ТОЛЬКО КОГДА РАСКРЫТ)
    // =========================================================================
    Process {
        id: fastNetProc
        command: ["sh", "-c",
            "IF=$(awk '$2==\"00000000\" {print $1; exit}' /proc/net/route 2>/dev/null); " +
            "[ -z \"$IF\" ] && for d in /sys/class/net/*; do n=${d##*/}; case \"$n\" in lo|docker*|br-*|veth*|virbr*) ;; *) IF=\"$n\"; break;; esac; done; " +
            "read -r RX < \"/sys/class/net/$IF/statistics/rx_bytes\" 2>/dev/null || RX=0; " +
            "read -r TX < \"/sys/class/net/$IF/statistics/tx_bytes\" 2>/dev/null || TX=0; " +
            "USB_IF=''; " +
            "for d in /sys/class/net/usb* /sys/class/net/enp*u* /sys/class/net/eth1; do " +
            "  [ -d \"$d\" ] || continue; " +
            "  read -r CAR < \"$d/carrier\" 2>/dev/null || CAR=0; " +
            "  read -r OP < \"$d/operstate\" 2>/dev/null || OP=down; " +
            "  if [ \"$CAR\" = '1' ] || [ \"$OP\" = 'up' ]; then USB_IF=${d##*/}; break; fi; " +
            "done; " +
            "if [ \"$1\" != '1' ]; then " +
            "  printf \"%s|%s|%s|%s\\n\" \"$IF\" \"$RX\" \"$TX\" \"$USB_IF\"; " +
            "  exit 0; " +
            "fi; " +
            "WIF=$(iw dev 2>/dev/null | awk '$1==\"Interface\"{print $2; exit}'); " +
            "[ -z \"$WIF\" ] && WIF=\"$IF\"; " +
            "DROPS=$(awk -v i=\"$IF:\" '$1==i {print $5+$13}' /proc/net/dev 2>/dev/null || echo 0); " +
            "read -r MTU < \"/sys/class/net/$IF/mtu\" 2>/dev/null || MTU=1500; " +
            "read -r SPD < \"/sys/class/net/$IF/speed\" 2>/dev/null || SPD=1000; " +
            "IP_CIDR=$(ip -4 -o addr show dev \"$IF\" 2>/dev/null | awk '{print $4; exit}'); " +
            "GW=$(ip route show default dev \"$IF\" 2>/dev/null | awk '/default/ {print $3; exit}'); " +
            "IW=$(iw dev \"$WIF\" link 2>/dev/null); " +
            "SSID=$(printf '%s\\n' \"$IW\" | awk -F'SSID: ' '/SSID:/ {print $2}'); " +
            "BSSID=$(printf '%s\\n' \"$IW\" | awk '/Connected to/ {print $3}'); " +
            "DBM=$(printf '%s\\n' \"$IW\" | awk '/signal:/ {print $2}'); " +
            "FREQ=$(printf '%s\\n' \"$IW\" | awk '/freq:/ {print $2}'); " +
            "INFO=$(iw dev \"$WIF\" info 2>/dev/null | awk '/channel/ {print \"CH \" $2 \" (\" $6 \"MHz)\"}'); " +
            "VPN_NM=$(nmcli -t -f NAME,TYPE con show --active 2>/dev/null | awk -F: '$2~/^(wireguard|vpn|tun)$/{print $1; exit}'); " +
            "WARP=''; [ -z \"$VPN_NM\" ] && command -v warp-cli >/dev/null && warp-cli status 2>/dev/null | grep -q Connected && WARP='WARP'; " +
            "MET=$(nmcli -t -f GENERAL.METERED dev show \"$IF\" 2>/dev/null | grep -q yes && echo 1 || echo 0); " +
            "SSH_N=$(ss -tn state established '( dport = :22 or sport = :22 )' 2>/dev/null | awk 'NR>1{c++} END{print c+0}'); " +
            "printf \"%s|%s|%s|%s\\n%s|%s|%s|%s\\n%s|%s\\n%s|%s|%s|%s|%s\\n%s|%s|%s\\n\" " +
            "\"$IF\" \"$RX\" \"$TX\" \"$USB_IF\" " +
            "\"$WIF\" \"$DROPS\" \"$MTU\" \"$SPD\" " +
            "\"${IP_CIDR:-127.0.0.1/24}\" \"${GW:-192.168.1.1}\" " +
            "\"${SSID:-}\" \"${BSSID:--}\" \"${DBM:--55}\" \"${FREQ:-5180}\" \"${INFO:-CH 36 (80MHz)}\" " +
            "\"${VPN_NM:-$WARP}\" \"$MET\" \"$SSH_N\"",
            "sh", root.expanded ? "1" : "0"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 1) return;

                let p0 = lines[0].split("|");
                root.activeIface = p0[0] || "wlan0";
                let rx = Number(p0[1]) || 0;
                let tx = Number(p0[2]) || 0;
                let newUsb = (p0[3] || "").length > 0;

                let nowMs = Date.now();
                if (root._prevRxBytes >= 0 && rx >= root._prevRxBytes && root._lastSampleMs > 0) {
                    let dt = Math.max(0.5, (nowMs - root._lastSampleMs) / 1000.0);
                    root.rxBytesPerSec = (rx - root._prevRxBytes) / dt;
                    root.txBytesPerSec = (tx - root._prevTxBytes) / dt;
                    root.rxRateText = root.fmtBytesRate(root.rxBytesPerSec);
                    root.txRateText = root.fmtBytesRate(root.txBytesPerSec);

                    if (root.expanded) {
                        let hist = root.trafficHistory.slice(1);
                        hist.push(Math.min(100, Math.round((root.rxBytesPerSec + root.txBytesPerSec) / 50000)));
                        root.trafficHistory = hist;
                    }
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
                root.usbIfaceName = p0[3] || "";
                root.ethActive = /^(en|eth)/.test(root.activeIface) && !newUsb;

                if (lines.length < 5) return;

                let p1 = lines[1].split("|");
                root.wifiIface = p1[0] || "wlan0";
                root.rxTxDrops = parseInt(p1[1], 10) || 0;
                root.ifaceMtu = parseInt(p1[2], 10) || 1500;
                let spdVal = parseInt(p1[3], 10);
                root.ethLinkSpeed = (spdVal > 0 ? spdVal : 1000) + "Mb/s";

                let p2 = lines[2].split("|");
                let cidr = (p2[0] || "127.0.0.1/24").split("/");
                root.localIp = cidr[0];
                root.subnetMask = "/" + (cidr[1] || "24");
                root.gatewayIp = p2[1] || "192.168.1.1";

                let p3 = lines[3].split("|");
                if (p3[0] && p3[0].length > 0) root.ssidName = p3[0];
                else if (SystemState.wifiSsid) root.ssidName = SystemState.wifiSsid;
                root.bssidAddr = p3[1] || "--";
                let dbm = parseInt(p3[2], 10);
                if (!isNaN(dbm) && dbm < 0) {
                    root.signalDbm = dbm;
                    root.signalPct = Math.max(0, Math.min(100, 2 * (dbm + 100)));
                }
                let freq = parseInt(p3[3], 10) || 5180;
                root.wifiBand = freq > 5900 ? "6 GHz" : (freq > 4900 ? "5 GHz" : "2.4 GHz");
                root.wifiStandard = freq > 5900 ? "Wi-Fi 6E" : (freq > 4900 ? "Wi-Fi 6" : "Wi-Fi 4");
                root.wifiChanWidth = p3[4] || "CH 36 (80MHz)";

                let p4 = lines[4].split("|");
                root.vpnActive = (p4[0] || "").length > 0;
                root.vpnName = root.vpnActive ? p4[0].toUpperCase() : "VPN OFF";
                root.isMetered = p4[1] === "1";
                root.sshSessionCount = parseInt(p4[2], 10) || 0;
            }
        }
    }

    // =========================================================================
    // 2. ПАРАЛЛЕЛЬНЫЙ ОПРОС ПИНГА И CAPTIVE PORTAL
    // =========================================================================
    Process {
        id: pingProc
        property string gw: "192.168.1.1"
        property bool checkGw: false
        command: ["sh", "-c",
            "T=$(mktemp -d); " +
            "(ping -c 1 -W 1 1.1.1.1 2>/dev/null | awk -F'time=' '/time=/ {printf \"%d\", $2}' > \"$T/e\") & " +
            "if [ \"$2\" = '1' ] && [ -n \"$1\" ]; then " +
            "  (ping -c 1 -W 1 \"$1\" 2>/dev/null | awk -F'time=' '/time=/ {printf \"%d\", $2}' > \"$T/g\") & " +
            "fi; " +
            "wait; " +
            "PE=$(cat \"$T/e\" 2>/dev/null); PG=$(cat \"$T/g\" 2>/dev/null); rm -rf \"$T\"; " +
            "CONN=$(nmcli -t networking connectivity 2>/dev/null || echo full); " +
            "printf \"%s|%s|%s\\n\" \"${PE:--1}\" \"${PG:-1}\" \"$CONN\"",
            "sh", pingProc.gw, pingProc.checkGw ? "1" : "0"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = text.trim().split("|");
                if (p.length < 2) return;
                let extP = parseInt(p[0], 10);
                if (pingProc.checkGw) root.gwPingMs = parseInt(p[1], 10) || 1;
                root.captivePortalDetected = (p[2] || "").trim() === "portal";
                if (extP >= 0) {
                    root.internetOnline = true;
                    root.jitterMs = Math.abs(extP - root.pingMs);
                    root.pingMs = extP;
                } else {
                    root.internetOnline = false;
                }
            }
        }
    }

    // =========================================================================
    // 3. МЕДЛЕННЫЙ ОПРОС: ЛОКАЛЬНЫЕ СЕРВИСЫ + GEOIP
    // =========================================================================
    Process {
        id: slowNetProc
        property bool fetchGeo: false
        command: ["python3", "-c",
            "import sys, json, subprocess, urllib.request\n" +
            "do_geo = sys.argv[1] == '1'\n" +
            "wan_ip, cc, isp = '', '', ''\n" +
            "if do_geo:\n" +
            "    try:\n" +
            "        with urllib.request.urlopen('http://ip-api.com/json/?fields=query,countryCode,isp', timeout=2.5) as r:\n" +
            "            d = json.loads(r.read().decode())\n" +
            "            parts = d.get('query','0.0.0.0').split('.')\n" +
            "            if len(parts)==4: wan_ip = f'{parts[0]}.{parts[1]}.*.*'\n" +
            "            cc = d.get('countryCode','UZ')\n" +
            "            isp = d.get('isp','ISP').split()[0]\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "rx_t, tx_t = '0.0G', '0M'\n" +
            "try:\n" +
            "    out = subprocess.check_output(['vnstat', '--oneline', 'b'], stderr=subprocess.DEVNULL).decode().split(';')\n" +
            "    if len(out) > 5:\n" +
            "        rx_t = f'{int(out[3])/(1024**3):.2f}G'\n" +
            "        tx_t = f'{int(out[4])/1048576:.0f}M'\n" +
            "except Exception:\n" +
            "    pass\n" +
            "fw = subprocess.call(['sh','-c','systemctl is-active --quiet ufw nftables']) == 0\n" +
            "mdns = subprocess.call(['systemctl','is-active','--quiet','avahi-daemon']) == 0\n" +
            "sync = subprocess.call(['pgrep','-x','syncthing'], stdout=subprocess.DEVNULL) == 0\n" +
            "print(json.dumps({'geo':do_geo,'wan':wan_ip,'cc':cc,'isp':isp,'rxT':rx_t,'txT':tx_t,'fw':fw,'mdns':mdns,'sync':sync}))\n",
            slowNetProc.fetchGeo ? "1" : "0"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    if (d.geo && d.wan) {
                        root.wanIpMasked = d.wan;
                        root.wanCountry = d.cc;
                        root.wanIsp = d.isp;
                    }
                    root.todayRxText = d.rxT;
                    root.todayTxText = d.txT;
                    root.firewallActive = !!d.fw;
                    root.mdnsActive = !!d.mdns;
                    root.syncthingActive = !!d.sync;
                } catch (e) {}
            }
        }
    }

    Process {
        id: wifiScanProc
        command: ["sh", "-c", "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list 2>/dev/null | head -n 5"]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n").filter(s => s.length > 0);
                let nets = [];
                for (let i = 0; i < lines.length; i++) {
                    let p = lines[i].split(/(?<!\\):/).map(s => s.replace(/\\:/g, ":"));
                    if (p[1]) nets.push({ active: p[0] === "*", ssid: p[1], sig: p[2] || "50", sec: p[3] || "" });
                }
                root.nearbyNetworks = nets;
            }
        }
    }

    Process {
        id: qrGenProc
        command: ["python3", "-c",
            "import subprocess, json\n" +
            "txt, no_psk = '', True\n" +
            "try:\n" +
            "    out = subprocess.check_output(['nmcli', '-s', '-g', 'TYPE,NAME,802-11-wireless-security.psk', 'con', 'show', '--active'], stderr=subprocess.DEVNULL).decode().strip().splitlines()\n" +
            "    for line in out:\n" +
            "        parts = line.split(':', 2)\n" +
            "        if len(parts) == 3 and 'wireless' in parts[0] and parts[2]:\n" +
            "            txt = f'WIFI:T:WPA;S:{parts[1]};P:{parts[2]};;'\n" +
            "            no_psk = False\n" +
            "            break\n" +
            "except Exception:\n" +
            "    pass\n" +
            "if no_psk:\n" +
            "    print(json.dumps({'txt': '', 'mat': [], 'noPsk': True}))\n" +
            "else:\n" +
            "    try:\n" +
            "        import qrcode\n" +
            "        qr = qrcode.QRCode(border=1)\n" +
            "        qr.add_data(txt)\n" +
            "        qr.make(fit=True)\n" +
            "        print(json.dumps({'txt': txt, 'mat': qr.get_matrix(), 'noPsk': False}))\n" +
            "    except Exception:\n" +
            "        print(json.dumps({'txt': txt, 'mat': [], 'noPsk': False}))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    root.qrPlainText = d.txt || "";
                    root.qrMatrix = d.mat || [];
                    root.qrNoPsk = !!d.noPsk;
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: root.expanded ? 1500 : 2500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: { if (!fastNetProc.running) fastNetProc.running = true; }
    }

    Timer {
        interval: root.expanded ? 3000 : 6000
        running: !root.airplaneMode
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!pingProc.running) {
                pingProc.gw = root.gatewayIp;
                pingProc.checkGw = root.expanded;
                pingProc.running = true;
            }
        }
    }

    Timer {
        interval: 30000
        running: root.expanded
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
    // КОМПАКТНЫЙ ВИД (НЕОНОВЫЕ СКОРОСТИ ТРАФИКА + ИНТЕРФЕЙС + ПИНГ БЕЙДЖ)
    // =========================================================================
    property Component compactView: Row {
        spacing: root.gridGap

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.internetOnline || root.captivePortalDetected
            text: "!"
            font.family: Theme.fontMono
            font.pixelSize: 11
            font.bold: true
            color: "#F43F5E"
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.hasActiveTraffic && !root.airplaneMode
            spacing: 4

            Item {
                implicitWidth: cmpRxCore.implicitWidth
                implicitHeight: cmpRxCore.implicitHeight
                readonly property string rxStr: "↓" + root.rxRateText

                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: -0.7
                    anchors.verticalCenterOffset: 0.7
                    text: parent.rxStr
                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                    color: Qt.rgba(0.22, 0.74, 0.97, 0.28)
                }
                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 0.7
                    anchors.verticalCenterOffset: -0.7
                    text: parent.rxStr
                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                    color: Qt.rgba(0.22, 0.74, 0.97, 0.36)
                }
                Text {
                    id: cmpRxCore
                    anchors.centerIn: parent
                    text: parent.rxStr
                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                    color: "#38BDF8"
                    opacity: root.rxBytesPerSec > 50000 ? 1.0 : 0.75
                }
            }

            Item {
                implicitWidth: cmpTxCore.implicitWidth
                implicitHeight: cmpTxCore.implicitHeight
                readonly property string txStr: "↑" + root.txRateText

                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: -0.7
                    anchors.verticalCenterOffset: 0.7
                    text: parent.txStr
                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                    color: Qt.rgba(0.66, 0.33, 0.97, 0.28)
                }
                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 0.7
                    anchors.verticalCenterOffset: -0.7
                    text: parent.txStr
                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                    color: Qt.rgba(0.66, 0.33, 0.97, 0.36)
                }
                Text {
                    id: cmpTxCore
                    anchors.centerIn: parent
                    text: parent.txStr
                    font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                    color: "#A855F7"
                }
            }
        }

        Text {
            id: cmpSsidText
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.hasActiveTraffic || root.airplaneMode
            width: cmpSsidHover.hovered ? implicitWidth : Math.min(86, implicitWidth)
            elide: Text.ElideRight
            text: root.airplaneMode ? "AIRPLANE" : (root.usbTetherActive ? "USB NET" : (root.ethActive ? "ETHERNET" : root.ssidName))
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: root.usbTetherActive ? "#06B6D4" : Theme.textPrimary
            HoverHandler { id: cmpSsidHover }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.airplaneMode
            height: 14
            width: cmpPingTxt.implicitWidth + 6
            radius: 4
            color: Qt.alpha(root.pingColor, 0.2)
            border.width: 1
            border.color: root.pingColor
            Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

            Text {
                id: cmpPingTxt
                anchors.centerIn: parent
                text: root.internetOnline ? (root.pingMs + "ms") : "LOSS"
                font.family: Theme.fontMono
                font.pixelSize: 7
                font.bold: true
                color: root.pingColor
            }
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (ОРБИТАЛЬНЫЙ РЕАКТОР + НЕОН + СЕТЕВАЯ ТЕЛЕМЕТРИЯ + DRAWERS)
    // =========================================================================
    property Component expandedView: Item {
        implicitHeight: mainCol.implicitHeight + (root.gridGap * 2)
        focus: root.expanded
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_W) { SystemState.toggleWifi(); event.accepted = true; }
            else if (event.key === Qt.Key_B) { SystemState.toggleBluetooth(); event.accepted = true; }
            else if (event.key === Qt.Key_V) { root.toggleVpn(); event.accepted = true; }
            else if (event.key === Qt.Key_C) { root.copyText(root.localIp, "IP COPIED"); event.accepted = true; }
        }

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.gridGap
            spacing: root.gridGap

            // =================================================================
            // РЯД 1: ОРБИТАЛЬНЫЙ СЕТЕВОЙ РЕАКТОР + НЕОНОВЫЙ ПИНГ + УПРАВЛЕНИЕ
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Орбитальный сетевой реактор с дугой сигнала/загрузки и двумя орбитами
                Item {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    scale: netReactorMouse.pressed ? 0.90 : (netReactorMouse.containsMouse ? 1.05 : 1.0)
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutBack } }

                    readonly property color reactorAccent: (!root.internetOnline || root.captivePortalDetected)
                                                         ? "#F43F5E"
                                                         : (root.airplaneMode ? "#F59E0B" : (root.vpnActive ? "#A855F7" : (root.usbTetherActive ? "#06B6D4" : Theme.accentPrimary)))
                    readonly property real arcRatio: root.airplaneMode
                                                   ? 0.0
                                                   : (root.ethActive || root.usbTetherActive ? Math.max(0.18, root.channelLoadRatio) : Math.max(0.08, root.signalPct / 100.0))

                    // Пульсирующий сетевой ореол
                    Rectangle {
                        anchors.centerIn: parent
                        width: 44
                        height: 44
                        radius: 22
                        color: Qt.alpha(parent.reactorAccent, (!root.internetOnline || root.hasActiveTraffic) ? 0.14 : 0.04)
                        border.width: 1
                        border.color: parent.reactorAccent
                        opacity: !root.internetOnline ? 0.70 : (root.hasActiveTraffic ? 0.55 : 0.22)
                        scale: root.hasActiveTraffic ? 1.04 : 0.94
                        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuad } }
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                    }

                    // Внешняя орбита с маркерами
                    Item {
                        anchors.fill: parent
                        RotationAnimator on rotation {
                            running: root.expanded && !root.airplaneMode
                            from: 0; to: 360
                            duration: root.hasActiveTraffic ? 2200 : 14000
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
                                    width: root.hasActiveTraffic ? 3.5 : 2.2
                                    height: 1.5
                                    radius: 0.75
                                    color: netReactorMouse.containsMouse || root.hasActiveTraffic ? parent.parent.parent.reactorAccent : Theme.matrixOff
                                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                                }
                            }
                        }
                    }

                    // Внутренняя встречная орбита
                    Item {
                        anchors.fill: parent
                        anchors.margins: 4
                        RotationAnimator on rotation {
                            running: root.expanded && !root.airplaneMode
                            from: 360; to: 0
                            duration: root.hasActiveTraffic ? 1600 : 9500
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
                                    width: 1.6
                                    height: 1.6
                                    radius: 0.8
                                    color: Theme.textSecondary
                                    opacity: 0.65
                                }
                            }
                        }
                    }

                    // Векторная дуга уровня сигнала / активности канала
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
                            strokeColor: parent.parent.reactorAccent
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            PathAngleArc {
                                centerX: 22; centerY: 22; radiusX: 17; radiusY: 17
                                startAngle: -90; sweepAngle: parent.parent.arcRatio * 360
                            }
                        }
                    }

                    // Центральная капсула с глифом активного интерфейса
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        anchors.centerIn: parent
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: !root.internetOnline ? "#F43F5E" : (netReactorMouse.containsMouse ? parent.reactorAccent : Theme.borderDefault)
                        Behavior on border.color { ColorAnimation { duration: root.animSmooth } }

                        Text {
                            anchors.centerIn: parent
                            text: root.airplaneMode ? "󰀝" : (root.usbTetherActive ? "󰕓" : (root.ethActive ? "󰈀" : (SystemState.wifiEnabled ? "󰤨" : "󰤭")))
                            font.family: Theme.fontMono
                            font.pixelSize: 15
                            color: parent.parent.reactorAccent
                            Behavior on color { ColorAnimation { duration: root.animSmooth } }

                            SequentialAnimation on anchors.verticalCenterOffset {
                                running: root.expanded && !root.airplaneMode
                                loops: Animation.Infinite
                                NumberAnimation { from: -1.1; to: 1.1; duration: 1800; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 1.1; to: -1.1; duration: 1800; easing.type: Easing.InOutSine }
                            }
                        }
                    }

                    MouseArea {
                        id: netReactorMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                root.toggleAirplaneMode();
                            } else {
                                if (!fastNetProc.running) fastNetProc.running = true;
                                if (!pingProc.running) {
                                    pingProc.gw = root.gatewayIp;
                                    pingProc.checkGw = true;
                                    pingProc.running = true;
                                }
                                root.requestBurst("󰑐", "NET SYNCED", Theme.accentPrimary, 1600, "");
                            }
                        }
                        onPressAndHold: root.runAutoHeal()
                    }
                }

                // Метаданные сети с неоновой индикацией пинга/скорости и анимацией обновления
                ColumnLayout {
                    id: netMetaBox
                    Layout.fillWidth: true
                    spacing: 2

                    property real slideOffset: 0
                    property real slideAlpha: 1.0

                    Connections {
                        target: root
                        function onInternetOnlineChanged() {
                            netUpdateAnim.restart();
                        }
                    }

                    ParallelAnimation {
                        id: netUpdateAnim
                        NumberAnimation { target: netMetaBox; property: "slideOffset"; from: 8; to: 0; duration: 260; easing.type: Easing.OutExpo }
                        NumberAnimation { target: netMetaBox; property: "slideAlpha"; from: 0.2; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
                    }

                    // Верхняя строка: Интерфейс + бейдж стандарта/эфира + статус портала
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: root.airplaneMode ? "AIRPLANE MODE" : (root.activeIface.toUpperCase() + " • " + (root.ethActive ? root.ethLinkSpeed : root.wifiBand))
                            font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                            color: Theme.textSecondary
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            height: 15
                            width: bandBadgeTxt.implicitWidth + 8
                            radius: 4
                            color: Qt.rgba(root.pingColor.r, root.pingColor.g, root.pingColor.b, 0.18)
                            border.width: 1
                            border.color: root.pingColor
                            Text {
                                id: bandBadgeTxt
                                anchors.centerIn: parent
                                text: root.isEduroam ? "EDU" : (root.ethActive ? "LAN" : (root.usbTetherActive ? "USB" : root.wifiStandard.replace("Wi-Fi ", "W")))
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: root.pingColor
                            }
                        }

                        Rectangle {
                            visible: root.captivePortalDetected || !root.internetOnline
                            height: 15
                            width: alertNetTxt.implicitWidth + 8
                            radius: 4
                            color: Qt.rgba(0.96, 0.25, 0.37, 0.20)
                            border.width: 1
                            border.color: "#F43F5E"
                            Text {
                                id: alertNetTxt
                                anchors.centerIn: parent
                                text: root.captivePortalDetected ? "󰌪 PORTAL LOGIN" : "󰖪 OFFLINE"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: "#FCA5A5"
                            }
                        }

                        Item { Layout.fillWidth: true }
                    }

                    // Нижняя строка: Неоновый пинг + живые скорости RX/TX + 14-полосный спарклайн
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        opacity: netMetaBox.slideAlpha
                        transform: Translate { x: netMetaBox.slideOffset }

                        Item {
                            implicitWidth: mainPingCore.implicitWidth
                            implicitHeight: mainPingCore.implicitHeight
                            readonly property string mainPingStr: root.airplaneMode ? "OFF" : (root.internetOnline ? (root.pingMs + "ms") : "LOSS")

                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: -0.8
                                anchors.verticalCenterOffset: 0.8
                                text: parent.mainPingStr
                                font.family: Theme.fontMono; font.pixelSize: 16; font.bold: true
                                color: Qt.rgba(root.pingColor.r, root.pingColor.g, root.pingColor.b, 0.30)
                            }
                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: 0.8
                                anchors.verticalCenterOffset: -0.8
                                text: parent.mainPingStr
                                font.family: Theme.fontMono; font.pixelSize: 16; font.bold: true
                                color: Qt.rgba(root.pingColor.r, root.pingColor.g, root.pingColor.b, 0.42)
                            }
                            Text {
                                id: mainPingCore
                                anchors.centerIn: parent
                                text: parent.mainPingStr
                                font.family: Theme.fontMono; font.pixelSize: 16; font.bold: true
                                color: Theme.textPrimary
                            }
                        }

                        Text {
                            text: "↓" + root.rxRateText + " ↑" + root.txRateText
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                            color: root.hasActiveTraffic ? "#38BDF8" : Theme.textSecondary
                        }

                        // Живой 14-полосный эквалайзер трафика
                        Row {
                            spacing: 1.5
                            height: 12
                            Repeater {
                                model: root.trafficHistory.slice(-14)
                                delegate: Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: 2
                                    height: Math.max(2, 12 * (modelData / 100.0))
                                    radius: 1
                                    color: modelData >= 25 ? "#38BDF8" : Theme.matrixOff
                                    Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                                    Behavior on color { ColorAnimation { duration: root.animFast } }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }
                    }
                }

                // 3 кнопки управления интерфейсами: WI-FI/USB, BT, VPN
                Row {
                    spacing: 4

                    // WI-FI / USB (ЛКМ = вкл/выкл, ПКМ = список сетей, колесо = Hotspot)
                    Rectangle {
                        height: 44
                        width: 78
                        radius: 7
                        property color btnAccent: root.usbTetherActive ? "#06B6D4" : Theme.accentPrimary
                        property bool isActive: SystemState.wifiEnabled || root.usbTetherActive
                        color: isActive ? btnAccent : (wifiHover.hovered ? Qt.alpha(btnAccent, 0.14) : Theme.bgElevated)
                        border.width: 1
                        border.color: isActive ? btnAccent : (wifiHover.hovered ? btnAccent : Theme.borderDefault)
                        scale: wifiMa.pressed ? 0.94 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 8
                            spacing: 2
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.usbTetherActive ? "󰕓 USB" : (SystemState.wifiEnabled ? "󰤨 WI-FI" : "󰤭 OFF")
                                font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true
                                color: parent.parent.isActive ? Theme.bgBase : Theme.textPrimary
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: root.usbTetherActive ? root.usbIfaceName : (SystemState.wifiEnabled ? root.ssidName : "DISABLED")
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: parent.parent.isActive ? Theme.bgBase : Theme.textSecondary
                            }
                        }

                        WheelHandler {
                            onWheel: (event) => {
                                if (event.angleDelta.y > 0) root.toggleHotspot();
                                else SystemState.toggleWifi();
                            }
                        }
                        HoverHandler { id: wifiHover }
                        MouseArea {
                            id: wifiMa
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) {
                                    root.activeDrawer = (root.activeDrawer === "wifi" ? "" : "wifi");
                                    if (root.activeDrawer === "wifi" && !wifiScanProc.running) wifiScanProc.running = true;
                                } else {
                                    SystemState.toggleWifi();
                                }
                            }
                        }
                    }

                    // BLUETOOTH (ЛКМ = вкл/выкл, ПКМ = Airplane)
                    Rectangle {
                        height: 44
                        width: 44
                        radius: 7
                        color: SystemState.btEnabled ? Theme.accentPrimary : (btHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
                        border.width: 1
                        border.color: SystemState.btEnabled ? Theme.accentPrimary : (btHover.hovered ? Theme.accentPrimary : Theme.borderDefault)
                        scale: btMa.pressed ? 0.94 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: SystemState.btEnabled ? "󰂯" : "󰂲"
                                font.family: Theme.fontMono; font.pixelSize: 12
                                color: SystemState.btEnabled ? Theme.bgBase : Theme.textPrimary
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: SystemState.btEnabled ? "BT ON" : "BT"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: SystemState.btEnabled ? Theme.bgBase : Theme.textSecondary
                            }
                        }

                        HoverHandler { id: btHover }
                        MouseArea {
                            id: btMa
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                if (mouse.button === Qt.RightButton) root.toggleAirplaneMode();
                                else SystemState.toggleBluetooth();
                            }
                        }
                    }

                    // VPN
                    Rectangle {
                        height: 44
                        width: 54
                        radius: 7
                        color: root.vpnActive ? "#A855F7" : (vpnHover.hovered ? Qt.alpha("#A855F7", 0.14) : Theme.bgElevated)
                        border.width: 1
                        border.color: root.vpnActive ? "#C084FC" : (vpnHover.hovered ? "#A855F7" : Theme.borderDefault)
                        scale: vpnMa.pressed ? 0.94 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.vpnActive ? "󰖂" : "󰦞"
                                font.family: Theme.fontMono; font.pixelSize: 12
                                color: root.vpnActive ? "#FFFFFF" : Theme.textPrimary
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.vpnActive ? (root.wanCountry + "•VPN") : "VPN"
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: root.vpnActive ? "#FFFFFF" : Theme.textSecondary
                            }
                        }

                        HoverHandler { id: vpnHover }
                        MouseArea {
                            id: vpnMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleVpn()
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 2: КАПСУЛЫ ТЕЛЕМЕТРИИ (СИГНАЛ, ТРАФИК, ЗАДЕРЖКА, LAN/WAN IP)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: root.gridGap

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 22; radius: 6
                    color: sigHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.10) : Theme.bgElevated
                    border.width: 1; border.color: sigHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    HoverHandler { id: sigHover }
                    Text {
                        anchors.centerIn: parent
                        text: root.ethActive
                              ? ("󰈀 " + root.ethLinkSpeed + " • MTU " + root.ifaceMtu)
                              : ("󰤨 " + root.signalDbm + "dBm (" + root.signalPct + "%) • " + root.wifiChanWidth)
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 22; radius: 6
                    color: statHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.10) : Theme.bgElevated
                    border.width: 1; border.color: statHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    HoverHandler { id: statHover }
                    Text {
                        anchors.centerIn: parent
                        text: "↓" + root.todayRxText + " ↑" + root.todayTxText + " • GW:" + root.gwPingMs + "ms J:" + root.jitterMs + "ms"
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: "#38BDF8"
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: ipCapsuleTxt.implicitWidth + 12
                    radius: 6
                    color: ipHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated
                    border.width: 1
                    border.color: ipHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                    scale: ipMa.pressed ? 0.96 : 1.0

                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text {
                        id: ipCapsuleTxt
                        anchors.centerIn: parent
                        text: ipHover.hovered
                              ? ("GW: " + root.gatewayIp + " (ПКМ: РОУТЕР)")
                              : (root.localIp + " • " + root.wanIpMasked + " [" + root.wanCountry + "]")
                        font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.accentPrimary
                    }

                    HoverHandler { id: ipHover }
                    MouseArea {
                        id: ipMa
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                Quickshell.execDetached(["xdg-open", "http://" + root.gatewayIp]);
                            } else {
                                root.copyText(root.localIp, "LAN IP COPIED");
                            }
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 3: ПАНЕЛЬ ДЕЙСТВИЙ (METERED, HOTSPOT, QR, DNS, PORTAL, HEAL, DEV)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Rectangle {
                    Layout.preferredHeight: 20; Layout.preferredWidth: metTxt.implicitWidth + 10; radius: 5
                    color: root.isMetered ? "#F59E0B" : (metHover.hovered ? Qt.alpha("#F59E0B", 0.15) : Theme.bgElevated)
                    border.width: 1; border.color: root.isMetered ? "#FBBF24" : (metHover.hovered ? "#F59E0B" : Theme.borderDefault)
                    scale: metMa.pressed ? 0.92 : 1.0
                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text { id: metTxt; anchors.centerIn: parent; text: "METER"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: root.isMetered ? "#000000" : Theme.textPrimary }
                    HoverHandler { id: metHover }
                    MouseArea { id: metMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleMetered() }
                }

                Rectangle {
                    Layout.preferredHeight: 20; Layout.preferredWidth: hsTxt.implicitWidth + 10; radius: 5
                    color: root.hotspotActive ? "#06B6D4" : (hsHover.hovered ? Qt.alpha("#06B6D4", 0.15) : Theme.bgElevated)
                    border.width: 1; border.color: root.hotspotActive ? "#22D3EE" : (hsHover.hovered ? "#06B6D4" : Theme.borderDefault)
                    scale: hsMa.pressed ? 0.92 : 1.0
                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text { id: hsTxt; anchors.centerIn: parent; text: "HOTSPOT"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: root.hotspotActive ? "#000000" : Theme.textPrimary }
                    HoverHandler { id: hsHover }
                    MouseArea { id: hsMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleHotspot() }
                }

                Rectangle {
                    Layout.preferredHeight: 20; Layout.preferredWidth: 26; radius: 5
                    color: root.activeDrawer === "qr" ? Theme.accentPrimary : (qrHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
                    border.width: 1; border.color: (root.activeDrawer === "qr" || qrHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
                    scale: qrMa.pressed ? 0.92 : 1.0
                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text { anchors.centerIn: parent; text: "QR"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: root.activeDrawer === "qr" ? Theme.bgBase : Theme.textPrimary }
                    HoverHandler { id: qrHover }
                    MouseArea {
                        id: qrMa
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.activeDrawer = (root.activeDrawer === "qr" ? "" : "qr");
                            if (root.activeDrawer === "qr" && !qrGenProc.running) qrGenProc.running = true;
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 20; Layout.preferredWidth: dnsTxt.implicitWidth + 10; radius: 5
                    color: root.dnsModeIdx > 0 ? Theme.accentPrimary : (dnsHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
                    border.width: 1; border.color: (root.dnsModeIdx > 0 || dnsHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
                    scale: dnsMa.pressed ? 0.92 : 1.0
                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text { id: dnsTxt; anchors.centerIn: parent; text: "DNS:" + root.dnsModes[root.dnsModeIdx]; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: root.dnsModeIdx > 0 ? Theme.bgBase : Theme.textPrimary }
                    HoverHandler { id: dnsHover }
                    MouseArea { id: dnsMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleDns() }
                }

                Rectangle {
                    Layout.preferredHeight: 20; Layout.preferredWidth: 40; radius: 5
                    color: root.captivePortalDetected ? "#F43F5E" : (portalHover.hovered ? Qt.alpha("#F43F5E", 0.15) : Theme.bgElevated)
                    border.width: 1; border.color: (root.captivePortalDetected || portalHover.hovered) ? "#F43F5E" : Theme.borderDefault
                    scale: portalMa.pressed ? 0.92 : 1.0
                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on border.color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text { anchors.centerIn: parent; text: "PORTAL"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.textPrimary }
                    HoverHandler { id: portalHover }
                    MouseArea { id: portalMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["xdg-open", root.portalUrl]) }
                }

                Rectangle {
                    Layout.preferredHeight: 20; Layout.preferredWidth: 34; radius: 5
                    color: healHover.hovered ? Qt.alpha("#22C55E", 0.16) : Theme.bgElevated
                    border.width: 1; border.color: "#22C55E"
                    scale: healMa.pressed ? 0.92 : 1.0
                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text { anchors.centerIn: parent; text: "HEAL"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: "#4ADE80" }
                    HoverHandler { id: healHover }
                    MouseArea { id: healMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runAutoHeal() }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: (root.firewallActive ? "󰒘 " : "") + (root.sshSessionCount > 0 ? ("SSH:" + root.sshSessionCount) : "")
                    font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: "#22C55E"
                }

                Rectangle {
                    Layout.preferredHeight: 20; Layout.preferredWidth: 38; radius: 5
                    color: root.activeDrawer === "dev" ? Theme.accentPrimary : (devHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgElevated)
                    border.width: 1; border.color: Theme.accentPrimary
                    scale: devMa.pressed ? 0.92 : 1.0
                    Behavior on color { ColorAnimation { duration: root.animFast } }
                    Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                    Text { anchors.centerIn: parent; text: "DEV+"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: root.activeDrawer === "dev" ? Theme.bgBase : Theme.accentPrimary }
                    HoverHandler { id: devHover }
                    MouseArea { id: devMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.activeDrawer = (root.activeDrawer === "dev" ? "" : "dev") }
                }
            }

            // Плазменная полоса загрузки канала с двойным кольцом-маркером
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 8

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 2.5
                    radius: 1.25
                    color: Theme.matrixOff

                    Rectangle {
                        width: parent.width * root.channelLoadRatio
                        height: parent.height
                        radius: 1.25
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Theme.accentPrimary }
                            GradientStop { position: 1.0; color: "#38BDF8" }
                        }
                        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                    }
                }

                Rectangle {
                    x: Math.max(0, Math.min(parent.width - width, parent.width * root.channelLoadRatio - width / 2))
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10
                    height: 10
                    radius: 5
                    color: Qt.alpha(Theme.accentPrimary, 0.25)
                    Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                }

                Rectangle {
                    x: Math.max(2, Math.min(parent.width - width - 2, parent.width * root.channelLoadRatio - width / 2))
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.bgElevated
                    border.width: 1.5
                    border.color: Theme.accentPrimary
                    Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 2
                        height: 2
                        radius: 1
                        color: Theme.textPrimary
                    }
                }
            }

            // =================================================================
            // ВЫДВИЖНЫЕ ПАНЕЛИ (С ПЛАВНЫМ РАСКРЫТИЕМ И ЧЁТКИМ QR)
            // =================================================================
            Rectangle {
                id: drawerContainer
                Layout.fillWidth: true
                Layout.preferredHeight: root.activeDrawer !== "" ? 50 : 0
                visible: opacity > 0.01
                opacity: root.activeDrawer !== "" ? 1.0 : 0.0
                radius: 8
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.accentPrimary
                clip: true

                Behavior on Layout.preferredHeight { NumberAnimation { duration: root.animSmooth; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: root.animFast; easing.type: Easing.OutCubic } }

                readonly property string shownDrawer: root.activeDrawer !== "" ? root.activeDrawer : root._lastDrawer

                // 1. Список соседних Wi-Fi сетей + Reset
                RowLayout {
                    visible: drawerContainer.shownDrawer === "wifi"
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: root.gridGap

                    Row {
                        spacing: 4
                        Repeater {
                            model: root.nearbyNetworks
                            delegate: Rectangle {
                                height: 36; width: netCol.implicitWidth + 12; radius: 6
                                color: modelData.active ? Theme.accentPrimary : (netItemHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.12) : Theme.bgCard)
                                border.width: 1; border.color: (modelData.active || netItemHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
                                scale: netItemMa.pressed ? 0.94 : 1.0

                                Behavior on color { ColorAnimation { duration: root.animFast } }
                                Behavior on border.color { ColorAnimation { duration: root.animFast } }
                                Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                                Column {
                                    id: netCol
                                    anchors.centerIn: parent
                                    spacing: 1
                                    Text { text: modelData.ssid; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: modelData.active ? Theme.bgBase : Theme.textPrimary }
                                    Text { text: modelData.sig + "% • " + (modelData.sec || "OPEN"); font.family: Theme.fontMono; font.pixelSize: 7; color: modelData.active ? Theme.bgBase : Theme.textSecondary }
                                }

                                HoverHandler { id: netItemHover }
                                MouseArea {
                                    id: netItemMa
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", modelData.ssid])
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        height: 36; width: 58; radius: 6
                        color: resetWifiHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgCard
                        border.width: 1; border.color: resetWifiHover.hovered ? Theme.accentPrimary : Theme.borderDefault
                        scale: resetWifiMa.pressed ? 0.93 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on border.color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Text { anchors.centerIn: parent; text: "󰑐 RESET"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.accentPrimary }
                        HoverHandler { id: resetWifiHover }
                        MouseArea { id: resetWifiMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.reconnectWifi() }
                    }
                }

                // 2. Попиксельно чёткий QR-код + пароль Hotspot
                RowLayout {
                    visible: drawerContainer.shownDrawer === "qr"
                    anchors.fill: parent
                    anchors.margins: 5
                    spacing: 8

                    Rectangle {
                        visible: !root.qrNoPsk && root.qrMatrix.length > 0
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        radius: 4
                        color: "#FFFFFF"
                        clip: true

                        Canvas {
                            id: qrCanvas
                            anchors.fill: parent
                            anchors.margins: 2
                            smooth: false
                            antialiasing: false
                            property var mat: root.qrMatrix
                            readonly property int n: (mat && mat.length) ? mat.length : 1
                            canvasSize: Qt.size(n * 4, n * 4)

                            onMatChanged: requestPaint()
                            onVisibleChanged: if (visible) requestPaint()
                            onPaint: {
                                let ctx = getContext("2d");
                                ctx.imageSmoothingEnabled = false;
                                ctx.fillStyle = "#FFFFFF";
                                ctx.fillRect(0, 0, canvasSize.width, canvasSize.height);
                                if (!mat || mat.length === 0) return;
                                let dim = mat.length;
                                ctx.fillStyle = "#000000";
                                for (let r = 0; r < dim; r++) {
                                    for (let c = 0; c < dim; c++) {
                                        if (mat[r][c]) ctx.fillRect(c * 4, r * 4, 4, 4);
                                    }
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: root.qrNoPsk
                                  ? ("NO PSK FOR " + root.ssidName + " (802.1X / OPEN)")
                                  : ("SCAN TO JOIN WI-FI (" + root.ssidName + ")")
                            font.family: Theme.fontMono; font.pixelSize: 8; font.bold: true; color: Theme.textPrimary
                        }
                        Text {
                            text: "Hotspot Pass: " + root.hotspotPass + " • BSSID: " + root.bssidAddr
                            font.family: Theme.fontMono; font.pixelSize: 7; color: Theme.textSecondary
                        }
                    }

                    Rectangle {
                        height: 26; width: 62; radius: 6
                        color: newPassHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.15) : Theme.bgCard
                        border.width: 1; border.color: Theme.accentPrimary
                        scale: newPassMa.pressed ? 0.93 : 1.0

                        Behavior on color { ColorAnimation { duration: root.animFast } }
                        Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                        Text { anchors.centerIn: parent; text: "NEW PASS"; font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true; color: Theme.accentPrimary }
                        HoverHandler { id: newPassHover }
                        MouseArea { id: newPassMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.regenHotspotPass() }
                    }
                }

                // 3. Сетка DevOps / Network утилит
                GridLayout {
                    visible: drawerContainer.shownDrawer === "dev"
                    anchors.fill: parent
                    anchors.margins: 5
                    columns: 6
                    rowSpacing: 4
                    columnSpacing: 4

                    Repeater {
                        model: [
                            { lbl: root.proxyActive ? "PROXY:ON" : "PROXY", act: () => root.toggleProxy(), on: root.proxyActive },
                            { lbl: root.gitProxyActive ? "GIT:PRX" : "GIT:DIR", act: () => root.toggleGitProxy(), on: root.gitProxyActive },
                            { lbl: root.killSwitchActive ? "KILL:ON" : "KILLSW", act: () => root.toggleKillSwitch(), on: root.killSwitchActive },
                            { lbl: root.ipv6Disabled ? "IPv6:OFF" : "IPv6:ON", act: () => root.toggleIpv6(), on: !root.ipv6Disabled },
                            { lbl: "MAC SPOOF", act: () => root.spoofMacAddress(), on: false },
                            { lbl: "ADB WIFI", act: () => root.connectAdbWifi(), on: false },
                            { lbl: "TUNNEL:3K", act: () => root.startQuickTunnel(), on: false },
                            { lbl: "SEND URL", act: () => root.sendClipboardToPhone(), on: false },
                            { lbl: "AIRPLANE", act: () => root.toggleAirplaneMode(), on: root.airplaneMode },
                            { lbl: "MTU:" + root.ifaceMtu, act: () => root.copyText(String(root.ifaceMtu), "MTU COPIED"), on: false },
                            { lbl: root.syncthingActive ? "SYNC:ON" : "SYNC:OFF", act: () => root.toggleSyncthing(), on: root.syncthingActive },
                            { lbl: "DIAG COPY", act: () => root.exportDiagnostics(), on: false }
                        ]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 18
                            radius: 5
                            color: modelData.on ? Theme.accentPrimary : (devCellHover.hovered ? Qt.alpha(Theme.accentPrimary, 0.14) : Theme.bgCard)
                            border.width: 1
                            border.color: (modelData.on || devCellHover.hovered) ? Theme.accentPrimary : Theme.borderDefault
                            scale: devCellMa.pressed ? 0.92 : 1.0

                            Behavior on color { ColorAnimation { duration: root.animFast } }
                            Behavior on border.color { ColorAnimation { duration: root.animFast } }
                            Behavior on scale { NumberAnimation { duration: root.animFast; easing.type: Easing.OutQuint } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.lbl
                                font.family: Theme.fontMono; font.pixelSize: 7; font.bold: true
                                color: modelData.on ? Theme.bgBase : Theme.textPrimary
                            }

                            HoverHandler { id: devCellHover }
                            MouseArea { id: devCellMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modelData.act() }
                        }
                    }
                }
            }
        }
    }
}