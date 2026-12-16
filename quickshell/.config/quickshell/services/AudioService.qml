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
    property string _blDir: ""
    property int _blMax: 0
    property bool _usePactlEvents: false

    signal osdRequested(string osdType)

    function setVolumePercent(pct) {
        let val = Math.round(Math.max(0, Math.min(100, pct)));
        root.volume = val;
        root._lastVolume = val;
        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", val + "%"]);
        scheduleVolumePoll();
    }

    function toggleMute() {
        root.muted = !root.muted;
        root._lastMuted = root.muted;
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
        scheduleVolumePoll();
    }

    function setBrightnessPercent(pct) {
        let val = Math.max(5, Math.round(Math.max(0, Math.min(100, pct))));
        root.brightness = val;
        root._lastBrightness = val;
        Quickshell.execDetached(["brightnessctl", "set", val + "%"]);
        if (root._blDir !== "") blView.reload();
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

    function scheduleVolumePoll() {
        volDebounce.restart();
    }

    function scheduleRefresh() {
        refreshDelay.restart();
        refreshFollowup.restart();
    }

    property Timer volDebounce: Timer {
        interval: 60
        onTriggered: if (!volProc.running) volProc.running = true
    }

    property Timer refreshDelay: Timer {
        interval: 350
        onTriggered: root.refreshSinks()
    }

    property Timer refreshFollowup: Timer {
        interval: 1400
        onTriggered: root.refreshSinks()
    }

    // Автоопределение sysfs-подсветки (чтение через FileView без спавна brightnessctl)
    property Process blDetectProc: Process {
        command: ["sh", "-c",
            "for d in /sys/class/backlight/*; do " +
            "  if [ -r \"$d/brightness\" ] && [ -r \"$d/max_brightness\" ]; then " +
            "    printf '%s|%s\\n' \"$d\" \"$(cat \"$d/max_brightness\")\"; exit 0; " +
            "  fi; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let parts = text.trim().split("|");
                if (parts.length >= 2 && parts[0] !== "") {
                    root._blDir = parts[0];
                    root._blMax = Math.max(1, parseInt(parts[1], 10) || 100);
                    blView.reload();
                }
            }
        }
    }

    FileView {
        id: blView
        path: root._blDir !== "" ? (root._blDir + "/brightness") : ""
        blockLoading: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            if (root._blMax <= 0) return;
            let cur = parseInt(text().trim(), 10) || 0;
            let newBright = Math.max(0, Math.min(100, Math.round((cur * 100) / root._blMax)));
            if (root._initialized && root._lastBrightness !== -1 && newBright !== root._lastBrightness) {
                root.brightness = newBright;
                root.osdRequested("brightness");
            }
            root.brightness = newBright;
            root._lastBrightness = newBright;
        }
    }

    // Событийная подписка PipeWire/PulseAudio: 0% CPU в простое, мгновенный OSD при изменении громкости
    property Process pactlWatchProc: Process {
        command: ["sh", "-c", "command -v pactl >/dev/null 2>&1 && exec pactl subscribe || exit 1"]
        stdout: SplitParser {
            onRead: (line) => {
                if (!root._usePactlEvents) root._usePactlEvents = true;
                if (line.indexOf("on sink") !== -1 || line.indexOf("on server") !== -1) {
                    root.scheduleVolumePoll();
                    if (line.indexOf("new") !== -1 || line.indexOf("remove") !== -1 || line.indexOf("on server") !== -1) {
                        root.scheduleRefresh();
                    }
                }
            }
        }
        onExited: {
            root._usePactlEvents = false;
        }
    }

    property Process volProc: Process {
        command: ["sh", "-c",
            "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo 'Volume: 0.00'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let volLine = text.trim();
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
                root._initialized = true;
            }
        }
    }

    // Редкий фолбэк-таймер (только если нет pactl subscribe или для редкой страховки)
    property Timer pollTimer: Timer {
        interval: root._usePactlEvents ? 15000 : 1500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!volProc.running) volProc.running = true;
            if (root._blDir !== "") blView.reload();
        }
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
        blDetectProc.running = true;
        pactlWatchProc.running = true;
        refreshSinks();
    }
}
