pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int volume: 0
    property bool muted: false
    property int brightness: 100
    property var audioSinks: []
    property string activeSinkName: "OUTPUT"

    property int _lastVolume: -1
    property bool _lastMuted: false
    property int _lastBrightness: -1
    property bool _initialized: false

    signal osdRequested(string osdType)

    function setVolumePercent(pct) {
        let val = Math.round(Math.max(0, Math.min(100, pct)));
        root.volume = val;
        root._lastVolume = val;
        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", val + "%"]);
    }

    function toggleMute() {
        root.muted = !root.muted;
        root._lastMuted = root.muted;
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
    }

    function setBrightnessPercent(pct) {
        let val = Math.max(5, Math.round(Math.max(0, Math.min(100, pct))));
        root.brightness = val;
        root._lastBrightness = val;
        Quickshell.execDetached(["brightnessctl", "set", val + "%"]);
    }

    function setAudioSink(sinkId) {
        Quickshell.execDetached(["wpctl", "set-default", "" + sinkId]);
        scheduleRefresh();
    }

    function refreshSinks() {
        if (!sinksProc.running) {
            sinksProc.running = true;
        }
    }

    function scheduleRefresh() {
        refreshDelay.restart();
        refreshFollowup.restart();
    }

    property Timer refreshDelay: Timer {
        interval: 350
        onTriggered: root.refreshSinks()
    }

    property Timer refreshFollowup: Timer {
        interval: 1400
        onTriggered: root.refreshSinks()
    }

    property Process pollProc: Process {
        command: ["sh", "-c",
            "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo 'Volume: 0.00'; " +
            "brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d '%' || echo '100'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length < 2) return;

                let volLine = lines[0];
                let volMatch = volLine.match(/Volume:\s*([0-9.]+)/);
                let newVol = volMatch ? Math.round(parseFloat(volMatch[1]) * 100) : 0;
                let newMuted = volLine.indexOf("MUTED") !== -1;

                if (root._initialized && root._lastVolume !== -1 && (newVol !== root._lastVolume || newMuted !== root._lastMuted)) {
                    root.volume = newVol;
                    root.muted = newMuted;
                    root.osdRequested("volume");
                }
                root.volume = newVol;
                root.muted = newMuted;
                root._lastVolume = newVol;
                root._lastMuted = newMuted;

                let newBright = parseInt(lines[1]) || 0;
                if (root._initialized && root._lastBrightness !== -1 && newBright !== root._lastBrightness) {
                    root.brightness = newBright;
                    root.osdRequested("brightness");
                }
                root.brightness = newBright;
                root._lastBrightness = newBright;
                root._initialized = true;
            }
        }
    }

    property Timer pollTimer: Timer {
        interval: 350
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!pollProc.running) pollProc.running = true
    }

    property Process sinksProc: Process {
        command: ["sh", "-c",
            "wpctl status 2>/dev/null | awk '/^[ │├└]*Sinks:/{flag=1; next} /^[ │├└]*(Sink endpoints:|Sources:|Source endpoints:|Filters:|Streams:)/{flag=0} flag && /[0-9]+\\./{print \"SINK:\"$0}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let sinks = [];
                let lines = text.trim().split("\n");
                for (let line of lines) {
                    if (line.startsWith("SINK:")) {
                        let raw = line.slice(5).replace(/[│├└─]/g, "").trim();
                        let active = raw.startsWith("*");
                        if (active) raw = raw.slice(1).trim();
                        let m = raw.match(/^(\d+)\.\s+(.+?)(\s+\[vol:.*\])?$/);
                        if (m) {
                            let sid = m[1];
                            let sname = m[2].trim();
                            sinks.push({ "id": sid, "active": active, "name": sname });
                            if (active) root.activeSinkName = sname;
                        }
                    }
                }
                root.audioSinks = sinks;
            }
        }
    }

    Component.onCompleted: {
        refreshSinks();
    }
}
