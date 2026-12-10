import QtQuick
import QtQuick.Effects
import Quickshell.Io
import "../../../theme"

Item {
    id: root
    property string variant: "m3_bat_progress"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false

    readonly property bool is1x1: variant === "m3_bat_bolt_mini" || variant === "m3_bat_phone_mini"
    readonly property bool is1x2: variant === "m3_bat_clock_1x2"
    readonly property bool is2x1: variant === "m3_bat_data_2x1" || variant === "m3_bat_prog_bar_2x1" || variant === "m3_bat_level_bar" || variant === "m3_bat_earbuds" || variant === "m3_bat_oval" || variant === "m3_bat_oval_2"
    readonly property bool is4x2: variant === "m3_dev_info_large"

    implicitWidth: is1x1 || is1x2 ? 86 : (is4x2 ? 372 : 180)
    implicitHeight: is1x1 || is2x1 ? 86 : 180
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.50 }

    readonly property color sysCard: Qt.rgba(Theme.bgElevated.r, Theme.bgElevated.g, Theme.bgElevated.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 1.0)
    readonly property color sysAcc: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 1.0)
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))

    readonly property color _bgBase: styleMode === "auto" ? sysCard : (useDark ? "#1e1f24" : "#f2f2f7")
    readonly property color bgCard: surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgBase.r, _bgBase.g, _bgBase.b, Math.max(0, Math.min(1, surfaceOpacity)))
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f2f2f7" : "#1c1c1e")
    readonly property color fgMuted: Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.58)
    readonly property color accCol: styleMode === "auto" ? sysAcc : "#5e5ce6"
    readonly property color trackCol: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.12) : (useDark ? "#2c2c34" : "#dedee6")
    readonly property color fillCol: styleMode === "auto" ? (useDark ? Qt.lighter(accCol, 1.15) : Qt.darker(accCol, 1.1)) : (useDark ? "#8e8e98" : "#9e9ea8")
    readonly property color onFill: isBright(fillCol) ? "#111318" : "#ffffff"
    readonly property color onAcc: isBright(accCol) ? "#111318" : "#ffffff"
    readonly property color pillBg: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.08) : (useDark ? "#282930" : "#e6e6ee")

    property int batPct: 75
    property bool isCharging: false
    property string batStatus: "STANDARD LEVEL"
    property string batCap: "4700 mAh"
    property string batVolt: "3.862 V"
    property string batHealth: "Good"
    property string devName: "DevX-Desk"
    property real storUsedGb: 90.1
    property real storPct: 0.62
    property real ramUsedGb: 6.5
    property real ramPct: 0.45
    property int btPct: 34
    property string timeHH: "07"
    property string timeMM: "30"

    readonly property int dispBat: previewMode ? 75 : batPct
    readonly property int dispDevBat: previewMode ? 62 : batPct
    readonly property int dispBt: previewMode ? 34 : btPct
    readonly property real dispStor: previewMode ? 90.1 : storUsedGb
    readonly property real dispRam: previewMode ? 6.5 : ramUsedGb

    Process {
        id: m3Proc
        command: ["python3", "-c", "import glob,os,socket,shutil,time\nbat=75; chg=0; volt='3.862 V'; cap='4700 mAh'; hlth='Good'\nfor p in sorted(glob.glob('/sys/class/power_supply/BAT*')):\n    try:\n        bat=int(open(p+'/capacity').read().strip())\n        st=open(p+'/status').read().strip()\n        chg=1 if st=='Charging' else 0\n        if os.path.exists(p+'/voltage_now'): volt=f'{int(open(p+\"/voltage_now\").read().strip())/1e6:.3f} V'\n        if os.path.exists(p+'/charge_full'): cap=f'{int(open(p+\"/charge_full\").read().strip())//1000} mAh'\n        elif os.path.exists(p+'/energy_full'): cap=f'{int(open(p+\"/energy_full\").read().strip())//10000} mAh'\n        if os.path.exists(p+'/health'): hlth=open(p+'/health').read().strip()\n        break\n    except: pass\ntry:\n    du=shutil.disk_usage('/'); sg=round(du.used/1e9,1); sp=round(du.used/max(1,du.total),2)\nexcept: sg=90.1; sp=0.5\nmi={}\ntry:\n    for l in open('/proc/meminfo'):\n        k,v=l.split(':',1); mi[k]=int(v.strip().split()[0])\n    tot=mi.get('MemTotal',1); av=mi.get('MemAvailable',tot)\n    ru=round((tot-av)/1048576,1); rp=round((tot-av)/max(1,tot),2)\nexcept: ru=6.5; rp=0.45\nhn=socket.gethostname()[:14]\nt=time.localtime()\nprint(f'{bat}|{chg}|{volt}|{cap}|{hlth}|{hn}|{sg}|{sp}|{ru}|{rp}|{t.tm_hour:02d}|{t.tm_min:02d}')"]
        stdout: StdioCollector {
            onStreamFinished: {
                let parts = text.trim().split("|")
                if (parts.length >= 12) {
                    root.batPct = Math.max(0, Math.min(100, parseInt(parts[0]) || 0))
                    root.isCharging = parts[1] === "1"
                    root.batStatus = root.isCharging ? "CHARGING" : (root.batPct <= 20 ? "LOW BATTERY" : "STANDARD LEVEL")
                    root.batVolt = parts[2]
                    root.batCap = parts[3]
                    root.batHealth = parts[4]
                    root.devName = parts[5]
                    root.storUsedGb = parseFloat(parts[6]) || 0
                    root.storPct = parseFloat(parts[7]) || 0
                    root.ramUsedGb = parseFloat(parts[8]) || 0
                    root.ramPct = parseFloat(parts[9]) || 0
                    root.timeHH = parts[10]
                    root.timeMM = parts[11]
                }
            }
        }
    }

    Timer {
        interval: 15000
        running: !root.previewMode
        repeat: true
        triggeredOnStart: true
        onTriggered: m3Proc.running = true
    }

    // 1. Battery Progress (2x2)
    Item {
        visible: root.variant === "m3_bat_progress"
        anchors.fill: parent
        Rectangle { id: progMask; anchors.fill: parent; radius: 28; visible: false; layer.enabled: true }
        Item {
            anchors.fill: parent; layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: progMask }
            Rectangle { anchors.fill: parent; color: root.bgCard }
            Rectangle {
                x: 0; width: parent.width
                height: Math.round(parent.height * root.dispBat / 100)
                y: parent.height - height
                color: root.fillCol
            }
            Canvas {
                x: 16; y: 14; width: 32; height: 32
                property color col: root.fgPrimary
                property color icCol: root.bgCard
                onColChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0,0,width,height)
                    ctx.fillStyle = col; ctx.beginPath()
                    var cx=16, cy=16, pts=10
                    for (var i=0; i<pts*2; i++) {
                        var a = i * Math.PI / pts
                        var r = (i%2===0) ? 15 : 12.5
                        if (i===0) ctx.moveTo(cx+r*Math.cos(a), cy+r*Math.sin(a))
                        else ctx.lineTo(cx+r*Math.cos(a), cy+r*Math.sin(a))
                    }
                    ctx.closePath(); ctx.fill()
                    ctx.fillStyle = icCol
                    ctx.fillRect(12, 10, 8, 12)
                    ctx.fillStyle = col
                    ctx.fillRect(15, 19, 2, 1.5)
                }
            }
            Text {
                x: 16; y: 66; width: 148; wrapMode: Text.WordWrap
                text: root.previewMode ? "Your\nDevice Name" : root.devName
                color: root.dispBat > 55 ? root.onFill : root.fgPrimary
                font.family: "sans-serif"; font.pixelSize: 13; font.weight: Font.Medium; lineHeight: 1.15
            }
            Text {
                x: 16; y: 122
                text: root.dispBat + "%"
                color: root.dispBat > 25 ? root.onFill : root.fgPrimary
                font.family: "sans-serif"; font.pixelSize: 38; font.bold: true
            }
        }
    }

    // 2. Battery Ring (2x2)
    Rectangle {
        visible: root.variant === "m3_bat_ring"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Canvas {
            anchors.centerIn: parent; width: 136; height: 136
            property int pct: root.dispBat
            property color trk: root.trackCol
            property color acc: root.accCol
            onPctChanged: requestPaint(); onTrkChanged: requestPaint(); onAccChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0,0,width,height)
                ctx.lineCap = "round"; ctx.lineWidth = 14
                ctx.strokeStyle = trk; ctx.beginPath(); ctx.arc(68, 68, 54, 0, Math.PI*2); ctx.stroke()
                ctx.strokeStyle = acc; ctx.beginPath()
                ctx.arc(68, 68, 54, -Math.PI/2, -Math.PI/2 + (Math.PI*2)*(pct/100))
                ctx.stroke()
            }
        }
        Column {
            anchors.centerIn: parent; spacing: 2
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.isCharging ? "Charging" : "Battery"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
        }
    }

    // 3. Battery Bar (2x2)
    Rectangle {
        visible: root.variant === "m3_bat_bar"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Rectangle {
            x: 18; y: 20; width: 144; height: 42; radius: 14; color: root.trackCol
            Rectangle {
                x: 0; y: 0; height: parent.height; radius: 14
                width: Math.max(24, Math.round(parent.width * root.dispBat / 100))
                color: root.fillCol
            }
        }
        Text { x: 18; y: 108; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
        Text { x: 18; y: 142; text: root.batStatus; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
    }

    // 4. Battery Info (2x2)
    Rectangle {
        visible: root.variant === "m3_bat_info"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Text { x: 16; y: 18; text: "Battery Info"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
        Column {
            x: 16; y: 50; spacing: 6
            Text { text: "Level " + root.dispBat + "%"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
            Text { text: "Capacity : " + root.batCap; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
            Text { text: "Voltage : " + root.batVolt; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
            Text { text: "Health : " + root.batHealth; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
            Text { text: root.previewMode ? "Your Device Name" : root.devName; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
        }
    }

    // 5. Device Info (2x2)
    Rectangle {
        visible: root.variant === "m3_dev_info"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Column {
            x: 14; y: 16; width: 152; spacing: 9
            Repeater {
                model: [
                    { lbl: "Battery", val: root.dispDevBat + "%", pct: root.dispDevBat / 100 },
                    { lbl: "Audio", val: root.dispBt + "%", pct: root.dispBt / 100 },
                    { lbl: "Storage", val: root.dispStor.toFixed(1) + " GB", pct: root.previewMode ? 0.65 : root.storPct },
                    { lbl: "Ram", val: root.dispRam.toFixed(1) + " GB", pct: root.previewMode ? 0.45 : root.ramPct }
                ]
                delegate: Rectangle {
                    width: 152; height: 30; radius: 15; color: root.trackCol
                    Rectangle {
                        x: 0; y: 0; height: 30; radius: 15
                        width: Math.max(30, Math.round(152 * Math.min(1, Math.max(0.15, modelData.pct))))
                        color: root.fillCol
                    }
                    Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData.lbl; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                    Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData.val; color: modelData.pct > 0.76 ? root.onFill : root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                }
            }
        }
    }

    // 6. Battery Icons (2x2)
    Rectangle {
        visible: root.variant === "m3_bat_icons"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Text { x: 14; y: 122; text: "BATTERY"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
        Text { x: 14; y: 136; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
        Canvas {
            x: 84; y: 14; width: 82; height: 152
            property int pct: root.dispBat
            property color acc: root.accCol
            property color fCol: root.fillCol
            property color tCol: root.trackCol
            property color fg: root.fgPrimary
            onPctChanged: requestPaint(); onAccChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0,0,width,height)
                var active = Math.round(pct / 25)
                // Row 1 (top): 2 semicircles / triangles
                ctx.fillStyle = active >= 4 ? fCol : tCol
                ctx.beginPath(); ctx.arc(20, 18, 16, Math.PI/2, Math.PI*1.5); ctx.fill()
                ctx.beginPath(); ctx.moveTo(42, 4); ctx.lineTo(74, 4); ctx.lineTo(74, 34); ctx.closePath(); ctx.fill()
                // Row 2: Accent capsule
                ctx.fillStyle = active >= 3 ? acc : tCol
                ctx.beginPath(); ctx.roundedRect(6, 40, 68, 30, 15, 15); ctx.fill()
                // Row 3: circle + diamond
                ctx.fillStyle = active >= 2 ? fCol : tCol
                ctx.beginPath(); ctx.arc(22, 92, 16, 0, Math.PI*2); ctx.fill()
                ctx.fillStyle = active >= 2 ? fg : tCol
                ctx.save(); ctx.translate(58, 92); ctx.rotate(Math.PI/4)
                ctx.beginPath(); ctx.roundedRect(-12, -12, 24, 24, 6, 6); ctx.fill(); ctx.restore()
                // Row 4: circle + rounded square
                ctx.fillStyle = active >= 1 ? fCol : tCol
                ctx.beginPath(); ctx.arc(22, 128, 16, 0, Math.PI*2); ctx.fill()
                ctx.beginPath(); ctx.roundedRect(42, 112, 32, 32, 10, 10); ctx.fill()
            }
        }
    }

    // 7. Battery Bolt Mini (1x1)
    Rectangle {
        visible: root.variant === "m3_bat_bolt_mini"
        anchors.fill: parent; radius: 26; color: root.bgCard
        Canvas {
            anchors.centerIn: parent; width: 64; height: 64
            property int pct: root.dispBat
            property color tCol: root.trackCol
            property color fCol: root.fillCol
            property color bCol: root.fgPrimary
            onPctChanged: requestPaint(); onFColChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0,0,width,height)
                ctx.fillStyle = tCol; ctx.beginPath(); ctx.arc(32, 32, 28, 0, Math.PI*2); ctx.fill()
                ctx.fillStyle = fCol; ctx.beginPath(); ctx.moveTo(32, 32)
                ctx.arc(32, 32, 28, -Math.PI/2, -Math.PI/2 + Math.PI*2*(pct/100))
                ctx.closePath(); ctx.fill()
                ctx.fillStyle = bCol; ctx.beginPath()
                ctx.moveTo(35, 18); ctx.lineTo(24, 34); ctx.lineTo(31, 34)
                ctx.lineTo(29, 46); ctx.lineTo(40, 30); ctx.lineTo(33, 30)
                ctx.closePath(); ctx.fill()
            }
        }
    }

    // 8. Battery Phone Mini (1x1)
    Rectangle {
        visible: root.variant === "m3_bat_phone_mini"
        anchors.fill: parent; radius: 26; color: root.bgCard
        Canvas {
            anchors.centerIn: parent; width: 72; height: 72
            property color col: root.pillBg
            property color fg: root.fgPrimary
            onColChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0,0,width,height)
                ctx.fillStyle = col; ctx.beginPath()
                var cx=36, cy=36, pts=12
                for (var i=0; i<pts*2; i++) {
                    var a = i * Math.PI / pts
                    var r = (i%2===0) ? 33 : 28.5
                    if (i===0) ctx.moveTo(cx+r*Math.cos(a), cy+r*Math.sin(a))
                    else ctx.lineTo(cx+r*Math.cos(a), cy+r*Math.sin(a))
                }
                ctx.closePath(); ctx.fill()
                ctx.fillStyle = fg
                ctx.beginPath(); ctx.roundedRect(32, 18, 8, 13, 2, 2); ctx.fill()
            }
        }
        Text {
            x: 0; y: 42; width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: root.dispBat + "%"; color: root.fgPrimary
            font.family: "sans-serif"; font.pixelSize: 13; font.bold: true
        }
    }

    // 9. Battery Matrix (2x2) & 10. Battery Dots (2x2)
    Rectangle {
        visible: root.variant === "m3_bat_matrix" || root.variant === "m3_bat_dots"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Grid {
            anchors.centerIn: parent; columns: 10; rows: 10; spacing: 4
            Repeater {
                model: 100
                delegate: Rectangle {
                    readonly property int rowFromBottom: 9 - Math.floor(index / 10)
                    readonly property int colIdx: index % 10
                    readonly property int cellPct: rowFromBottom * 10 + colIdx + 1
                    width: 10; height: 10
                    radius: root.variant === "m3_bat_dots" ? 5 : 2
                    color: cellPct <= root.dispBat ? root.fgPrimary : root.trackCol
                }
            }
        }
    }

    // 11. Battery Data (2x2)
    Rectangle {
        visible: root.variant === "m3_bat_data_2x2"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Rectangle {
            x: 14; y: 26; width: 152; height: 48; radius: 24; color: root.pillBg
            Rectangle {
                x: 0; y: 0; height: 48; radius: 24
                width: Math.max(48, Math.round(114 * root.dispBat / 100))
                color: root.fillCol
                Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: root.dispBat + "%"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
            }
            Rectangle { x: 128; y: 15; width: 10; height: 18; radius: 2; color: "transparent"; border.color: root.fgMuted; border.width: 2 }
            Rectangle { x: 131; y: 12; width: 4; height: 3; color: root.fgMuted }
        }
        Rectangle {
            x: 14; y: 102; width: 152; height: 48; radius: 24; color: root.pillBg
            Canvas {
                x: 14; y: 15; width: 18; height: 18
                property color col: root.fgMuted
                onColChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0,0,18,18)
                    ctx.strokeStyle = col; ctx.lineWidth = 2.5; ctx.lineCap = "round"
                    ctx.beginPath(); ctx.arc(9, 9, 6, 0.3, Math.PI*1.8); ctx.stroke()
                }
            }
            Rectangle {
                x: 48; y: 12; width: 94; height: 24; radius: 12; color: root.fillCol
                Text { anchors.centerIn: parent; text: root.dispRam.toFixed(1) + " GB"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
            }
        }
    }

    // 12. Battery Clock (2x2)
    Rectangle {
        visible: root.variant === "m3_bat_clock_2x2"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Item {
            x: 20; y: 16; width: 64; height: 148
            Rectangle { id: clkMask; anchors.fill: parent; radius: 22; visible: false; layer.enabled: true }
            Item {
                anchors.fill: parent; layer.enabled: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: clkMask }
                Rectangle { anchors.fill: parent; color: root.trackCol }
                Column {
                    anchors.centerIn: parent; spacing: -2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.floor(root.dispBat / 10).toString(); color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: (root.dispBat % 10).toString(); color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                }
                Item {
                    id: clkFill2x2
                    x: 0; width: parent.width
                    height: Math.round(parent.height * root.dispBat / 100)
                    y: parent.height - height
                    clip: true
                    Rectangle { anchors.fill: parent; color: root.fillCol }
                    Column {
                        width: clkFill2x2.width; spacing: -2
                        y: (148 - height) / 2 - clkFill2x2.y
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.floor(root.dispBat / 10).toString(); color: root.onFill; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: (root.dispBat % 10).toString(); color: root.onFill; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "%"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                    }
                }
            }
        }
        Rectangle {
            x: 96; y: 16; width: 64; height: 148; radius: 22; color: root.pillBg
            Column {
                anchors.centerIn: parent; spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.previewMode ? "07" : root.timeHH; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.previewMode ? "30" : root.timeMM; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
            }
        }
    }

    // 13. Device Info Large (4x2)
    Rectangle {
        visible: root.variant === "m3_dev_info_large"
        anchors.fill: parent; radius: 32; color: root.bgCard
        Row {
            anchors.centerIn: parent; spacing: 18
            Repeater {
                model: [
                    { val: root.dispDevBat.toString(), pct: root.dispDevBat / 100, l1: "This", l2: "Device", kind: "pc" },
                    { val: root.dispBt.toString(), pct: root.dispBt / 100, l1: "Audio", l2: "Device", kind: "bt" },
                    { val: root.dispStor.toFixed(1), pct: root.previewMode ? 0.62 : root.storPct, l1: "GB", l2: "Storage", kind: "st" },
                    { val: root.dispRam.toFixed(1), pct: root.previewMode ? 0.45 : root.ramPct, l1: "GB", l2: "Memory", kind: "ram" }
                ]
                delegate: Column {
                    width: 68; spacing: 4
                    Item {
                        width: 68; height: 68
                        Canvas {
                            anchors.fill: parent
                            property real pct: modelData.pct
                            property color trk: root.trackCol
                            property color fg: root.fgPrimary
                            onPctChanged: requestPaint(); onFgChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d"); ctx.clearRect(0,0,68,68)
                                ctx.lineCap = "round"; ctx.lineWidth = 7
                                ctx.strokeStyle = trk; ctx.beginPath(); ctx.arc(34, 34, 25, Math.PI*0.78, Math.PI*2.22); ctx.stroke()
                                ctx.strokeStyle = fg; ctx.beginPath(); ctx.arc(34, 34, 25, Math.PI*0.78, Math.PI*0.78 + Math.PI*1.44*Math.min(1, pct)); ctx.stroke()
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: modelData.kind === "pc" ? "󰄜" : (modelData.kind === "bt" ? "󰋋" : (modelData.kind === "st" ? "󰋊" : "󰍛"))
                            color: root.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16
                        }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 50; text: modelData.val; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.l1 + "\n" + modelData.l2; horizontalAlignment: Text.AlignHCenter; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium; lineHeight: 1.1 }
                }
            }
        }
    }

    // 14. Battery Data (2x1)
    Rectangle {
        visible: root.variant === "m3_bat_data_2x1"
        anchors.fill: parent; radius: 26; color: root.bgCard
        Rectangle {
            x: 12; y: 19; width: 156; height: 48; radius: 24; color: root.pillBg
            Rectangle {
                x: 0; y: 0; height: 48; radius: 24
                width: Math.max(48, Math.round(118 * root.dispBat / 100))
                color: root.fillCol
                Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: root.dispBat + "%"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
            }
            Rectangle { x: 132; y: 15; width: 10; height: 18; radius: 2; color: "transparent"; border.color: root.fgMuted; border.width: 2 }
            Rectangle { x: 135; y: 12; width: 4; height: 3; color: root.fgMuted }
        }
    }

    // 15. Battery Clock (1x2)
    Item {
        visible: root.variant === "m3_bat_clock_1x2"
        anchors.fill: parent
        Rectangle { id: clk1x2Mask; anchors.fill: parent; radius: 28; visible: false; layer.enabled: true }
        Item {
            anchors.fill: parent; layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: clk1x2Mask }
            Rectangle { anchors.fill: parent; color: root.bgCard }
            Column {
                anchors.centerIn: parent; spacing: -2
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.floor(root.dispBat / 10).toString(); color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: (root.dispBat % 10).toString(); color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 26; font.bold: true }
            }
            Item {
                id: clkFill1x2
                x: 0; width: parent.width
                height: Math.round(parent.height * root.dispBat / 100)
                y: parent.height - height
                clip: true
                Rectangle { anchors.fill: parent; color: root.fillCol }
                Column {
                    width: clkFill1x2.width; spacing: -2
                    y: (180 - height) / 2 - clkFill1x2.y
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.floor(root.dispBat / 10).toString(); color: root.onFill; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: (root.dispBat % 10).toString(); color: root.onFill; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "%"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 26; font.bold: true }
                }
            }
        }
    }

    // 16. Battery Progress Bar (2x1)
    Item {
        visible: root.variant === "m3_bat_prog_bar_2x1"
        anchors.fill: parent
        Rectangle { id: pbarMask; anchors.fill: parent; radius: 26; visible: false; layer.enabled: true }
        Item {
            anchors.fill: parent; layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: pbarMask }
            Rectangle { anchors.fill: parent; color: root.bgCard }
            Text { anchors.centerIn: parent; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
            Item {
                x: 0; y: 0; height: parent.height; width: Math.round(parent.width * root.dispBat / 100); clip: true
                Rectangle { anchors.fill: parent; color: root.fillCol }
                Text { x: 0; width: 180; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; text: root.dispBat + "%"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
            }
        }
    }

    // 17. Battery Level Bar (2x1)
    Rectangle {
        visible: root.variant === "m3_bat_level_bar"
        anchors.fill: parent; radius: 26; color: root.bgCard
        Column {
            x: 16; anchors.verticalCenter: parent.verticalCenter; width: 148; spacing: 8
            Row {
                width: 148
                Text { width: 100; text: "Battery"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                Text { width: 48; horizontalAlignment: Text.AlignRight; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
            }
            Rectangle {
                width: 148; height: 18; radius: 9; color: root.trackCol
                Rectangle { x: 0; y: 0; height: 18; radius: 9; width: Math.max(18, Math.round(148 * root.dispBat / 100)); color: root.accCol }
            }
        }
    }

    // 18. Battery Earbuds / Companion (2x1)
    Rectangle {
        visible: root.variant === "m3_bat_earbuds"
        anchors.fill: parent; radius: 26; color: root.bgCard
        Row {
            anchors.centerIn: parent; spacing: 10
            Rectangle {
                width: 74; height: 58; radius: 20; color: root.pillBg
                Column {
                    anchors.centerIn: parent; spacing: 2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰄜"; color: root.accCol; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                }
            }
            Rectangle {
                width: 74; height: 58; radius: 20; color: root.pillBg
                Column {
                    anchors.centerIn: parent; spacing: 2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰋋"; color: root.fgMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dispBt + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                }
            }
        }
    }

    // 19. Battery Oval (2x1)
    Rectangle {
        visible: root.variant === "m3_bat_oval"
        anchors.fill: parent; radius: 43; color: root.bgCard
        Rectangle {
            x: 12; y: 12; width: 62; height: 62; radius: 31; color: root.accCol
            Text { anchors.centerIn: parent; text: root.isCharging ? "󰂄" : "󰁹"; color: root.onAcc; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 24 }
        }
        Column {
            x: 86; anchors.verticalCenter: parent.verticalCenter; spacing: 1
            Text { text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
            Text { text: root.isCharging ? "Charging" : "Battery"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
        }
    }

    // 20. Battery Oval 2 (2x1)
    Rectangle {
        visible: root.variant === "m3_bat_oval_2"
        anchors.fill: parent; radius: 43; color: root.bgCard
        Row {
            anchors.centerIn: parent; spacing: 14
            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dispBat + "%"; color: root.accCol; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "BAT"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
            }
            Rectangle { width: 1; height: 34; anchors.verticalCenter: parent.verticalCenter; color: root.trackCol }
            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dispRam.toFixed(1) + "G"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "RAM"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
            }
        }
    }
}
