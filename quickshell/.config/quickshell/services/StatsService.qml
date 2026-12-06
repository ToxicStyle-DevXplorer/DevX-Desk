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

    function refresh() {
        if (!statsProc.running) {
            statsProc.running = true;
        }
    }

    property Process statsProc: Process {
        command: ["sh", "-c",
            "head -n1 /proc/stat; " +
            "awk '/MemTotal|MemAvailable/{print $1,$2}' /proc/meminfo; " +
            "temp=0; for z in /sys/class/thermal/thermal_zone*; do t=$(cat \"$z/type\" 2>/dev/null); case \"$t\" in x86_pkg_temp|k10temp|zenpower|coretemp|acpitz) [ -r \"$z/temp\" ] && temp=$(cat \"$z/temp\") && break;; esac; done; [ \"$temp\" -eq 0 ] && [ -r /sys/class/thermal/thermal_zone0/temp ] && temp=$(cat /sys/class/thermal/thermal_zone0/temp); echo \"TEMP:$((temp/1000))\"; " +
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
                        let t = parseInt(line.slice(5)) || 0;
                        if (t > 0) root.cpuTemp = t;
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
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
