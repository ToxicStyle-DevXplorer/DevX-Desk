pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../../theme"

Item {
    id: root
    property string variant: "m3_bat_progress"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false
    property var sysStats: null
    property var devices: []

    readonly property bool is1x1: variant === "m3_bat_bolt_mini" || variant === "m3_bat_phone_mini"
    readonly property bool is1x2: variant === "m3_bat_clock_1x2"
    readonly property bool is2x1: variant === "m3_bat_data_2x1" || variant === "m3_bat_prog_bar_2x1" || variant === "m3_bat_level_bar" || variant === "m3_bat_earbuds" || variant === "m3_bat_oval" || variant === "m3_bat_oval_2"
    readonly property bool is4x2: variant === "m3_dev_info_large"

    implicitWidth: is1x1 || is1x2 ? 86 : (is4x2 ? 372 : 180)
    implicitHeight: is1x1 || is2x1 ? 86 : 180
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }

    readonly property color sysCard: Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.uiText.r, Theme.uiText.g, Theme.uiText.b, 1.0)
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw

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

    readonly property string helperPath: Quickshell.env("HOME") + "/.config/quickshell/scripts/widgets_helper"

    property int _batPct: 75
    property bool _isCharging: false
    property string _batCap: "4700 mAh"
    property string _batVolt: "3.862 V"
    property string _batHealth: "Good"
    property string _devName: "DevX-Desk"
    property real _storUsedGb: 90.1
    property real _storPct: 0.62
    property real _ramUsedGb: 6.5
    property real _ramPct: 0.45
    property int _btPct: 34
    property string timeHH: "07"
    property string timeMM: "30"

    readonly property int batPct: (sysStats && sysStats.batPct !== undefined) ? Math.max(0, Math.min(100, sysStats.batPct)) : _batPct
    readonly property bool isCharging: (sysStats && sysStats.isCharging !== undefined) ? !!sysStats.isCharging : _isCharging
    readonly property string batStatus: isCharging ? "CHARGING" : (batPct <= 20 ? "LOW BATTERY" : "STANDARD LEVEL")
    readonly property string batCap: (sysStats && sysStats.batCap) ? sysStats.batCap : _batCap
    readonly property string batVolt: (sysStats && sysStats.batVolt) ? sysStats.batVolt : _batVolt
    readonly property string batHealth: (sysStats && sysStats.batHealth) ? sysStats.batHealth : _batHealth
    readonly property string devName: (sysStats && sysStats.devName) ? sysStats.devName : _devName
    readonly property real storUsedGb: (sysStats && sysStats.diskUsed !== undefined) ? Number(sysStats.diskUsed) : _storUsedGb
    readonly property real storPct: (sysStats && sysStats.diskPct !== undefined) ? (Number(sysStats.diskPct) / 100.0) : _storPct
    readonly property real ramUsedGb: (sysStats && sysStats.memUsed !== undefined) ? Number(sysStats.memUsed) : _ramUsedGb
    readonly property real ramPct: (sysStats && sysStats.memPct !== undefined) ? (Number(sysStats.memPct) / 100.0) : _ramPct
    readonly property int btPct: {
        if (devices && devices.length > 0) {
            for (var i = 0; i < devices.length; i++) {
                var dv = devices[i]
                if (dv && dv.type !== "laptop" && dv.battery !== undefined) return Math.max(0, Math.min(100, Math.round(dv.battery)))
            }
        }
        return _btPct
    }

    readonly property int dispBat: previewMode ? 75 : batPct
    readonly property int dispDevBat: previewMode ? 62 : batPct
    readonly property int dispBt: previewMode ? 34 : btPct
    readonly property real dispStor: previewMode ? 90.1 : storUsedGb
    readonly property real dispRam: previewMode ? 6.5 : ramUsedGb

    function updateClock() {
        var d = new Date()
        var hh = d.getHours()
        var mm = d.getMinutes()
        timeHH = hh < 10 ? ("0" + hh) : String(hh)
        timeMM = mm < 10 ? ("0" + mm) : String(mm)
    }

    Process {
        id: fallbackProc
        command: [root.helperPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse((this.text || "").trim())
                    var s = o.sys || {}
                    if (s.batPct !== undefined) root._batPct = Math.max(0, Math.min(100, s.batPct))
                    if (s.isCharging !== undefined) root._isCharging = !!s.isCharging
                    if (s.batVolt) root._batVolt = s.batVolt
                    if (s.batCap) root._batCap = s.batCap
                    if (s.batHealth) root._batHealth = s.batHealth
                    if (s.devName) root._devName = s.devName
                    if (s.diskUsed !== undefined) root._storUsedGb = Number(s.diskUsed)
                    if (s.diskPct !== undefined) root._storPct = Number(s.diskPct) / 100.0
                    if (s.memUsed !== undefined) root._ramUsedGb = Number(s.memUsed)
                    if (s.memPct !== undefined) root._ramPct = Number(s.memPct) / 100.0
                    if (o.devices && o.devices.length > 0) {
                        for (var i = 0; i < o.devices.length; i++) {
                            var dv = o.devices[i]
                            if (dv && dv.type !== "laptop" && dv.battery !== undefined) {
                                root._btPct = Math.max(0, Math.min(100, Math.round(dv.battery)))
                                break
                            }
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 15000
        running: !root.previewMode && root.sysStats === null
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!fallbackProc.running) fallbackProc.running = true
    }

    Timer {
        interval: 15000
        running: !root.previewMode && root.variant === "m3_bat_clock_2x2"
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateClock()
    }

    Loader {
        anchors.fill: parent
        sourceComponent: {
            switch (root.variant) {
            case "m3_bat_progress": return compProgress
            case "m3_bat_ring": return compRing
            case "m3_bat_bar": return compBar
            case "m3_bat_info": return compInfo
            case "m3_dev_info": return compDevInfo
            case "m3_bat_icons": return compIcons
            case "m3_bat_bolt_mini": return compBoltMini
            case "m3_bat_phone_mini": return compPhoneMini
            case "m3_bat_matrix":
            case "m3_bat_dots": return compMatrix
            case "m3_bat_data_2x2": return compData2x2
            case "m3_bat_clock_2x2": return compClock2x2
            case "m3_dev_info_large": return compDevInfoLarge
            case "m3_bat_data_2x1": return compData2x1
            case "m3_bat_clock_1x2": return compClock1x2
            case "m3_bat_prog_bar_2x1": return compProgBar2x1
            case "m3_bat_level_bar": return compLevelBar
            case "m3_bat_earbuds": return compEarbuds
            case "m3_bat_oval": return compOval
            case "m3_bat_oval_2": return compOval2
            default: return compProgress
            }
        }
    }

    // 1. Battery Progress (2x2)
    Component {
        id: compProgress
        Item {
            Rectangle { id: progMask; anchors.fill: parent; radius: 28; visible: false; layer.enabled: true }
            Item {
                anchors.fill: parent; layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: progMask.layer.enabled
                    maskSource: progMask.layer.enabled ? progMask : null
                }
                Rectangle { anchors.fill: parent; color: root.bgCard }
                Rectangle {
                    x: 0; width: parent.width
                    height: Math.round(parent.height * root.dispBat / 100)
                    y: parent.height - height
                    color: root.fillCol
                }
                Canvas {
                    x: 16; y: 14; width: 32; height: 32
                    renderStrategy: Canvas.Cooperative
                    layer.enabled: true
                    property color col: root.fgPrimary
                    property color icCol: root.bgCard
                    onColChanged: requestPaint()
                    onIcColChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                        ctx.fillStyle = col; ctx.beginPath()
                        var cx = 16, cy = 16, pts = 10
                        for (var i = 0; i < pts * 2; i++) {
                            var a = i * Math.PI / pts
                            var r = (i % 2 === 0) ? 15 : 12.5
                            if (i === 0) ctx.moveTo(cx + r * Math.cos(a), cy + r * Math.sin(a))
                            else ctx.lineTo(cx + r * Math.cos(a), cy + r * Math.sin(a))
                        }
                        ctx.closePath(); ctx.fill()
                        ctx.fillStyle = icCol
                        ctx.fillRect(12, 10, 8, 12)
                        ctx.fillStyle = col
                        ctx.fillRect(15, 19, 2, 1.5)
                    }
                }
                Text {
                    x: 16; y: 66; width: 148; wrapMode: Text.WordWrap; textFormat: Text.PlainText
                    text: root.previewMode ? "Your\nDevice Name" : root.devName
                    color: root.dispBat > 55 ? root.onFill : root.fgPrimary
                    font.family: "sans-serif"; font.pixelSize: 13; font.weight: Font.Medium; lineHeight: 1.15
                }
                Text {
                    x: 16; y: 122; textFormat: Text.PlainText
                    text: root.dispBat + "%"
                    color: root.dispBat > 25 ? root.onFill : root.fgPrimary
                    font.family: "sans-serif"; font.pixelSize: 38; font.bold: true
                }
            }
        }
    }

    // 2. Battery Ring (2x2)
    Component {
        id: compRing
        Rectangle {
            radius: 28; color: root.bgCard
            Canvas {
                anchors.centerIn: parent; width: 136; height: 136
                renderStrategy: Canvas.Cooperative
                property int pct: root.dispBat
                property color trk: root.trackCol
                property color acc: root.accCol
                onPctChanged: requestPaint(); onTrkChanged: requestPaint(); onAccChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    ctx.lineCap = "round"; ctx.lineWidth = 14
                    ctx.strokeStyle = trk; ctx.beginPath(); ctx.arc(68, 68, 54, 0, Math.PI * 2); ctx.stroke()
                    ctx.strokeStyle = acc; ctx.beginPath()
                    ctx.arc(68, 68, 54, -Math.PI / 2, -Math.PI / 2 + (Math.PI * 2) * (pct / 100))
                    ctx.stroke()
                }
            }
            Column {
                anchors.centerIn: parent; spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.isCharging ? "Charging" : "Battery"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
            }
        }
    }

    // 3. Battery Bar (2x2)
    Component {
        id: compBar
        Rectangle {
            radius: 28; color: root.bgCard
            Rectangle {
                x: 18; y: 20; width: 144; height: 42; radius: 14; color: root.trackCol
                Rectangle {
                    x: 0; y: 0; height: parent.height; radius: 14
                    width: Math.max(24, Math.round(parent.width * root.dispBat / 100))
                    color: root.fillCol
                }
            }
            Text { x: 18; y: 108; textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
            Text { x: 18; y: 142; textFormat: Text.PlainText; text: root.batStatus; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
        }
    }

    // 4. Battery Info (2x2)
    Component {
        id: compInfo
        Rectangle {
            radius: 28; color: root.bgCard
            Text { x: 16; y: 18; textFormat: Text.PlainText; text: "Battery Info"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
            Column {
                x: 16; y: 50; spacing: 6
                Text { textFormat: Text.PlainText; text: "Level " + root.dispBat + "%"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
                Text { textFormat: Text.PlainText; text: "Capacity : " + root.batCap; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
                Text { textFormat: Text.PlainText; text: "Voltage : " + root.batVolt; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
                Text { textFormat: Text.PlainText; text: "Health : " + root.batHealth; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
                Text { textFormat: Text.PlainText; text: root.previewMode ? "Your Device Name" : root.devName; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
            }
        }
    }

    // 5. Device Info (2x2)
    Component {
        id: compDevInfo
        Rectangle {
            radius: 28; color: root.bgCard
            Column {
                x: 14; y: 16; width: 152; spacing: 9
                Repeater {
                    model: 4
                    delegate: Rectangle {
                        required property int index
                        readonly property string lbl: index === 0 ? "Battery" : (index === 1 ? "Audio" : (index === 2 ? "Storage" : "Ram"))
                        readonly property string val: index === 0 ? (root.dispDevBat + "%") : (index === 1 ? (root.dispBt + "%") : (index === 2 ? (root.dispStor.toFixed(1) + " GB") : (root.dispRam.toFixed(1) + " GB")))
                        readonly property real pct: index === 0 ? (root.dispDevBat / 100.0) : (index === 1 ? (root.dispBt / 100.0) : (index === 2 ? (root.previewMode ? 0.65 : root.storPct) : (root.previewMode ? 0.45 : root.ramPct)))
                        width: 152; height: 30; radius: 15; color: root.trackCol
                        Rectangle {
                            x: 0; y: 0; height: 30; radius: 15
                            width: Math.max(30, Math.round(152 * Math.min(1, Math.max(0.15, parent.pct))))
                            color: root.fillCol
                        }
                        Text { x: 10; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: parent.lbl; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                        Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: parent.val; color: parent.pct > 0.76 ? root.onFill : root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                    }
                }
            }
        }
    }

    // 6. Battery Icons (2x2)
    Component {
        id: compIcons
        Rectangle {
            radius: 28; color: root.bgCard
            Text { x: 14; y: 122; textFormat: Text.PlainText; text: "BATTERY"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
            Text { x: 14; y: 136; textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
            Canvas {
                x: 84; y: 14; width: 82; height: 152
                renderStrategy: Canvas.Cooperative
                property int pct: root.dispBat
                property color acc: root.accCol
                property color fCol: root.fillCol
                property color tCol: root.trackCol
                property color fg: root.fgPrimary
                onPctChanged: requestPaint(); onAccChanged: requestPaint(); onFColChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    var active = Math.round(pct / 25)
                    ctx.fillStyle = active >= 4 ? fCol : tCol
                    ctx.beginPath(); ctx.arc(20, 18, 16, Math.PI / 2, Math.PI * 1.5); ctx.fill()
                    ctx.beginPath(); ctx.moveTo(42, 4); ctx.lineTo(74, 4); ctx.lineTo(74, 34); ctx.closePath(); ctx.fill()
                    ctx.fillStyle = active >= 3 ? acc : tCol
                    ctx.beginPath(); ctx.roundedRect(6, 40, 68, 30, 15, 15); ctx.fill()
                    ctx.fillStyle = active >= 2 ? fCol : tCol
                    ctx.beginPath(); ctx.arc(22, 92, 16, 0, Math.PI * 2); ctx.fill()
                    ctx.fillStyle = active >= 2 ? fg : tCol
                    ctx.save(); ctx.translate(58, 92); ctx.rotate(Math.PI / 4)
                    ctx.beginPath(); ctx.roundedRect(-12, -12, 24, 24, 6, 6); ctx.fill(); ctx.restore()
                    ctx.fillStyle = active >= 1 ? fCol : tCol
                    ctx.beginPath(); ctx.arc(22, 128, 16, 0, Math.PI * 2); ctx.fill()
                    ctx.beginPath(); ctx.roundedRect(42, 112, 32, 32, 10, 10); ctx.fill()
                }
            }
        }
    }

    // 7. Battery Bolt Mini (1x1)
    Component {
        id: compBoltMini
        Rectangle {
            radius: 26; color: root.bgCard
            Canvas {
                anchors.centerIn: parent; width: 64; height: 64
                renderStrategy: Canvas.Cooperative
                property int pct: root.dispBat
                property color tCol: root.trackCol
                property color fCol: root.fillCol
                property color bCol: root.fgPrimary
                onPctChanged: requestPaint(); onFColChanged: requestPaint(); onBColChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    ctx.fillStyle = tCol; ctx.beginPath(); ctx.arc(32, 32, 28, 0, Math.PI * 2); ctx.fill()
                    ctx.fillStyle = fCol; ctx.beginPath(); ctx.moveTo(32, 32)
                    ctx.arc(32, 32, 28, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * (pct / 100))
                    ctx.closePath(); ctx.fill()
                    ctx.fillStyle = bCol; ctx.beginPath()
                    ctx.moveTo(35, 18); ctx.lineTo(24, 34); ctx.lineTo(31, 34)
                    ctx.lineTo(29, 46); ctx.lineTo(40, 30); ctx.lineTo(33, 30)
                    ctx.closePath(); ctx.fill()
                }
            }
        }
    }

    // 8. Battery Phone Mini (1x1)
    Component {
        id: compPhoneMini
        Rectangle {
            radius: 26; color: root.bgCard
            Canvas {
                anchors.centerIn: parent; width: 72; height: 72
                renderStrategy: Canvas.Cooperative
                layer.enabled: true
                property color col: root.pillBg
                property color fg: root.fgPrimary
                onColChanged: requestPaint(); onFgChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    ctx.fillStyle = col; ctx.beginPath()
                    var cx = 36, cy = 36, pts = 12
                    for (var i = 0; i < pts * 2; i++) {
                        var a = i * Math.PI / pts
                        var r = (i % 2 === 0) ? 33 : 28.5
                        if (i === 0) ctx.moveTo(cx + r * Math.cos(a), cy + r * Math.sin(a))
                        else ctx.lineTo(cx + r * Math.cos(a), cy + r * Math.sin(a))
                    }
                    ctx.closePath(); ctx.fill()
                    ctx.fillStyle = fg
                    ctx.beginPath(); ctx.roundedRect(32, 18, 8, 13, 2, 2); ctx.fill()
                }
            }
            Text {
                x: 0; y: 42; width: parent.width; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText
                text: root.dispBat + "%"; color: root.fgPrimary
                font.family: "sans-serif"; font.pixelSize: 13; font.bold: true
            }
        }
    }

    // 9. Battery Matrix (2x2) & 10. Battery Dots (2x2) — single Canvas instead of 100 Rectangles
    Component {
        id: compMatrix
        Rectangle {
            radius: 28; color: root.bgCard
            Canvas {
                anchors.centerIn: parent; width: 136; height: 136
                renderStrategy: Canvas.Cooperative
                property int pct: root.dispBat
                property bool dots: root.variant === "m3_bat_dots"
                property color fg: root.fgPrimary
                property color trk: root.trackCol
                onPctChanged: requestPaint(); onDotsChanged: requestPaint(); onFgChanged: requestPaint(); onTrkChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    var cell = 10, gap = 4, step = cell + gap, rad = dots ? 5 : 2
                    for (var r = 0; r < 10; r++) {
                        var rowFromBottom = 9 - r
                        for (var c = 0; c < 10; c++) {
                            var cellPct = rowFromBottom * 10 + c + 1
                            ctx.fillStyle = cellPct <= pct ? fg : trk
                            var x = c * step, y = r * step
                            if (dots) {
                                ctx.beginPath(); ctx.arc(x + 5, y + 5, 5, 0, Math.PI * 2); ctx.fill()
                            } else {
                                ctx.beginPath(); ctx.roundedRect(x, y, cell, cell, rad, rad); ctx.fill()
                            }
                        }
                    }
                }
            }
        }
    }

    // 11. Battery Data (2x2)
    Component {
        id: compData2x2
        Rectangle {
            radius: 28; color: root.bgCard
            Rectangle {
                x: 14; y: 26; width: 152; height: 48; radius: 24; color: root.pillBg
                Rectangle {
                    x: 0; y: 0; height: 48; radius: 24
                    width: Math.max(48, Math.round(114 * root.dispBat / 100))
                    color: root.fillCol
                    Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                }
                Rectangle { x: 128; y: 15; width: 10; height: 18; radius: 2; color: "transparent"; border.color: root.fgMuted; border.width: 2 }
                Rectangle { x: 131; y: 12; width: 4; height: 3; color: root.fgMuted }
            }
            Rectangle {
                x: 14; y: 102; width: 152; height: 48; radius: 24; color: root.pillBg
                Canvas {
                    x: 14; y: 15; width: 18; height: 18
                    renderStrategy: Canvas.Cooperative
                    layer.enabled: true
                    property color col: root.fgMuted
                    onColChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.clearRect(0, 0, 18, 18)
                        ctx.strokeStyle = col; ctx.lineWidth = 2.5; ctx.lineCap = "round"
                        ctx.beginPath(); ctx.arc(9, 9, 6, 0.3, Math.PI * 1.8); ctx.stroke()
                    }
                }
                Rectangle {
                    x: 48; y: 12; width: 94; height: 24; radius: 12; color: root.fillCol
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.dispRam.toFixed(1) + " GB"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                }
            }
        }
    }

    // 12. Battery Clock (2x2)
    Component {
        id: compClock2x2
        Rectangle {
            radius: 28; color: root.bgCard
            Item {
                x: 20; y: 16; width: 64; height: 148
                Rectangle { id: clkMask; anchors.fill: parent; radius: 22; visible: false; layer.enabled: true }
                Item {
                    anchors.fill: parent; layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: clkMask.layer.enabled
                        maskSource: clkMask.layer.enabled ? clkMask : null
                    }
                    Rectangle { anchors.fill: parent; color: root.trackCol }
                    Column {
                        anchors.centerIn: parent; spacing: -2
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: Math.floor(root.dispBat / 10).toString(); color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: (root.dispBat % 10).toString(); color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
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
                            Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: Math.floor(root.dispBat / 10).toString(); color: root.onFill; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: (root.dispBat % 10).toString(); color: root.onFill; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "%"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                        }
                    }
                }
            }
            Rectangle {
                x: 96; y: 16; width: 64; height: 148; radius: 22; color: root.pillBg
                Column {
                    anchors.centerIn: parent; spacing: 2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.previewMode ? "07" : root.timeHH; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.previewMode ? "30" : root.timeMM; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                }
            }
        }
    }

    // 13. Device Info Large (4x2)
    Component {
        id: compDevInfoLarge
        Rectangle {
            radius: 32; color: root.bgCard
            Row {
                anchors.centerIn: parent; spacing: 18
                Repeater {
                    model: 4
                    delegate: Column {
                        id: devLgDel
                        required property int index
                        readonly property string val: index === 0 ? root.dispDevBat.toString() : (index === 1 ? root.dispBt.toString() : (index === 2 ? root.dispStor.toFixed(1) : root.dispRam.toFixed(1)))
                        readonly property real pct: index === 0 ? (root.dispDevBat / 100.0) : (index === 1 ? (root.dispBt / 100.0) : (index === 2 ? (root.previewMode ? 0.62 : root.storPct) : (root.previewMode ? 0.45 : root.ramPct)))
                        readonly property string l1: index === 0 ? "This" : (index === 1 ? "Audio" : "GB")
                        readonly property string l2: index === 0 ? "Device" : (index === 1 ? "Device" : (index === 2 ? "Storage" : "Memory"))
                        readonly property string glyph: index === 0 ? "󰄜" : (index === 1 ? "󰋋" : (index === 2 ? "󰋊" : "󰍛"))
                        width: 68; spacing: 4
                        Item {
                            width: 68; height: 68
                            Canvas {
                                anchors.fill: parent
                                renderStrategy: Canvas.Cooperative
                                property real pct: devLgDel.pct
                                property color trk: root.trackCol
                                property color fg: root.fgPrimary
                                onPctChanged: requestPaint(); onFgChanged: requestPaint(); onTrkChanged: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d"); ctx.clearRect(0, 0, 68, 68)
                                    ctx.lineCap = "round"; ctx.lineWidth = 7
                                    ctx.strokeStyle = trk; ctx.beginPath(); ctx.arc(34, 34, 25, Math.PI * 0.78, Math.PI * 2.22); ctx.stroke()
                                    ctx.strokeStyle = fg; ctx.beginPath(); ctx.arc(34, 34, 25, Math.PI * 0.78, Math.PI * 0.78 + Math.PI * 1.44 * Math.min(1, pct)); ctx.stroke()
                                }
                            }
                            Text {
                                anchors.centerIn: parent; textFormat: Text.PlainText
                                text: devLgDel.glyph
                                color: root.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16
                            }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; y: 50; textFormat: Text.PlainText; text: devLgDel.val; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                        }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: devLgDel.l1 + "\n" + devLgDel.l2; horizontalAlignment: Text.AlignHCenter; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium; lineHeight: 1.1 }
                    }
                }
            }
        }
    }

    // 14. Battery Data (2x1)
    Component {
        id: compData2x1
        Rectangle {
            radius: 26; color: root.bgCard
            Rectangle {
                x: 12; y: 19; width: 156; height: 48; radius: 24; color: root.pillBg
                Rectangle {
                    x: 0; y: 0; height: 48; radius: 24
                    width: Math.max(48, Math.round(118 * root.dispBat / 100))
                    color: root.fillCol
                    Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                }
                Rectangle { x: 132; y: 15; width: 10; height: 18; radius: 2; color: "transparent"; border.color: root.fgMuted; border.width: 2 }
                Rectangle { x: 135; y: 12; width: 4; height: 3; color: root.fgMuted }
            }
        }
    }

    // 15. Battery Clock (1x2)
    Component {
        id: compClock1x2
        Item {
            Rectangle { id: clk1x2Mask; anchors.fill: parent; radius: 28; visible: false; layer.enabled: true }
            Item {
                anchors.fill: parent; layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: clk1x2Mask.layer.enabled
                    maskSource: clk1x2Mask.layer.enabled ? clk1x2Mask : null
                }
                Rectangle { anchors.fill: parent; color: root.bgCard }
                Column {
                    anchors.centerIn: parent; spacing: -2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: Math.floor(root.dispBat / 10).toString(); color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: (root.dispBat % 10).toString(); color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 26; font.bold: true }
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
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: Math.floor(root.dispBat / 10).toString(); color: root.onFill; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: (root.dispBat % 10).toString(); color: root.onFill; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "%"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 26; font.bold: true }
                    }
                }
            }
        }
    }

    // 16. Battery Progress Bar (2x1)
    Component {
        id: compProgBar2x1
        Item {
            Rectangle { id: pbarMask; anchors.fill: parent; radius: 26; visible: false; layer.enabled: true }
            Item {
                anchors.fill: parent; layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: pbarMask.layer.enabled
                    maskSource: pbarMask.layer.enabled ? pbarMask : null
                }
                Rectangle { anchors.fill: parent; color: root.bgCard }
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                Item {
                    x: 0; y: 0; height: parent.height; width: Math.round(parent.width * root.dispBat / 100); clip: true
                    Rectangle { anchors.fill: parent; color: root.fillCol }
                    Text { x: 0; width: 180; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                }
            }
        }
    }

    // 17. Battery Level Bar (2x1)
    Component {
        id: compLevelBar
        Rectangle {
            radius: 26; color: root.bgCard
            Column {
                x: 16; anchors.verticalCenter: parent.verticalCenter; width: 148; spacing: 8
                Row {
                    width: 148
                    Text { width: 100; textFormat: Text.PlainText; text: "Battery"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                    Text { width: 48; horizontalAlignment: Text.AlignRight; textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                }
                Rectangle {
                    width: 148; height: 18; radius: 9; color: root.trackCol
                    Rectangle { x: 0; y: 0; height: 18; radius: 9; width: Math.max(18, Math.round(148 * root.dispBat / 100)); color: root.accCol }
                }
            }
        }
    }

    // 18. Battery Earbuds / Companion (2x1)
    Component {
        id: compEarbuds
        Rectangle {
            radius: 26; color: root.bgCard
            Row {
                anchors.centerIn: parent; spacing: 10
                Rectangle {
                    width: 74; height: 58; radius: 20; color: root.pillBg
                    Column {
                        anchors.centerIn: parent; spacing: 2
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "󰄜"; color: root.accCol; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                    }
                }
                Rectangle {
                    width: 74; height: 58; radius: 20; color: root.pillBg
                    Column {
                        anchors.centerIn: parent; spacing: 2
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "󰋋"; color: root.fgMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 16 }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.dispBt + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                    }
                }
            }
        }
    }

    // 19. Battery Oval (2x1)
    Component {
        id: compOval
        Rectangle {
            radius: 43; color: root.bgCard
            Rectangle {
                x: 12; y: 12; width: 62; height: 62; radius: 31; color: root.accCol
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.isCharging ? "󰂄" : "󰁹"; color: root.onAcc; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 24 }
            }
            Column {
                x: 86; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                Text { textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                Text { textFormat: Text.PlainText; text: root.isCharging ? "Charging" : "Battery"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
            }
        }
    }

    // 20. Battery Oval 2 (2x1)
    Component {
        id: compOval2
        Rectangle {
            radius: 43; color: root.bgCard
            Row {
                anchors.centerIn: parent; spacing: 14
                Column {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.dispBat + "%"; color: root.accCol; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "BAT"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                }
                Rectangle { width: 1; height: 34; anchors.verticalCenter: parent.verticalCenter; color: root.trackCol }
                Column {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.dispRam.toFixed(1) + "G"; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "RAM"; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                }
            }
        }
    }
}
