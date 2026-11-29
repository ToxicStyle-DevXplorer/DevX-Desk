pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

QtObject {
    id: root

    // --- Звук и яркость ---
    property int volume: 0
    property bool muted: false
    property int brightness: 100

    // --- Состояние OSD ---
    property string osdType: "volume"
    property bool osdVisible: false

    // --- Батарея ---
    property int batteryPercent: 100
    property string batteryStatus: "Full"
    property bool hasBattery: false

    // --- Раскладка ---
    property string layout: "EN"

    // --- Состояние оверлеев ---
    property bool wallpaperPickerOpen: false
    property bool controlCenterOpen: false
    property bool dashboardOpen: false

    // --- Питание и лимит заряда ---
    property string powerProfile: "balanced"
    property int chargeThreshold: 100

    // --- Сеть и Bluetooth ---
    property bool wifiEnabled: true
    property string wifiSsid: ""
    property var wifiList: []
    property bool btEnabled: false
    property var btDevices: []

    // --- Телеметрия Dashboard ---
    property int cpuUsage: 0
    property int cpuTemp: 0
    property real ramUsedGb: 0.0
    property real ramTotalGb: 0.0
    property int ramPercent: 0
    property int diskPercent: 0
    property string diskLabel: "0 / 0 GB"
    property string uptimeStr: "0m"

    property var cpuHistory: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property var ramHistory: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]

    // --- Внутренние переменные отслеживания ---
    property int _lastVolume: -1
    property bool _lastMuted: false
    property int _lastBrightness: -1
    property bool _initialized: false
    property real _prevIdle: 0
    property real _prevTotal: 0

    // --- Управление OSD ---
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

    // --- Переключение оверлеев ---
    function toggleWallpaperPicker() {
        root.wallpaperPickerOpen = !root.wallpaperPickerOpen;
        if (root.wallpaperPickerOpen) {
            root.controlCenterOpen = false;
            root.dashboardOpen = false;
        }
    }

    function toggleControlCenter() {
        root.controlCenterOpen = !root.controlCenterOpen;
        if (root.controlCenterOpen) {
            root.wallpaperPickerOpen = false;
            root.dashboardOpen = false;
            refreshControlCenter();
        }
    }

    function toggleDashboard() {
        root.dashboardOpen = !root.dashboardOpen;
        if (root.dashboardOpen) {
            root.wallpaperPickerOpen = false;
            root.controlCenterOpen = false;
            statsProc.running = true;
        }
    }

    // --- Быстрые действия из Dashboard ---
    function runQuickAction(action) {
        root.dashboardOpen = false;
        if (action === "screenshot") {
            Quickshell.execDetached(["sh", "-c", "sleep 0.25 && grim -g \"$(slurp)\" - | tee ~/Pictures/Screenshots/$(date +%Y-%m-%d_%H-%M-%S).png | wl-copy"]);
        } else if (action === "wallpapers") {
            root.toggleWallpaperPicker();
        } else if (action === "colorpicker") {
            Quickshell.execDetached(["sh", "-c", "sleep 0.25 && hyprpicker -a"]);
        } else if (action === "clearclip") {
            Quickshell.execDetached(["cliphist", "wipe"]);
        } else if (action === "reload") {
            Quickshell.execDetached(["hyprctl", "reload"]);
        }
    }

    // --- Управление питанием, Wi-Fi и Bluetooth ---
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

    // --- Поллинг звука, яркости и батареи (250 мс) ---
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

    // --- Поллинг Control Center ---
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

    // --- Поллинг телеметрии Dashboard (1000 мс) ---
    property Process statsProc: Process {
        command: ["sh", "-c",
            "head -n1 /proc/stat; " +
            "awk '/MemTotal|MemAvailable/{print $1,$2}' /proc/meminfo; " +
            "temp=0; for z in /sys/class/thermal/thermal_zone*/temp; do [ -r \"$z\" ] && v=$(cat \"$z\") && [ \"$v\" -gt \"$temp\" ] && temp=$v; done; echo \"TEMP:$((temp/1000))\"; " +
            "df -BG / | awk 'NR==2{gsub(\"G\",\"\"); print \"DISK:\"$5\"|\"$3\"/\"$2\" GB\"}'; " +
            "uptime -p | sed 's/^up /UP:/'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                let memTotal = 0;
                let memAvail = 0;

                for (let line of lines) {
                    if (line.startsWith("cpu ")) {
                        let p = line.trim().split(/\s+/).slice(1).map(Number);
                        let idle = (p[3] || 0) + (p[4] || 0);
                        let total = p.reduce((a, b) => a + b, 0);
                        if (root._prevTotal > 0 && total > root._prevTotal) {
                            let diffIdle = idle - root._prevIdle;
                            let diffTotal = total - root._prevTotal;
                            root.cpuUsage = Math.max(0, Math.min(100, Math.round((1 - diffIdle / diffTotal) * 100)));
                        }
                        root._prevIdle = idle;
                        root._prevTotal = total;

                        let cHist = root.cpuHistory.slice(1);
                        cHist.push(root.cpuUsage);
                        root.cpuHistory = cHist;
                    } else if (line.startsWith("MemTotal:")) {
                        memTotal = parseInt(line.split(/\s+/)[1]) || 0;
                    } else if (line.startsWith("MemAvailable:")) {
                        memAvail = parseInt(line.split(/\s+/)[1]) || 0;
                    } else if (line.startsWith("TEMP:")) {
                        root.cpuTemp = parseInt(line.slice(5)) || 0;
                    } else if (line.startsWith("DISK:")) {
                        let d = line.slice(5).split("|");
                        root.diskPercent = parseInt(d[0]) || 0;
                        root.diskLabel = d[1] || "";
                    } else if (line.startsWith("UP:")) {
                        root.uptimeStr = line.slice(3).trim();
                    }
                }

                if (memTotal > 0) {
                    let usedKb = memTotal - memAvail;
                    root.ramTotalGb = Math.round((memTotal / 1048576) * 10) / 10;
                    root.ramUsedGb = Math.round((usedKb / 1048576) * 10) / 10;
                    root.ramPercent = Math.round((usedKb / memTotal) * 100);

                    let rHist = root.ramHistory.slice(1);
                    rHist.push(root.ramPercent);
                    root.ramHistory = rHist;
                }
            }
        }
    }

    property Timer statsTimer: Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!statsProc.running) statsProc.running = true;
        }
    }

    // --- IPC-триггеры от хоткеев Hyprland (Super+W, Super+A, Super+Tab) ---
    property Process ipcPollProc: Process {
        command: ["sh", "-c",
            "[ -f /tmp/devx-toggle-wall ] && rm -f /tmp/devx-toggle-wall && echo WALL; " +
            "[ -f /tmp/devx-toggle-cc ] && rm -f /tmp/devx-toggle-cc && echo CC; " +
            "[ -f /tmp/devx-toggle-dash ] && rm -f /tmp/devx-toggle-dash && echo DASH"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.indexOf("WALL") !== -1) root.toggleWallpaperPicker();
                if (text.indexOf("CC") !== -1) root.toggleControlCenter();
                if (text.indexOf("DASH") !== -1) root.toggleDashboard();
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

    // --- Раскладка клавиатуры Hyprland ---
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
