pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool wifiEnabled: true
    property string wifiSsid: ""
    property var wifiList: []
    property var savedWifis: []
    property bool btEnabled: false
    property bool btScanning: false
    property var btDevices: []
    property bool vpnActive: false

    property var _connectedBtMap: ({})
    property bool _btMonitorReady: false

    signal hwOsdRequested(string icon, string title, string sub, bool isAlert)

    function toggleWifi() {
        let next = !root.wifiEnabled;
        root.wifiEnabled = next;
        Quickshell.execDetached(["nmcli", "radio", "wifi", next ? "on" : "off"]);
        scheduleRefresh();
    }

    function isWifiSaved(ssid) {
        return root.savedWifis.indexOf(ssid) !== -1;
    }

    function connectWifi(ssid, password) {
        root.hwOsdRequested("\uDB82\uDD28", "WI-FI CONNECTING", ssid.toUpperCase(), false);
        if (password && password.length > 0) {
            Quickshell.execDetached([
                "sh", "-c",
                "nmcli device wifi connect \"$1\" password \"$2\" >/dev/null 2>&1",
                "sh", ssid, password
            ]);
        } else {
            Quickshell.execDetached(["nmcli", "device", "wifi", "connect", ssid]);
        }
        scheduleRefresh();
    }

    function toggleBluetooth() {
        let next = !root.btEnabled;
        root.btEnabled = next;
        Quickshell.execDetached(["bluetoothctl", "power", next ? "on" : "off"]);
        scheduleRefresh();
    }

    function scanBluetooth() {
        if (!root.btEnabled) {
            root.toggleBluetooth();
        }
        if (!btScanProc.running) {
            btScanProc.running = true;
        }
    }

    function handleBtDevice(mac, paired, connected) {
        if (connected) {
            Quickshell.execDetached(["bluetoothctl", "disconnect", mac]);
        } else if (paired) {
            Quickshell.execDetached(["bluetoothctl", "connect", mac]);
        } else {
            Quickshell.execDetached(["sh", "-c", "bluetoothctl pair \"$1\" && bluetoothctl trust \"$1\" && bluetoothctl connect \"$1\"", "sh", mac]);
        }
        scheduleRefresh();
    }

    function refresh() {
        if (!netStatusProc.running) {
            netStatusProc.running = true;
        }
    }

    function scheduleRefresh() {
        refreshDelay.restart();
        refreshFollowup.restart();
    }

    property Timer refreshDelay: Timer {
        interval: 450
        onTriggered: root.refresh()
    }

    property Timer refreshFollowup: Timer {
        interval: 1800
        onTriggered: root.refresh()
    }

    property Process btScanProc: Process {
        command: ["bluetoothctl", "--timeout", "10", "scan", "on"]
        onRunningChanged: {
            root.btScanning = running;
            if (!running) root.refresh();
        }
    }

    property Timer btScanRefreshTimer: Timer {
        interval: 2500
        running: root.btScanning
        repeat: true
        onTriggered: root.refresh()
    }

    property Process btMonitorProc: Process {
        command: ["sh", "-c",
            "bluetoothctl devices Connected 2>/dev/null | sed 's/^Device /BTCONN:/'; " +
            "ls /sys/class/net/ 2>/dev/null | grep -qE '^(wg|tun|warp|tailscale|ppp)' && echo 'VPN:1' || echo 'VPN:0'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let currentMap = {};
                let lines = text.trim().split("\n").filter(s => s.length > 0);
                for (let line of lines) {
                    if (line === "VPN:1") {
                        root.vpnActive = true;
                    } else if (line === "VPN:0") {
                        root.vpnActive = false;
                    } else if (line.startsWith("BTCONN:")) {
                        let rest = line.slice(7);
                        let sp = rest.indexOf(" ");
                        if (sp > 0) {
                            let mac = rest.slice(0, sp);
                            let name = rest.slice(sp + 1).trim();
                            currentMap[mac] = name;
                        }
                    }
                }

                if (root._btMonitorReady) {
                    for (let mac in currentMap) {
                        if (!root._connectedBtMap[mac]) {
                            root.hwOsdRequested("\uDB80\uDCB1", "BLUETOOTH CONNECTED", currentMap[mac].toUpperCase(), false);
                        }
                    }
                    for (let mac in root._connectedBtMap) {
                        if (!currentMap[mac]) {
                            root.hwOsdRequested("\uDB80\uDCB2", "BLUETOOTH DISCONNECTED", root._connectedBtMap[mac].toUpperCase(), false);
                        }
                    }
                }

                root._connectedBtMap = currentMap;
                root._btMonitorReady = true;
            }
        }
    }

    property Timer btMonitorTimer: Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!btMonitorProc.running) btMonitorProc.running = true
    }

    property Process netStatusProc: Process {
        command: ["sh", "-c",
            "echo \"WIFI_ST:$(nmcli radio wifi 2>/dev/null)\"; " +
            "nmcli -t -f NAME connection show 2>/dev/null | sed 's/^/SAVED:/'; " +
            "nmcli -t -f ACTIVE,SSID,SIGNAL,SECURITY dev wifi list 2>/dev/null | head -n 14 | sed 's/^/WIFI:/'; " +
            "echo \"BT_ST:$(bluetoothctl show 2>/dev/null | awk '/Powered:/{print $2}')\"; " +
            "PAIRED=$(bluetoothctl devices Paired 2>/dev/null | awk '{print $2}'); " +
            "CONN=$(bluetoothctl devices Connected 2>/dev/null | awk '{print $2}'); " +
            "bluetoothctl devices 2>/dev/null | while read -r _ mac name; do " +
            "  p=no; echo \"$PAIRED\" | grep -qx \"$mac\" && p=yes; " +
            "  c=no; echo \"$CONN\" | grep -qx \"$mac\" && c=yes; " +
            "  echo \"BT:$mac|$p|$c|$name\"; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let wifis = [];
                let seenSsids = {};
                let saved = [];
                let bts = [];
                root.wifiSsid = "";
                let lines = text.trim().split("\n");
                for (let line of lines) {
                    if (line.startsWith("WIFI_ST:")) root.wifiEnabled = (line.slice(8).trim() === "enabled");
                    else if (line.startsWith("SAVED:")) saved.push(line.slice(6).trim());
                    else if (line.startsWith("WIFI:")) {
                        let p = line.slice(5).replace(/\\:/g, "\u0001").split(":");
                        let ssidName = (p[1] || "").replace(/\u0001/g, ":");
                        if (p.length >= 3 && ssidName !== "" && !seenSsids[ssidName]) {
                            seenSsids[ssidName] = true;
                            let active = (p[0] === "yes");
                            if (active) root.wifiSsid = ssidName;
                            let sec = (p[3] || "").trim();
                            wifis.push({
                                "active": active,
                                "ssid": ssidName,
                                "signal": p[2],
                                "secured": (sec !== "" && sec !== "--")
                            });
                        }
                    } else if (line.startsWith("BT_ST:")) root.btEnabled = (line.slice(6).trim() === "yes");
                    else if (line.startsWith("BT:")) {
                        let p = line.slice(3).split("|");
                        if (p.length >= 4) {
                            let mac = p[0];
                            let paired = (p[1] === "yes");
                            let conn = (p[2] === "yes");
                            let name = p[3].trim();
                            let isMacOnly = /^[0-9A-Fa-f]{2}([-:][0-9A-Fa-f]{2}){5}$/.test(name);
                            if (paired || !isMacOnly) {
                                bts.push({ "mac": mac, "paired": paired, "connected": conn, "name": name });
                            }
                        }
                    }
                }
                bts.sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired));
                root.savedWifis = saved;
                root.wifiList = wifis;
                root.btDevices = bts;
            }
        }
    }

    Component.onCompleted: {
        refresh();
    }
}
