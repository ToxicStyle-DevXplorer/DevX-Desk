pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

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

    property real _prevIdle: 0
    property real _prevTotal: 0
    property string _tempPath: ""

    function refresh() {
        statView.reload();
        memView.reload();
        if (root._tempPath !== "") tempView.reload();
        uptimeView.reload();
    }

    function refreshDisk() {
        if (!diskProc.running) diskProc.running = true;
    }

    FileView {
        id: statView
        path: "/proc/stat"
        blockLoading: false
        onLoaded: {
            let firstLine = text().split("\n")[0] || "";
            if (firstLine.startsWith("cpu ")) {
                let p = firstLine.trim().split(/\s+/).slice(1).map(Number);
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
            }
        }
    }

    FileView {
        id: memView
        path: "/proc/meminfo"
        blockLoading: false
        onLoaded: {
            let memTotal = 0;
            let memAvail = 0;
            for (let line of text().split("\n")) {
                if (line.startsWith("MemTotal:")) memTotal = parseInt(line.split(/\s+/)[1]) || 0;
                else if (line.startsWith("MemAvailable:")) memAvail = parseInt(line.split(/\s+/)[1]) || 0;
                if (memTotal > 0 && memAvail > 0) break;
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

    property Process tempDetectProc: Process {
        command: ["sh", "-c",
            "for h in /sys/class/hwmon/hwmon*; do " +
            "  [ -r \"$h/name\" ] || continue; read -r n < \"$h/name\"; " +
            "  case \"$n\" in k10temp|coretemp|zenpower|cpu_thermal|asahi*) " +
            "    for t in \"$h\"/temp*_input; do [ -r \"$t\" ] && { echo \"$t\"; exit 0; }; done ;; " +
            "  esac; " +
            "done; " +
            "for z in /sys/class/thermal/thermal_zone*; do " +
            "  [ -r \"$z/type\" ] && [ -r \"$z/temp\" ] || continue; read -r zt < \"$z/type\"; " +
            "  case \"$zt\" in *x86_pkg*|*cpu*|*CPU*|*acpitz*) echo \"$z/temp\"; exit 0 ;; esac; " +
            "done; " +
            "[ -r /sys/class/thermal/thermal_zone0/temp ] && echo /sys/class/thermal/thermal_zone0/temp || true"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = text.trim();
                if (p !== "") {
                    root._tempPath = p;
                    tempView.reload();
                }
            }
        }
    }

    FileView {
        id: tempView
        path: root._tempPath
        blockLoading: false
        onLoaded: {
            let t = Math.round((parseInt(text().trim()) || 0) / 1000);
            if (t > 0) root.cpuTemp = t;
        }
    }

    FileView {
        id: uptimeView
        path: "/proc/uptime"
        blockLoading: false
        onLoaded: {
            let sec = Math.floor(parseFloat(text().trim().split(/\s+/)[0]) || 0);
            let d = Math.floor(sec / 86400);
            let h = Math.floor((sec % 86400) / 3600);
            let m = Math.floor((sec % 3600) / 60);
            let parts = [];
            if (d > 0) parts.push(d + "d");
            if (h > 0) parts.push(h + "h");
            parts.push(m + "m");
            root.uptimeStr = parts.join(" ");
        }
    }

    // Диск опрашиваем отдельно раз в 60 секунд
    property Process diskProc: Process {
        command: ["df", "-BG", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                if (lines.length >= 2) {
                    let cols = lines[1].trim().split(/\s+/);
                    if (cols.length >= 5) {
                        root.diskPercent = parseInt(cols[4].replace("%", "")) || 0;
                        let used = cols[2].replace("G", "");
                        let total = cols[1].replace("G", "");
                        root.diskLabel = used + "/" + total + " GB";
                    }
                }
            }
        }
    }

    property Timer statsTimer: Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    property Timer diskTimer: Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshDisk()
    }

    Component.onCompleted: {
        tempDetectProc.running = true;
    }
}
