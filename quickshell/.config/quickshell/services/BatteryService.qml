pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int batteryPercent: 100
    property string batteryStatus: "Full"
    property bool hasBattery: false
    property string _batDir: ""
    property string _savedAcProfile: "balanced"

    property string powerProfile: "balanced"
    property int chargeThreshold: 100
    property bool lockOnSuspend: true
    property bool autoPowerSave: true

    property string _lastBatteryStatus: ""
    property bool _lowBatWarned: false
    property bool _initialized: false
    property int _pendingCap: -1
    property string _pendingStat: ""

    signal hwOsdRequested(string icon, string title, string sub, bool isAlert)

    function _evaluateBattery() {
        if (root._pendingCap < 0 || root._pendingStat === "") return;
        let pct = root._pendingCap;
        let st = root._pendingStat;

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
        root._initialized = true;
    }

    function applyBatteryPowerMode(onBattery) {
        if (!root.autoPowerSave) return;
        if (onBattery) {
            if (root.powerProfile !== "power-saver") {
                root._savedAcProfile = root.powerProfile;
                root.setPowerProfile("power-saver");
            }
            Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.cache\" && echo 1 > \"$HOME/.cache/devx-on-battery\"; hyprctl keyword decoration:blur:enabled false >/dev/null 2>&1; hyprctl keyword decoration:shadow:enabled false >/dev/null 2>&1"]);
        } else {
            let restore = root._savedAcProfile || "balanced";
            if (root.powerProfile === "power-saver" && restore !== "power-saver") {
                root.setPowerProfile(restore);
            }
            Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.cache\" && echo 0 > \"$HOME/.cache/devx-on-battery\"; hyprctl keyword decoration:blur:enabled true >/dev/null 2>&1; hyprctl keyword decoration:shadow:enabled true >/dev/null 2>&1"]);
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
        let script =
            "BAT_F=''; CONS_F=''; " +
            "for f in /sys/class/power_supply/*/charge_control_end_threshold /sys/class/power_supply/*/charge_stop_threshold; do [ -f \"$f\" ] && BAT_F=\"$f\" && break; done; " +
            "for f in /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode /sys/bus/wmi/drivers/acer-wmi-battery/*/health_mode; do [ -f \"$f\" ] && CONS_F=\"$f\" && break; done; " +
            "TARGET=''; VAL=''; " +
            "if [ -n \"$BAT_F\" ]; then TARGET=\"$BAT_F\"; VAL=\"$1\"; " +
            "elif [ -n \"$CONS_F\" ]; then TARGET=\"$CONS_F\"; VAL=\"$2\"; " +
            "else exit 0; fi; " +
            "case \"$TARGET\" in *..* ) exit 1 ;; /sys/class/power_supply/*/charge_control_end_threshold|/sys/class/power_supply/*/charge_stop_threshold|/sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode|/sys/bus/wmi/drivers/acer-wmi-battery/*/health_mode) ;; *) exit 1 ;; esac; " +
            "case \"$VAL\" in 75|100|0|1) ;; *) exit 1 ;; esac; " +
            "if [ -w \"$TARGET\" ]; then printf '%s\\n' \"$VAL\" > \"$TARGET\"; " +
            "else pkexec sh -c 'case \"$2\" in *..* ) exit 1 ;; /sys/class/power_supply/*/charge_control_end_threshold|/sys/class/power_supply/*/charge_stop_threshold|/sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode|/sys/bus/wmi/drivers/acer-wmi-battery/*/health_mode) ;; *) exit 1 ;; esac; case \"$1\" in 75|100|0|1) ;; *) exit 1 ;; esac; printf \"%s\\n\" \"$1\" > \"$2\"' _ \"$VAL\" \"$TARGET\"; fi";
        Quickshell.execDetached(["sh", "-c", script, "_", limVal, consVal]);
        scheduleRefresh();
    }

    function refreshPowerStatus() {
        if (!powerStatusProc.running) powerStatusProc.running = true;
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

    property Process batDetectProc: Process {
        command: ["sh", "-c",
            "for d in /sys/class/power_supply/BAT* /sys/class/power_supply/CMB* /sys/class/power_supply/BATT* /sys/class/power_supply/macsmc-battery; do " +
            "  if [ -f \"$d/capacity\" ] && [ -f \"$d/status\" ]; then echo \"$d\"; exit 0; fi; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let d = text.trim();
                if (d !== "") {
                    root._batDir = d;
                    root.hasBattery = true;
                    capView.reload();
                    statusView.reload();
                } else {
                    root._batDir = "";
                    root.hasBattery = false;
                }
            }
        }
    }

    FileView {
        id: capView
        path: root._batDir !== "" ? (root._batDir + "/capacity") : ""
        blockLoading: false
        onLoaded: {
            root._pendingCap = parseInt(text().trim()) || 0;
            root._evaluateBattery();
        }
    }

    FileView {
        id: statusView
        path: root._batDir !== "" ? (root._batDir + "/status") : ""
        blockLoading: false
        onLoaded: {
            root._pendingStat = text().trim();
            root._evaluateBattery();
        }
    }

    property Timer batPollTimer: Timer {
        interval: 5000
        running: root.hasBattery
        repeat: true
        triggeredOnStart: false
        onTriggered: {
            if (root._batDir !== "") {
                capView.reload();
                statusView.reload();
            }
        }
    }

    property Process powerStatusProc: Process {
        command: ["sh", "-c",
            "echo \"PROF:$(powerprofilesctl get 2>/dev/null || echo balanced)\"; " +
            "BAT_F=$(ls /sys/class/power_supply/*/charge_control_end_threshold /sys/class/power_supply/*/charge_stop_threshold 2>/dev/null | head -n1); " +
            "CONS_F=$(ls /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode /sys/bus/wmi/drivers/acer-wmi-battery/*/health_mode 2>/dev/null | head -n1); " +
            "if [ -n \"$BAT_F\" ]; then " +
            "  echo \"LIM:$(cat \"$BAT_F\")\"; " +
            "elif [ -n \"$CONS_F\" ]; then " +
            "  [ \"$(cat \"$CONS_F\")\" = \"1\" ] && echo 'LIM:75' || echo 'LIM:100'; " +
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
        batDetectProc.running = true;
        refreshPowerStatus();
    }
}
