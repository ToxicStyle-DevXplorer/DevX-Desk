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
    property var nowDate: new Date()
    property var devices: []
    readonly property int batPct: (devices && devices.length > 0 && devices[0].pct !== undefined) ? devices[0].pct : 64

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

    implicitWidth: is4x2 ? (st === "analog_with_day" ? 344 : 372) : 180
    implicitHeight: is2x1 ? 86 : (st === "analog_with_day" ? 166 : 180)
    width: implicitWidth
    height: implicitHeight

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.55 }
    function contrastFor(c) { return isBright(c) ? "#111318" : "#ffffff" }

    readonly property color sysCard: Qt.rgba(Theme.bgElevated.r, Theme.bgElevated.g, Theme.bgElevated.b, 1.0)
    readonly property color sysText: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 1.0)
    readonly property color sysSub: Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 1.0)
    readonly property color sysAcc: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 1.0)

    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(sysCard))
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
        interval: 1000; running: true; repeat: true
        onTriggered: { root.nowDate = new Date(); clockCanvas.requestPaint() }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.isCircle ? width / 2 : (root.isPill ? height / 2 : 26)
        color: root.bgCard
        border.color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.08)
        border.width: 1

        Rectangle {
            visible: root.st === "hybrid_large"
            anchors.fill: parent; anchors.margins: 14; radius: height / 2
            color: "transparent"
            border.color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.35)
            border.width: 1.5
        }

        // analog_day
        Text {
            visible: root.st === "analog_day"
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.32
            text: root.hh24 + ":" + root.mm2; color: root.fgPrimary; font.pixelSize: 11; font.bold: true
        }
        Text {
            visible: root.st === "analog_day"
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.63
            text: root.wShort[root.nowDate.getDay()] + " " + root.pad2(root.nowDate.getDate())
            color: root.fgPrimary; font.pixelSize: 10; font.bold: true
        }

        // analog_clean numbers
        Item {
            visible: root.st === "analog_clean"
            anchors.fill: parent
            Text { anchors.top: parent.top; anchors.topMargin: 10; anchors.horizontalCenter: parent.horizontalCenter; text: "12"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 10; anchors.horizontalCenter: parent.horizontalCenter; text: "6"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            Text { anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: "9"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: "3"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
        }

        // big_nums
        Item {
            visible: root.st === "big_nums"
            anchors.fill: parent
            Text { anchors.top: parent.top; anchors.topMargin: 4; anchors.horizontalCenter: parent.horizontalCenter; text: "12"; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45); font.pixelSize: 42; font.weight: Font.Black }
            Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 4; anchors.horizontalCenter: parent.horizontalCenter; text: "6"; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45); font.pixelSize: 42; font.weight: Font.Black }
            Text { anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "9"; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45); font.pixelSize: 42; font.weight: Font.Black }
            Text { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "3"; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45); font.pixelSize: 42; font.weight: Font.Black }
        }

        // analog_dots
        Column {
            visible: root.st === "analog_dots"
            anchors.centerIn: parent; spacing: 2
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.pad2(root.nowDate.getDate()) + " " + root.mShort[root.nowDate.getMonth()]; color: root.fgPrimary; font.pixelSize: 9; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.hh24 + " " + root.mm2 + " " + root.ss2; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.25); font.pixelSize: 14; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.hh24 + " " + root.mm2 + " " + root.ss2; color: root.fgPrimary; font.pixelSize: 15; font.weight: Font.Black }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.hh24 + " " + root.mm2 + " " + root.ss2; color: Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.25); font.pixelSize: 14; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.batPct + "%"; color: root.fgSecondary; font.pixelSize: 9; font.bold: true }
        }

        // week_days
        Item {
            visible: root.st === "week_days"
            anchors.fill: parent
            Text { x: 16; y: 36; text: root.hh24 + ":" + root.mm2; color: root.fgSecondary; font.pixelSize: 11; font.bold: true }
            Text { anchors.right: parent.right; anchors.rightMargin: 16; y: 36; text: root.mShort[root.nowDate.getMonth()]; color: root.fgSecondary; font.pixelSize: 11; font.bold: true }
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.margins: 8; height: 74; radius: 18; color: root.accent
                RowLayout {
                    anchors.fill: parent; anchors.margins: 6; spacing: 4
                    Repeater {
                        model: [-1, 0, 1]
                        delegate: Rectangle {
                            required property int modelData
                            readonly property var dObj: new Date(root.nowDate.getTime() + modelData * 86400000)
                            readonly property bool isToday: modelData === 0
                            Layout.fillWidth: true; Layout.fillHeight: true; radius: 14
                            color: isToday ? root.bgCard : "transparent"
                            Column {
                                anchors.centerIn: parent; spacing: 1
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.wShort[dObj.getDay()]; color: isToday ? root.fgPrimary : root.fgOnAccent; font.pixelSize: 8; font.bold: true }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: dObj.getDate(); color: isToday ? root.fgPrimary : root.fgOnAccent; font.pixelSize: 14; font.weight: Font.Black }
                            }
                        }
                    }
                }
            }
        }

        // analog_rays
        Column {
            visible: root.st === "analog_rays"
            anchors.centerIn: parent; spacing: 34
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.hh24 + ":" + root.mm2; color: root.accent; font.pixelSize: 10; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.wShort[root.nowDate.getDay()] + ", " + root.pad2(root.nowDate.getDate()) + " " + root.mShort[root.nowDate.getMonth()]; color: root.accent; font.pixelSize: 9; font.bold: true }
        }

                // matrix_bcd (replaces concentric)
        Item {
            id: matrixBox
            visible: root.st === "concentric" || root.st === "matrix_bcd"
            anchors.fill: parent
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
                        readonly property int colIdx: index
                        readonly property int digitVal: matrixBox.bcdDigits[colIdx]
                        spacing: 9
                        Repeater {
                            model: 4
                            delegate: Rectangle {
                                readonly property int bitMask: 1 << (3 - index)
                                readonly property bool bitOn: (bcdCol.digitVal & bitMask) !== 0
                                width: 15
                                height: 15
                                radius: 7.5
                                color: bitOn
                                       ? (bcdCol.colIdx >= 4 ? "#F43F5E" : (bcdCol.colIdx >= 2 ? root.accent : root.fgPrimary))
                                       : Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.16)
                                Behavior on color { ColorAnimation { duration: 140 } }
                            }
                        }
                    }
                }
            }
        }

        // concentric center %
        Text {
            visible: false
        }

        // hybrid_oval text
        Column {
            visible: root.st === "hybrid_oval"
            anchors.verticalCenter: parent.verticalCenter
            x: 88; spacing: 1
            Text { text: root.wShort[root.nowDate.getDay()].charAt(0) + root.wShort[root.nowDate.getDay()].slice(1).toLowerCase(); color: root.fgPrimary; font.pixelSize: 14; font.weight: Font.Black }
            Text { text: root.pad2(root.nowDate.getDate()) + " " + root.mTitle[root.nowDate.getMonth()]; color: root.redAccent; font.pixelSize: 12; font.bold: true }
        }

        // analog_with_day (4x2: 372x180)
        Item {
            visible: root.st === "analog_with_day"
            anchors.fill: parent
            Item {
                width: 238; height: parent.height
                Text { anchors.top: parent.top; anchors.topMargin: 8; anchors.horizontalCenter: parent.horizontalCenter; text: "12"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 8; anchors.horizontalCenter: parent.horizontalCenter; text: "6"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                Text { anchors.left: parent.left; anchors.leftMargin: 34; anchors.verticalCenter: parent.verticalCenter; text: "9"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
                Text { anchors.right: parent.right; anchors.rightMargin: 34; anchors.verticalCenter: parent.verticalCenter; text: "3"; color: root.fgPrimary; font.pixelSize: 12; font.bold: true }
            }
            Canvas {
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: 106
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
                    Item { Layout.fillWidth: true; Layout.fillHeight: true; Text { anchors.centerIn: parent; text: root.wShort[root.nowDate.getDay()]; color: root.fgOnAccent; font.pixelSize: 26; font.weight: Font.Black } }
                    Item { Layout.fillWidth: true; Layout.fillHeight: true; Text { anchors.centerIn: parent; text: root.pad2(root.nowDate.getDate()); color: "#ffffff"; font.pixelSize: 26; font.weight: Font.Black } }
                }
            }
        }

        // hybrid_large text (4x2: 372x180)
        Text {
            visible: root.st === "hybrid_large"
            anchors.verticalCenter: parent.verticalCenter; x: 46
            text: root.wFull[root.nowDate.getDay()]; color: root.accent; font.pixelSize: 12; font.weight: Font.Black
        }
        Text {
            visible: root.st === "hybrid_large"
            anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; anchors.rightMargin: 46
            text: root.mShort[root.nowDate.getMonth()] + " " + root.pad2(root.nowDate.getDate()); color: root.accent; font.pixelSize: 12; font.weight: Font.Black
        }

        // hybrid_bar (4x2: 372x180)
        RowLayout {
            visible: root.st === "hybrid_bar"
            anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 10; anchors.topMargin: 10; anchors.bottomMargin: 10; spacing: 10
            Row {
                Layout.fillWidth: true; spacing: 6
                Text { text: root.hh24 + ":" + root.mm2; color: root.redAccent; font.pixelSize: 36; font.weight: Font.Black }
                Text { text: root.wShort[root.nowDate.getDay()] + ", " + root.pad2(root.nowDate.getDate()) + " " + root.mShort[root.nowDate.getMonth()]; color: root.fgSecondary; font.pixelSize: 26; font.weight: Font.Black; anchors.baseline: parent.children[0].baseline }
            }
            Rectangle { Layout.preferredWidth: 108; Layout.fillHeight: true; radius: 24; color: root.redAccent }
        }

        Canvas {
            id: clockCanvas
            anchors.fill: parent
            property string repaintKey: root.st + root.fgPrimary + root.accent + root.nowDate.getSeconds()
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
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(aHr)*r*0.54, cy + Math.sin(aHr)*r*0.54); ctx.stroke()
                    ctx.strokeStyle = mnCol; ctx.lineWidth = mnW; ctx.lineCap = "round"
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(aMn)*r*0.78, cy + Math.sin(aMn)*r*0.78); ctx.stroke()
                    if (scCol) {
                        ctx.strokeStyle = scCol; ctx.lineWidth = 1.5; ctx.lineCap = "round"
                        ctx.beginPath(); ctx.moveTo(cx - Math.cos(aSc)*r*0.16, cy - Math.sin(aSc)*r*0.16); ctx.lineTo(cx + Math.cos(aSc)*r*0.84, cy + Math.sin(aSc)*r*0.84); ctx.stroke()
                    }
                    ctx.fillStyle = hrCol; ctx.beginPath(); ctx.arc(cx, cy, Math.max(3, hrW*0.65), 0, Math.PI*2); ctx.fill()
                    ctx.fillStyle = root.bgCard; ctx.beginPath(); ctx.arc(cx, cy, Math.max(1.5, hrW*0.3), 0, Math.PI*2); ctx.fill()
                }

                if (s === "analog_day") {
                    var cx = width/2, cy = height/2, r = 76
                    for (var i = 0; i < 12; i++) {
                        var ang = i * Math.PI / 6 - Math.PI / 2
                        if (i % 3 === 0) {
                            ctx.strokeStyle = root.accent; ctx.lineWidth = 5.5; ctx.lineCap = "round"
                            ctx.beginPath(); ctx.moveTo(cx + Math.cos(ang)*r*0.76, cy + Math.sin(ang)*r*0.76); ctx.lineTo(cx + Math.cos(ang)*r*0.92, cy + Math.sin(ang)*r*0.92); ctx.stroke()
                        } else {
                            ctx.fillStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.35)
                            ctx.beginPath(); ctx.arc(cx + Math.cos(ang)*r*0.86, cy + Math.sin(ang)*r*0.86, 2.5, 0, Math.PI*2); ctx.fill()
                        }
                    }
                    drawHands(cx, cy, r, root.accent, root.fgPrimary, root.fgSecondary, 6, 3.5)
                } else if (s === "analog_clean") {
                    var cx = width/2, cy = height/2, r = 60
                    for (var i = 0; i < 60; i++) {
                        var ang = i * Math.PI / 30
                        ctx.strokeStyle = (i % 5 === 0) ? root.fgPrimary : Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.4)
                        ctx.lineWidth = (i % 5 === 0) ? 2 : 1
                        var r1 = (i % 5 === 0) ? r*0.82 : r*0.88
                        ctx.beginPath(); ctx.moveTo(cx + Math.cos(ang)*r1, cy + Math.sin(ang)*r1); ctx.lineTo(cx + Math.cos(ang)*r, cy + Math.sin(ang)*r); ctx.stroke()
                    }
                    drawHands(cx, cy, r, root.accent, root.fgPrimary, null, 5, 3)
                } else if (s === "analog_dots") {
                    var cx = width/2, cy = height/2, r = 80
                    ctx.strokeStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.25); ctx.lineWidth = 2.5
                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI*2); ctx.stroke()
                    ctx.fillStyle = root.accent; ctx.beginPath(); ctx.arc(cx + Math.cos(aSc)*r, cy + Math.sin(aSc)*r, 5, 0, Math.PI*2); ctx.fill()
                } else if (s === "week_days") {
                    var cx = width/2, cy = 48, r = 34
                    for (var i = 0; i < 12; i++) {
                        var ang = i * Math.PI / 6
                        ctx.fillStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.35)
                        ctx.beginPath(); ctx.arc(cx + Math.cos(ang)*r, cy + Math.sin(ang)*r, 1.8, 0, Math.PI*2); ctx.fill()
                    }
                    drawHands(cx, cy, r, root.accent, root.fgPrimary, root.accent, 4.5, 2.5)
                } else if (s === "analog_rays") {
                    var cx = width/2, cy = height/2, r = 78
                    for (var i = 0; i < 60; i++) {
                        var ang = i * Math.PI / 30 - Math.PI / 2
                        ctx.strokeStyle = (i % 5 === 0) ? root.accent : Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.35)
                        ctx.lineWidth = (i % 5 === 0) ? 1.8 : 1
                        var r1 = (i % 5 === 0) ? r*0.72 : r*0.84
                        ctx.beginPath(); ctx.moveTo(cx + Math.cos(ang)*r1, cy + Math.sin(ang)*r1); ctx.lineTo(cx + Math.cos(ang)*r, cy + Math.sin(ang)*r); ctx.stroke()
                    }
                    drawHands(cx, cy, r, root.fgPrimary, root.fgPrimary, root.accent, 5, 3)
                } else if (s === "big_nums") {
                    drawHands(width/2, height/2, 74, root.accent, root.fgPrimary, null, 7, 4)
                } else if (false && s === "concentric") {
                    var cx = width/2, cy = height/2, rOut = 84
                    // White outer rim + grey ring band
                    ctx.fillStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.14)
                    ctx.beginPath(); ctx.arc(cx, cy, rOut, 0, Math.PI*2); ctx.fill()
                    ctx.strokeStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.25); ctx.lineWidth = 1.5
                    ctx.beginPath(); ctx.arc(cx, cy, rOut, 0, Math.PI*2); ctx.stroke()
                    ctx.fillStyle = root.bgCard
                    ctx.beginPath(); ctx.arc(cx, cy, rOut*0.77, 0, Math.PI*2); ctx.fill()

                    // Outer ticks & tangential numbers 12, 1..11
                    for (var i = 0; i < 60; i++) {
                        var ang = i * Math.PI / 30 - Math.PI / 2
                        if (i % 5 !== 0) {
                            ctx.strokeStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45)
                            ctx.lineWidth = 1
                            ctx.beginPath()
                            ctx.moveTo(cx + Math.cos(ang)*rOut*0.85, cy + Math.sin(ang)*rOut*0.85)
                            ctx.lineTo(cx + Math.cos(ang)*rOut*0.92, cy + Math.sin(ang)*rOut*0.92)
                            ctx.stroke()
                        }
                    }
                    ctx.fillStyle = root.fgPrimary; ctx.font = "bold 8px sans-serif"; ctx.textAlign = "center"; ctx.textBaseline = "middle"
                    for (var h = 1; h <= 12; h++) {
                        var hAng = h * Math.PI / 6 - Math.PI / 2
                        ctx.save()
                        ctx.translate(cx + Math.cos(hAng)*rOut*0.885, cy + Math.sin(hAng)*rOut*0.885)
                        ctx.rotate(hAng + Math.PI / 2)
                        ctx.fillText("" + h, 0, 0)
                        ctx.restore()
                    }

                    // Blue triangle pointer (hour)
                    ctx.save(); ctx.translate(cx, cy); ctx.rotate(aHr + Math.PI/2)
                    ctx.fillStyle = root.accent
                    ctx.beginPath(); ctx.moveTo(0, -rOut*0.74); ctx.lineTo(-5, -rOut*0.64); ctx.lineTo(5, -rOut*0.64); ctx.closePath(); ctx.fill()
                    ctx.restore()

                    // Subtle top arc
                    ctx.strokeStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.25); ctx.lineWidth = 1
                    ctx.beginPath(); ctx.arc(cx, cy, rOut*0.58, -Math.PI*0.85, -Math.PI*0.15); ctx.stroke()

                    // Thick blue middle ring
                    ctx.strokeStyle = root.accent; ctx.lineWidth = 14
                    ctx.beginPath(); ctx.arc(cx, cy, rOut*0.37, 0, Math.PI*2); ctx.stroke()

                    // Fine white ticks inside blue ring
                    for (var j = 0; j < 60; j++) {
                        var jAng = j * Math.PI / 30 - Math.PI / 2
                        ctx.strokeStyle = Qt.rgba(root.fgOnAccent.r, root.fgOnAccent.g, root.fgOnAccent.b, 0.65)
                        ctx.lineWidth = (j % 5 === 0) ? 1.4 : 0.8
                        ctx.beginPath()
                        ctx.moveTo(cx + Math.cos(jAng)*rOut*0.32, cy + Math.sin(jAng)*rOut*0.32)
                        ctx.lineTo(cx + Math.cos(jAng)*rOut*0.41, cy + Math.sin(jAng)*rOut*0.41)
                        ctx.stroke()
                    }

                    // White triangle on blue ring (minute) & black triangle inside (second)
                    ctx.save(); ctx.translate(cx, cy); ctx.rotate(aMn + Math.PI/2)
                    ctx.fillStyle = root.fgOnAccent
                    ctx.beginPath(); ctx.moveTo(0, -rOut*0.44); ctx.lineTo(-4.5, -rOut*0.34); ctx.lineTo(4.5, -rOut*0.34); ctx.closePath(); ctx.fill()
                    ctx.restore()

                    ctx.save(); ctx.translate(cx, cy); ctx.rotate(aSc + Math.PI/2)
                    ctx.fillStyle = root.fgPrimary
                    ctx.beginPath(); ctx.moveTo(0, -rOut*0.26); ctx.lineTo(-3.5, -rOut*0.18); ctx.lineTo(3.5, -rOut*0.18); ctx.closePath(); ctx.fill()
                    ctx.restore()

                    // Curved bottom date/time text
                    var ampmStr = now.getHours() >= 12 ? "PM" : "AM"
                    var h12 = (now.getHours() % 12) === 0 ? 12 : (now.getHours() % 12)
                    var arcStr = root.pad2(h12) + ":" + root.mm2 + " " + ampmStr + ", " + root.wShort[now.getDay()] + " " + root.pad2(now.getDate()) + " " + root.mShort[now.getMonth()] + " " + now.getFullYear()
                    ctx.fillStyle = root.fgPrimary; ctx.font = "bold 7.2px sans-serif"; ctx.textAlign = "center"; ctx.textBaseline = "middle"
                    var rText = rOut * 0.59
                    var step = 0.095
                    var startA = Math.PI / 2 + (arcStr.length - 1) * step / 2
                    for (var c = 0; c < arcStr.length; c++) {
                        var ca = startA - c * step
                        ctx.save()
                        ctx.translate(cx + Math.cos(ca)*rText, cy + Math.sin(ca)*rText)
                        ctx.rotate(ca - Math.PI/2)
                        ctx.fillText(arcStr[c], 0, 0)
                        ctx.restore()
                    }
                } else if (s === "hybrid_oval") {
                    var cx = 43, cy = height/2, r = 31
                    ctx.fillStyle = Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.12)
                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI*2); ctx.fill()
                    for (var i = 0; i < 60; i++) {
                        var ang = i * Math.PI / 30
                        ctx.strokeStyle = (i % 5 === 0) ? root.fgPrimary : Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.45)
                        ctx.lineWidth = (i % 5 === 0) ? 1.5 : 0.8
                        var r1 = (i % 5 === 0) ? r*0.78 : r*0.86
                        ctx.beginPath(); ctx.moveTo(cx + Math.cos(ang)*r1, cy + Math.sin(ang)*r1); ctx.lineTo(cx + Math.cos(ang)*r, cy + Math.sin(ang)*r); ctx.stroke()
                    }
                    drawHands(cx, cy, r, root.fgPrimary, root.fgPrimary, root.redAccent, 3, 2)
                } else if (s === "analog_with_day") {
                    var cx = 119, cy = height/2, r = 54
                    for (var i = 0; i < 60; i++) {
                        var ang = i * Math.PI / 30
                        ctx.strokeStyle = (i % 5 === 0) ? root.fgPrimary : Qt.rgba(root.fgSecondary.r, root.fgSecondary.g, root.fgSecondary.b, 0.4)
                        ctx.lineWidth = (i % 5 === 0) ? 2 : 1
                        var r1 = (i % 5 === 0) ? r*0.82 : r*0.88
                        ctx.beginPath(); ctx.moveTo(cx + Math.cos(ang)*r1, cy + Math.sin(ang)*r1); ctx.lineTo(cx + Math.cos(ang)*r, cy + Math.sin(ang)*r); ctx.stroke()
                    }
                    drawHands(cx, cy, r, root.accent, root.fgPrimary, null, 5.5, 3.5)
                } else if (s === "hybrid_large") {
                    var cx = width/2, cy = height/2, r = 72
                    ctx.fillStyle = root.fgPrimary
                    ctx.beginPath(); ctx.arc(cx, 14, 3.5, 0, Math.PI*2); ctx.fill()
                    ctx.beginPath(); ctx.arc(cx, height - 14, 3.5, 0, Math.PI*2); ctx.fill()
                    ctx.beginPath(); ctx.arc(14, cy, 3.5, 0, Math.PI*2); ctx.fill()
                    ctx.beginPath(); ctx.arc(width - 14, cy, 3.5, 0, Math.PI*2); ctx.fill()
                    drawHands(cx, cy, r, root.fgPrimary, root.fgPrimary, root.redAccent, 6, 3.5)
                } else if (s === "hybrid_bar") {
                    drawHands(width - 64, height/2, 44, "#ffffff", "#ffffff", "#ffffff", 5, 3)
                }
            }
        }
    }
}
