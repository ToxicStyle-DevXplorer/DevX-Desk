pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

QtObject {
    id: root

    property int volume: 0
    property bool muted: false
    property int brightness: 100

    property string osdType: "volume"
    property bool osdVisible: false

    property int batteryPercent: 100
    property string batteryStatus: "Full"
    property bool hasBattery: false

    property string layout: "EN"

    property bool wallpaperPickerOpen: false
    property bool controlCenterOpen: false

    property string powerProfile: "balanced"
    property int chargeThreshold: 100

    property bool wifiEnabled: true
    property string wifiSsid: ""
    property var wifiList: []
    property bool btEnabled: false
    property var btDevices: []

    property int _lastVolume: -1
    property bool _lastMuted: false
    property int _lastBrightness: -1
    property bool _initialized: false

    property Timer osdTimer: Timer {
        interval: 1500
        onTriggered: root.osdVisible = false
    }

    function showOsd(type) {
        if (!root._initialized) return;
        root.osdType = type;
        root.osdVisible = true;
        osdTimer.restart();
    }

    function toggleWallpaperPicker() {
        root.wallpaperPickerOpen = !root.wallpaperPickerOpen;
        if (root.wallpaperPickerOpen) root.controlCenterOpen = false;
    }

    function toggleControlCenter() {
        root.controlCenterOpen = !root.controlCenterOpen;
        if (root.controlCenterOpen) {
            root.wallpaperPickerOpen = false;
            refreshControlCenter();
        }
    }

    function refreshControlCenter() {
        ccStatusProc.running = true;
    }

    function setPowerProfile(prof) {
        root.powerProfile = prof;
        Quickshell.execDetached(["powerprofilesctl", "set", prof]);
    }

    function toggleChargeLimit() {
        let nextLimit = (root.chargeThreshold === 75) ? 100 : 75;
        root.chargeThreshold = nextLimit;
        let cmd = nextLimit === 75
            ? "if [ -w /sys/class/power_supply/BAT0/charge_control_end_threshold ]; then echo 75 > /sys/class/power_supply/BAT0/charge_control_end_threshold; " +
              "elif [ -w /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode ]; then echo 1 > /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode; " +
              "else pkexec sh -c 'echo 75 > /sys/class/power_supply/BAT0/charge_control_end_threshold 2>/dev/null || echo 1 > /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode'; fi"
            : "if [ -w /sys/class/power_supply/BAT0/charge_control_end_threshold ]; then echo 100 > /sys/class/power_supply/BAT0/charge_control_end_threshold; " +
              "elif [ -w /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode ]; then echo 0 > /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode; " +
              "else pkexec sh -c 'echo 100 > /sys/class/power_supply/BAT0/charge_control_end_threshold 2>/dev/null || echo 0 > /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode'; fi";
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    function toggleWifi() {
        let next = !root.wifiEnabled;
        root.wifiEnabled = next;
        Quickshell.execDetached(["nmcli", "radio", "wifi", next ? "on" : "off"]);
        ccRefreshDelay.restart();
    }

    function connectWifi(ssid) {
        Quickshell.execDetached(["nmcli", "device", "wifi", "connect", ssid]);
        ccRefreshDelay.restart();
    }

    function toggleBluetooth() {
        let next = !root.btEnabled;
        root.btEnabled = next;
        Quickshell.execDetached(["bluetoothctl", "power", next ? "on" : "off"]);
        ccRefreshDelay.restart();
    }

    function toggleBtDevice(mac, connected) {
        Quickshell.execDetached(["bluetoothctl", connected ? "disconnect" : "connect", mac]);
        ccRefreshDelay.restart();
    }

    property Process pollProc: Process {
        command: ["sh", "-c",
            "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo 'Volume: 0.00'; " +
            "brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d '%' || echo '100'; " +
            "if [ -d /sys/class/power_supply/BAT0 ]; then " +
            "  cat /sys/class/power_supply/BAT0/capacity; cat /sys/class/power_supply/BAT0/status; " +
            "elif [ -d /sys/class/power_supply/BAT1 ]; then " +
            "  cat /sys/class/power_supply/BAT1/capacity; cat /sys/class/power_supply/BAT1/status; " +
            "else echo 'NONE'; fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 3) return;

                let volLine = lines[0];
                let volMatch = volLine.match(/Volume:\s*([0-9.]+)/);
                let newVol = volMatch ? Math.round(parseFloat(volMatch[1]) * 100) : 0;
                let newMuted = volLine.indexOf("MUTED") !== -1;

                if (root._lastVolume !== -1 && (newVol !== root._lastVolume || newMuted !== root._lastMuted)) {
                    root.volume = newVol;
                    root.muted = newMuted;
                    root.showOsd("volume");
                }
                root.volume = newVol;
                root.muted = newMuted;
                root._lastVolume = newVol;
                root._lastMuted = newMuted;

                let newBright = parseInt(lines[1]) || 0;
                if (root._lastBrightness !== -1 && newBright !== root._lastBrightness) {
                    root.brightness = newBright;
                    root.showOsd("brightness");
                }
                root.brightness = newBright;
                root._lastBrightness = newBright;

                if (lines[2] !== "NONE" && lines.length >= 4) {
                    root.hasBattery = true;
                    root.batteryPercent = parseInt(lines[2]) || 0;
                    root.batteryStatus = lines[3].trim();
                } else {
                    root.hasBattery = false;
                }

                root._initialized = true;
            }
        }
    }

    property Timer pollTimer: Timer {
        interval: 250
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!pollProc.running) pollProc.running = true;
        }
    }

    property Timer ccRefreshDelay: Timer {
        interval: 1200
        onTriggered: root.refreshControlCenter()
    }

    property Process ccStatusProc: Process {
        command: ["sh", "-c",
            "echo \"PROF:$(powerprofilesctl get 2>/dev/null || echo balanced)\"; " +
            "if [ -f /sys/class/power_supply/BAT0/charge_control_end_threshold ]; then " +
            "  echo \"LIM:$(cat /sys/class/power_supply/BAT0/charge_control_end_threshold)\"; " +
            "elif [ -f /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode ]; then " +
            "  [ \"$(cat /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode)\" = \"1\" ] && echo 'LIM:75' || echo 'LIM:100'; " +
            "else echo 'LIM:100'; fi; " +
            "echo \"WIFI_ST:$(nmcli radio wifi 2>/dev/null)\"; " +
            "nmcli -t -f ACTIVE,SSID,SIGNAL dev wifi list 2>/dev/null | head -n 6 | sed 's/^/WIFI:/'; " +
            "echo \"BT_ST:$(bluetoothctl show 2>/dev/null | awk '/Powered:/{print $2}')\"; " +
            "bluetoothctl devices Paired 2>/dev/null | while read -r _ mac name; do " +
            "  conn=$(bluetoothctl info \"$mac\" 2>/dev/null | awk '/Connected:/{print $2}'); " +
            "  echo \"BT:$mac|$conn|$name\"; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let wifis = [];
                let bts = [];
                root.wifiSsid = "";
                let lines = text.trim().split("\n");
                for (let line of lines) {
                    if (line.startsWith("PROF:")) root.powerProfile = line.slice(5).trim();
                    else if (line.startsWith("LIM:")) root.chargeThreshold = (parseInt(line.slice(4)) <= 80) ? 75 : 100;
                    else if (line.startsWith("WIFI_ST:")) root.wifiEnabled = (line.slice(8).trim() === "enabled");
                    else if (line.startsWith("WIFI:")) {
                        let p = line.slice(5).split(":");
                        if (p.length >= 3 && p[1] !== "") {
                            let active = (p[0] === "yes");
                            if (active) root.wifiSsid = p[1];
                            wifis.push({ "active": active, "ssid": p[1], "signal": p[2] });
                        }
                    } else if (line.startsWith("BT_ST:")) root.btEnabled = (line.slice(6).trim() === "yes");
                    else if (line.startsWith("BT:")) {
                        let p = line.slice(3).split("|");
                        if (p.length >= 3) {
                            bts.push({ "mac": p[0], "connected": (p[1] === "yes"), "name": p[2] });
                        }
                    }
                }
                root.wifiList = wifis;
                root.btDevices = bts;
            }
        }
    }

    property Process ipcPollProc: Process {
        command: ["sh", "-c",
            "[ -f /tmp/devx-toggle-wall ] && rm -f /tmp/devx-toggle-wall && echo WALL; " +
            "[ -f /tmp/devx-toggle-cc ] && rm -f /tmp/devx-toggle-cc && echo CC"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.indexOf("WALL") !== -1) root.toggleWallpaperPicker();
                if (text.indexOf("CC") !== -1) root.toggleControlCenter();
            }
        }
    }

    property Timer ipcTimer: Timer {
        interval: 150
        running: true
        repeat: true
        onTriggered: {
            if (!ipcPollProc.running) ipcPollProc.running = true;
        }
    }

    property Process layoutProc: Process {
        command: ["sh", "-c", "hyprctl devices -j | grep -A 5 '\"main\": true' | grep 'active_keymap' | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.toLowerCase();
                if (out.indexOf("russian") !== -1) root.layout = "RU";
                else root.layout = "EN";
            }
        }
    }

    property Connections hyprEvents: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout") {
                let data = event.data.toLowerCase();
                if (data.indexOf("russian") !== -1) root.layout = "RU";
                else root.layout = "EN";
            }
        }
    }

    Component.onCompleted: {
        layoutProc.running = true;
    }
}
