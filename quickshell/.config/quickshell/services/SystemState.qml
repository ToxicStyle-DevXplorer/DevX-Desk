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
    property string osdType: "volume" // "volume" | "brightness"
    property bool osdVisible: false

    // --- Батарея ---
    property int batteryPercent: 100
    property string batteryStatus: "Full" // "Charging" | "Discharging" | "Full" | "Not charging"
    property bool hasBattery: false

    // --- Раскладка ---
    property string layout: "EN"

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

    // Опрос звука, яркости и батареи каждые 250 мс (лёгкий one-shot shell)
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

                // 1. Звук ("Volume: 0.45" или "Volume: 0.45 [MUTED]")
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

                // 2. Яркость
                let newBright = parseInt(lines[1]) || 0;
                if (root._lastBrightness !== -1 && newBright !== root._lastBrightness) {
                    root.brightness = newBright;
                    root.showOsd("brightness");
                }
                root.brightness = newBright;
                root._lastBrightness = newBright;

                // 3. Батарея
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

    // --- Отслеживание раскладки через Hyprland ---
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
