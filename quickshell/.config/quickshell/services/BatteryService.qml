pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int batteryPercent: 100
    property string batteryStatus: "Full"
    property bool hasBattery: false
    property string _savedAcProfile: "balanced"

    property string powerProfile: "balanced"
    property int chargeThreshold: 100
    property bool lockOnSuspend: true
    property bool autoPowerSave: true

    property string _lastBatteryStatus: ""
    property bool _lowBatWarned: false
    property bool _initialized: false

    signal hwOsdRequested(string icon, string title, string sub, bool isAlert)

    function applyBatteryPowerMode(onBattery) {
        if (!root.autoPowerSave) return;
        if (onBattery) {
            if (root.powerProfile !== "power-saver") {
                root._savedAcProfile = root.powerProfile;
                root.setPowerProfile("power-saver");
            }
            Quickshell.execDetached(["sh", "-c", "echo 1 > \"$HOME/.cache/devx-on-battery\"; hyprctl keyword decoration:blur:enabled false >/dev/null 2>&1; hyprctl keyword decoration:shadow:enabled false >/dev/null 2>&1"]);
        } else {
            let restore = root._savedAcProfile || "balanced";
            if (root.powerProfile === "power-saver" && restore !== "power-saver") {
                root.setPowerProfile(restore);
            }
            Quickshell.execDetached(["sh", "-c", "echo 0 > \"$HOME/.cache/devx-on-battery\"; hyprctl keyword decoration:blur:enabled true >/dev/null 2>&1; hyprctl keyword decoration:shadow:enabled true >/dev/null 2>&1"]);
        }
    }

    function setPowerProfile(prof) {
        root.powerProfile = prof;
        Quickshell.execDetached(["powerprofilesctl", "set", prof]);
    }

    function toggleChargeLimit() {
        let nextLimit = (root.chargeThreshold === 75) ? 100 : 75;
        let limVal = nextLimit === 75 ? "75" : "100";
        let consVal = nextLimit === 75 ? "1" : "0";
        let cmd = "BAT_F=$(ls /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -n1); " +
                  "if [ -n \"$BAT_F\" ] && [ -w \"$BAT_F\" ]; then echo " + limVal + " > \"$BAT_F\"; " +
                  "elif [ -w /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode ]; then echo " + consVal + " > /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode; " +
                  "elif [ -n \"$BAT_F\" ]; then pkexec sh -c 'echo " + limVal + " > \"'$BAT_F'\"'; " +
                  "else pkexec sh -c 'echo " + consVal + " > /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode'; fi";
        Quickshell.execDetached(["sh", "-c", cmd]);
        scheduleRefresh();
    }

    function refreshPowerStatus() {
        if (!powerStatusProc.running) {
            powerStatusProc.running = true;
        }
    }

    function scheduleRefresh() {
        refreshDelay.restart();
        refreshFollowup.restart();
    }

    property Timer refreshDelay: Timer {
        interval: 400
        onTriggered: root.refreshPowerStatus()
    }

    property Timer refreshFollowup: Timer {
        interval: 1500
        onTriggered: root.refreshPowerStatus()
    }

    property Process batPollProc: Process {
        command: ["sh", "-c",
            "if [ -d /sys/class/power_supply/BAT0 ]; then " +
            "  cat /sys/class/power_supply/BAT0/capacity; cat /sys/class/power_supply/BAT0/status; " +
            "elif [ -d /sys/class/power_supply/BAT1 ]; then " +
            "  cat /sys/class/power_supply/BAT1/capacity; cat /sys/class/power_supply/BAT1/status; " +
            "else echo 'NONE'; fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length === 0) return;

                if (lines[0] !== "NONE" && lines.length >= 2) {
                    root.hasBattery = true;
                    let pct = parseInt(lines[0]) || 0;
                    let st = lines[1].trim();

                    if (root._initialized && root._lastBatteryStatus !== "" && st !== root._lastBatteryStatus) {
                        if (st === "Charging") {
                            root.hwOsdRequested("\uDB80\uDC84", "AC POWER CONNECTED", "CHARGING • " + pct + "%", false);
                            root._lowBatWarned = false;
                            root.applyBatteryPowerMode(false);
                        } else if (st === "Discharging") {
                            root.hwOsdRequested("\uDB80\uDC79", "ON BATTERY POWER", "ECO MODE • " + pct + "%", false);
                            root.applyBatteryPowerMode(true);
                        }
                    }

                    if (root._initialized && st === "Discharging" && pct <= 15 && !root._lowBatWarned) {
                        root._lowBatWarned = true;
                        root.hwOsdRequested("\uDB80\uDC83", "LOW BATTERY WARNING", pct + "% REMAINING — PLUG IN AC", true);
                    } else if (pct > 20) {
                        root._lowBatWarned = false;
                    }

                    root.batteryPercent = pct;
                    root.batteryStatus = st;
                    root._lastBatteryStatus = st;
                } else {
                    root.hasBattery = false;
                }
                root._initialized = true;
            }
        }
    }

    property Timer batPollTimer: Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!batPollProc.running) batPollProc.running = true
    }

    property Process powerStatusProc: Process {
        command: ["sh", "-c",
            "echo \"PROF:$(powerprofilesctl get 2>/dev/null || echo balanced)\"; " +
            "BAT_F=$(ls /sys/class/power_supply/BAT*/charge_control_end_threshold 2>/dev/null | head -n1); " +
            "if [ -n \"$BAT_F\" ]; then " +
            "  echo \"LIM:$(cat \"$BAT_F\")\"; " +
            "elif [ -f /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode ]; then " +
            "  [ \"$(cat /sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode)\" = \"1\" ] && echo 'LIM:75' || echo 'LIM:100'; " +
            "else echo 'LIM:100'; fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                for (let line of text.trim().split("\n")) {
                    if (line.startsWith("PROF:")) root.powerProfile = line.slice(5).trim();
                    else if (line.startsWith("LIM:")) root.chargeThreshold = (parseInt(line.slice(4)) <= 80) ? 75 : 100;
                }
            }
        }
    }

    Component.onCompleted: {
        refreshPowerStatus();
    }
}
