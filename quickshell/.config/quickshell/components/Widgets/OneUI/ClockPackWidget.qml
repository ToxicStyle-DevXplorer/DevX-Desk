pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: root
    property string sizeMode: "2x2"
    property string variant: "analog_day"
    property string widgetStyle: variant
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false
    property var nowDate: new Date()
    property var devices: []

    readonly property int batPct: {
        if (devices && devices.length > 0) {
            if (devices[0].percentage !== undefined) return devices[0].percentage
            if (devices[0].pct !== undefined) return devices[0].pct
        }
        return 64
    }

    readonly property string st: {
        var v = (widgetStyle || variant || "analog_day").toLowerCase()
        if (v.indexOf("big") !== -1) return "big_nums"
        if (v.indexOf("conc") !== -1 || v.indexOf("matrix") !== -1 || v.indexOf("bcd") !== -1) return "concentric"
        if (v === "hybrid_clock_oval" || v === "hybridoval") return "hybrid_oval"
        if (v === "analog_clock_with_day" || v === "with_day") return "analog_with_day"
        if (v === "hybrid_clock_large" || v === "hybridlarge") return "hybrid_large"
        return v
    }

    readonly property bool is2x1: sizeMode === "2x1" || st === "hybrid_oval"
    readonly property bool is4x2: sizeMode === "4x2" || st === "analog_with_day" || st === "hybrid_large" || st === "hybrid_bar"
    readonly property bool isCircle: st === "analog_dots"
    readonly property bool isPill: st === "hybrid_oval" || st === "hybrid_large"
    readonly property bool needsSeconds: st !== "analog_clean" && st !== "big_nums" && st !== "analog_with_day"

    implicitWidth: is4x2 ? (st === "analog_with_day" ? 344 : 372) : 180
    implicitHeight: is2x1 ? 86 : (st === "analog_with_day" ? 166 : 180)
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
    function contrastFor(c) { return isBright(c) ? "#111318" : "#ffffff" }

    readonly property color sysCard: Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.uiText.r, Theme.uiText.g, Theme.uiText.b, 1.0)
    readonly property color sysSub: Qt.rgba(Theme.uiTextDim.r, Theme.uiTextDim.g, Theme.uiTextDim.b, 1.0)
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)

    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw
    readonly property color _bgCardRaw: styleMode === "auto" ? sysCard : (useDark ? "#1c1f26" : "#f7f8fa")
    readonly property color bgCard: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgCardRaw.r, _bgCardRaw.g, _bgCardRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: styleMode === "auto" ? sysText : (useDark ? "#f4f6fa" : "#15171c")
    readonly property color fgSecondary: styleMode === "auto" ? sysSub : (useDark ? "#9ca3af" : "#64748b")
    readonly property color accent: styleMode === "auto" ? sysAcc : "#3b82f6"
    readonly property color fgOnAccent: contrastFor(accent)
    readonly property color redAccent: "#f43f5e"

    readonly property var wShort: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    readonly property var wFull: ["SUNDAY", "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY"]
    readonly property var mShort: ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    readonly property var mTitle: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    function pad2(n) { return n < 10 ? "0" + n : "" + n }
    readonly property string hh24: pad2(nowDate.getHours())
    readonly property string mm2: pad2(nowDate.getMinutes())
    readonly property string ss2: pad2(nowDate.getSeconds())

    Timer {
        interval: root.needsSeconds ? 1000 : 15000
        running: !root.previewMode
        repeat: true
        onTriggered: {
            root.nowDate = new Date()
            clockCanvas.requestPaint()
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.isCircle ? width / 2 : (root.isPill ? height / 2 : 26)
        color: root.bgCard
        border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08)
        border.width: 1

        Loader {
            anchors.fill: parent
            sourceComponent: {
                switch (root.st) {
                case "analog_day": return compAnalogDay
                case "analog_clean": return compAnalogClean
                case "big_nums": return compBigNums
                case "analog_dots": return compAnalogDots
                case "week_days": return compWeekDays
                case "analog_rays": return compAnalogRays
                case "concentric":
                case "matrix_bcd": return compMatrixBcd
                case "hybrid_oval": return compHybridOval
                case "analog_with_day": return compAnalogWithDay
                case "hybrid_large": return compHybridLarge
                case "hybrid_bar": return compHybridBar
                default: return null
                }
            }
        }

        Canvas {
            id: clockCanvas
            visible: root.st !== "concentric" && root.st !== "matrix_bcd"
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            property string repaintKey: root.st + root.fgPrimary + root.accent + (root.needsSeconds ? root.nowDate.getSeconds() : root.nowDate.getMinutes())
            onRepaintKeyChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                var s = root.st
                var now = root.nowDate
                var hr = now.getHours() % 12, mn = now.getMinutes(), sc = now.getSeconds()
                var aHr = (hr + mn / 60) * Math.PI / 6 - Math.PI / 2
                var aMn = (mn + sc / 60) * Math.PI / 30 - Math.PI / 2
                var aSc = sc * Math.PI / 30 - Math.PI / 2

                function drawHands(cx, cy, r, hrCol, mnCol, scCol, hrW, mnW) {
                    ctx.strokeStyle = hrCol; ctx.lineWidth = hrW; ctx.lineCap = "round"
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(aHr) * r * 0.54, cy + Math.sin(aHr) * r * 0.54); ctx.stroke()
                    ctx.strokeStyle = mnCol; ctx.lineWidth = mnW; ctx.lineCap = "round"
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(aMn) * r * 0.78, cy + Math.sin(aMn) * r * 0.78); ctx.stroke()
                    if (scCol) {
                        ctx.strokeStyle = scCol; ctx.lineWidth = 1.5; ctx.lineCap = "round"
                        ctx.beginPath(); ctx.moveTo(cx - Math.cos(aSc) * r * 0.16, cy - Math.sin(aSc) * r * 0.16); ctx.lineTo(cx + Math.cos(aSc) * r * 0.84, cy + Math.sin(aSc) * r * 0.84); ctx.stroke()
                    }
                    ctx.fillStyle = hrCol; ctx.beginPath(); ctx.arc(cx, cy, Math.max(3, hrW * 0.65), 0, Math.PI * 2); ctx.fill()
                    ctx.fillStyle = root.bgCard; ctx.beginPath(); ctx.arc(cx, cy, Math.max(1.5, hrW * 0.3), 0, Math.PI * 2); ctx.fill()
                }

                var i, ang, r1, cx, cy, r
                if (s === "analog_day") {
                    cx = width / 2; cy = height / 2; r = 76
                    for (i = 0; i < 12; i++) {
                        ang = i * Math.PI / 6 - Math.PI / 2
                        if (i % 3 === 0) {
                            ctx.strokeStyle = root.accent; ctx.lineWidth = 5.5; ctx.lineCap = "round"
                            ctx.beginPath(); ctx.moveTo(cx + Math.cos(ang) * r * 0.76, cy + Math.sin(ang) * r * 0.76); ctx.lineTo(cx + Math.cos(ang) * r * 0.92, cy + Math.sin(ang) * r * 0.92); ctx.stroke()
                        } else {
                            ctx.fillStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.35)
                            ctx.beginPath(); ctx.arc(cx + Math.cos(ang) * r * 0.86, cy + Math.sin(ang) * r * 0.86, 2.5, 0, Math.PI * 2); ctx.fill()
                        }
                    }
                    drawHands(cx, cy, r, root.accent, root.fgPrimary, root.fgSecondary, 6, 3.5)
                } else if (s === "analog_clean") {
                    cx = width / 2; cy = height / 2; r = 60
                    for (i = 0; i < 60; i++) {
                        ang = i * Math.PI / 30
                        ctx.strokeStyle = (i % 5 === 0) ? root.fgPrimary : Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.4)
                        ctx.lineWidth = (i % 5 === 0) ? 2 : 1
                        r1 = (i % 5 === 0) ? r * 0.82 : r * 0.88
                        ctx.beginPath(); ctx.moveTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1); ctx.lineTo(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r); ctx.stroke()
                    }
                    drawHands(cx, cy, r, root.accent, root.fgPrimary, null, 5, 3)
                } else if (s === "analog_dots") {
                    cx = width / 2; cy = height / 2; r = 80
                    ctx.strokeStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.25); ctx.lineWidth = 2.5
                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.stroke()
                    ctx.fillStyle = root.accent; ctx.beginPath(); ctx.arc(cx + Math.cos(aSc) * r, cy + Math.sin(aSc) * r, 5, 0, Math.PI * 2); ctx.fill()
                } else if (s === "week_days") {
                    cx = width / 2; cy = 48; r = 34
                    for (i = 0; i < 12; i++) {
                        ang = i * Math.PI / 6
                        ctx.fillStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.35)
                        ctx.beginPath(); ctx.arc(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r, 1.8, 0, Math.PI * 2); ctx.fill()
                    }
                    drawHands(cx, cy, r, root.accent, root.fgPrimary, root.accent, 4.5, 2.5)
                } else if (s === "analog_rays") {
                    cx = width / 2; cy = height / 2; r = 78
                    for (i = 0; i < 60; i++) {
                        ang = i * Math.PI / 30 - Math.PI / 2
                        ctx.strokeStyle = (i % 5 === 0) ? root.accent : Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.35)
                        ctx.lineWidth = (i % 5 === 0) ? 1.8 : 1
                        r1 = (i % 5 === 0) ? r * 0.72 : r * 0.84
                        ctx.beginPath(); ctx.moveTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1); ctx.lineTo(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r); ctx.stroke()
                    }
                    drawHands(cx, cy, r, root.fgPrimary, root.fgPrimary, root.accent, 5, 3)
                } else if (s === "big_nums") {
                    drawHands(width / 2, height / 2, 74, root.accent, root.fgPrimary, null, 7, 4)
                } else if (s === "hybrid_oval") {
                    cx = 43; cy = height / 2; r = 31
                    ctx.fillStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.12)
                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.fill()
                    for (i = 0; i < 60; i++) {
                        ang = i * Math.PI / 30
                        ctx.strokeStyle = (i % 5 === 0) ? root.fgPrimary : Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45)
                        ctx.lineWidth = (i % 5 === 0) ? 1.5 : 0.8
                        r1 = (i % 5 === 0) ? r * 0.78 : r * 0.86
                        ctx.beginPath(); ctx.moveTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1); ctx.lineTo(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r); ctx.stroke()
                    }
                    drawHands(cx, cy, r, root.fgPrimary, root.fgPrimary, root.redAccent, 3, 2)
                } else if (s === "analog_with_day") {
                    cx = 119; cy = height / 2; r = 54
                    for (i = 0; i < 60; i++) {
                        ang = i * Math.PI / 30
                        ctx.strokeStyle = (i % 5 === 0) ? root.fgPrimary : Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.4)
                        ctx.lineWidth = (i % 5 === 0) ? 2 : 1
                        r1 = (i % 5 === 0) ? r * 0.82 : r * 0.88
                        ctx.beginPath(); ctx.moveTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1); ctx.lineTo(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r); ctx.stroke()
                    }
                    drawHands(cx, cy, r, root.accent, root.fgPrimary, null, 5.5, 3.5)
                } else if (s === "hybrid_large") {
                    cx = width / 2; cy = height / 2; r = 72
                    ctx.fillStyle = root.fgPrimary
                    ctx.beginPath(); ctx.arc(cx, 14, 3.5, 0, Math.PI * 2); ctx.fill()
                    ctx.beginPath(); ctx.arc(cx, height - 14, 3.5, 0, Math.PI * 2); ctx.fill()
                    ctx.beginPath(); ctx.arc(14, cy, 3.5, 0, Math.PI * 2); ctx.fill()
                    ctx.beginPath(); ctx.arc(width - 14, cy, 3.5, 0, Math.PI * 2); ctx.fill()
                    drawHands(cx, cy, r, root.fgPrimary, root.fgPrimary, root.redAccent, 6, 3.5)
                } else if (s === "hybrid_bar") {
                    drawHands(width - 64, height / 2, 44, "#ffffff", "#ffffff", "#ffffff", 5, 3)
                }
            }
        }
    }

    Component {
        id: compAnalogDay
        Item {
            Text { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.32; textFormat: Text.PlainText; text: root.hh24 + ":" + root.mm2; color: root.fgPrimary; font.pixelSize: 11; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.63; textFormat: Text.PlainText; text: root.wShort[root.nowDate.getDay()] + " " + root.pad2(root.nowDate.getDate()); color: root.fgPrimary; font.pixelSize: 10; font.bold: true }
        }
    }

    Component {
        id: compAnalogClean
        Item {
            Text { anchors.top: parent.top; anchors.topMargin: 10; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "12"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 10; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "6"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            Text { anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: "9"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: "3"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
        }
    }

    Component {
        id: compBigNums
        Item {
            Text { anchors.top: parent.top; anchors.topMargin: 4; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "12"; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45); font.pixelSize: 42; font.weight: Font.Black }
            Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 4; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "6"; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45); font.pixelSize: 42; font.weight: Font.Black }
            Text { anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: "9"; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45); font.pixelSize: 42; font.weight: Font.Black }
            Text { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: "3"; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45); font.pixelSize: 42; font.weight: Font.Black }
        }
    }

    Component {
        id: compAnalogDots
        Item {
            Column {
                anchors.centerIn: parent; spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.pad2(root.nowDate.getDate()) + " " + root.mShort[root.nowDate.getMonth()]; color: root.fgPrimary; font.pixelSize: 9; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.hh24 + " " + root.mm2 + " " + root.ss2; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.25); font.pixelSize: 14; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.hh24 + " " + root.mm2 + " " + root.ss2; color: root.fgPrimary; font.pixelSize: 15; font.weight: Font.Black }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.hh24 + " " + root.mm2 + " " + root.ss2; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.25); font.pixelSize: 14; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.batPct + "%"; color: root.fgSecondary; font.pixelSize: 9; font.bold: true }
            }
        }
    }

    Component {
        id: compWeekDays
        Item {
            Text { x: 16; y: 36; textFormat: Text.PlainText; text: root.hh24 + ":" + root.mm2; color: root.fgSecondary; font.pixelSize: 11; font.bold: true }
            Text { anchors.right: parent.right; anchors.rightMargin: 16; y: 36; textFormat: Text.PlainText; text: root.mShort[root.nowDate.getMonth()]; color: root.fgSecondary; font.pixelSize: 11; font.bold: true }
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.margins: 8; height: 74; radius: 18; color: root.accent
                RowLayout {
                    anchors.fill: parent; anchors.margins: 6; spacing: 4
                    Repeater {
                        model: [-1, 0, 1]
                        delegate: Rectangle {
                            id: wdDel
                            required property int modelData
                            readonly property var dObj: new Date(root.nowDate.getTime() + modelData * 86400000)
                            readonly property bool isToday: modelData === 0
                            Layout.fillWidth: true; Layout.fillHeight: true; radius: 14
                            color: isToday ? root.bgCard : "transparent"
                            Column {
                                anchors.centerIn: parent; spacing: 1
                                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.wShort[wdDel.dObj.getDay()]; color: wdDel.isToday ? root.fgPrimary : root.fgOnAccent; font.pixelSize: 8; font.bold: true }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: String(wdDel.dObj.getDate()); color: wdDel.isToday ? root.fgPrimary : root.fgOnAccent; font.pixelSize: 14; font.weight: Font.Black }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: compAnalogRays
        Item {
            Column {
                anchors.centerIn: parent; spacing: 34
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.hh24 + ":" + root.mm2; color: root.accent; font.pixelSize: 10; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.wShort[root.nowDate.getDay()] + ", " + root.pad2(root.nowDate.getDate()) + " " + root.mShort[root.nowDate.getMonth()]; color: root.accent; font.pixelSize: 9; font.bold: true }
            }
        }
    }

    Component {
        id: compMatrixBcd
        Item {
            id: matrixBox
            readonly property var bcdDigits: [
                Math.floor(root.nowDate.getHours() / 10),
                root.nowDate.getHours() % 10,
                Math.floor(root.nowDate.getMinutes() / 10),
                root.nowDate.getMinutes() % 10,
                Math.floor(root.nowDate.getSeconds() / 10),
                root.nowDate.getSeconds() % 10
            ]
            Row {
                anchors.centerIn: parent
                spacing: 9
                Repeater {
                    model: 6
                    delegate: Column {
                        id: bcdCol
                        required property int index
                        readonly property int colIdx: index
                        readonly property int digitVal: matrixBox.bcdDigits[colIdx]
                        spacing: 9
                        Repeater {
                            model: 4
                            delegate: Rectangle {
                                required property int index
                                readonly property int bitMask: 1 << (3 - index)
                                readonly property bool bitOn: (bcdCol.digitVal & bitMask) !== 0
                                width: 15; height: 15; radius: 7.5
                                color: bitOn
                                       ? (bcdCol.colIdx >= 4 ? "#F43F5E" : (bcdCol.colIdx >= 2 ? root.accent : root.fgPrimary))
                                       : Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.16)
                                Behavior on color { enabled: !Theme.uiPerfMode && !Theme.uiReduceMotion; ColorAnimation { duration: 140 } }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: compHybridOval
        Item {
            Column {
                anchors.verticalCenter: parent.verticalCenter
                x: 88; spacing: 1
                Text { textFormat: Text.PlainText; text: root.wShort[root.nowDate.getDay()].charAt(0) + root.wShort[root.nowDate.getDay()].slice(1).toLowerCase(); color: root.fgPrimary; font.pixelSize: 14; font.weight: Font.Black }
                Text { textFormat: Text.PlainText; text: root.pad2(root.nowDate.getDate()) + " " + root.mTitle[root.nowDate.getMonth()]; color: root.redAccent; font.pixelSize: 12; font.bold: true }
            }
        }
    }

    Component {
        id: compAnalogWithDay
        Item {
            Item {
                width: 238; height: parent.height
                Text { anchors.top: parent.top; anchors.topMargin: 8; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "12"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 8; anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "6"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                Text { anchors.left: parent.left; anchors.leftMargin: 34; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: "9"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                Text { anchors.right: parent.right; anchors.rightMargin: 34; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: "3"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            }
            Canvas {
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: 106
                renderStrategy: Canvas.Cooperative
                property string cKey: root.accent + root.redAccent
                onCKeyChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.clearRect(0, 0, width, height)
                    ctx.save(); ctx.beginPath(); ctx.roundedRect(0, 0, width, height, 26, 26); ctx.clip()
                    ctx.fillStyle = root.accent; ctx.fillRect(0, 0, width, height / 2)
                    ctx.fillStyle = root.redAccent; ctx.fillRect(0, height / 2, width, height / 2)
                    ctx.restore()
                }
                ColumnLayout {
                    anchors.fill: parent; spacing: 0
                    Item { Layout.fillWidth: true; Layout.fillHeight: true; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.wShort[root.nowDate.getDay()]; color: root.fgOnAccent; font.pixelSize: 26; font.weight: Font.Black } }
                    Item { Layout.fillWidth: true; Layout.fillHeight: true; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.pad2(root.nowDate.getDate()); color: "#ffffff"; font.pixelSize: 26; font.weight: Font.Black } }
                }
            }
        }
    }

    Component {
        id: compHybridLarge
        Item {
            Rectangle {
                anchors.fill: parent; anchors.margins: 14; radius: height / 2
                color: "transparent"
                border.color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.35)
                border.width: 1.5
            }
            Text { anchors.verticalCenter: parent.verticalCenter; x: 46; textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()]; color: root.accent; font.pixelSize: 12; font.weight: Font.Black }
            Text { anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; anchors.rightMargin: 46; textFormat: Text.PlainText; text: root.mShort[root.nowDate.getMonth()] + " " + root.pad2(root.nowDate.getDate()); color: root.accent; font.pixelSize: 12; font.weight: Font.Black }
        }
    }

    Component {
        id: compHybridBar
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 10; anchors.topMargin: 10; anchors.bottomMargin: 10; spacing: 10
            Row {
                Layout.fillWidth: true; spacing: 6
                Text { id: hbTimeTxt; textFormat: Text.PlainText; text: root.hh24 + ":" + root.mm2; color: root.redAccent; font.pixelSize: 36; font.weight: Font.Black }
                Text { textFormat: Text.PlainText; text: root.wShort[root.nowDate.getDay()] + ", " + root.pad2(root.nowDate.getDate()) + " " + root.mShort[root.nowDate.getMonth()]; color: root.fgSecondary; font.pixelSize: 26; font.weight: Font.Black; anchors.baseline: hbTimeTxt.baseline }
            }
            Rectangle { Layout.preferredWidth: 108; Layout.fillHeight: true; radius: 24; color: root.redAccent }
        }
    }
}
