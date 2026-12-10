import QtQuick
import "../../../theme"

Item {
    id: root
    property string variant: "m3_three_date"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false

    implicitWidth: 180
    implicitHeight: 180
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
    readonly property color trackCol: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.10) : (useDark ? "#2c2c34" : "#e2e2ea")
    readonly property color fillCol: styleMode === "auto" ? (useDark ? Qt.lighter(accCol, 1.15) : Qt.darker(accCol, 1.1)) : (useDark ? "#8e8e98" : "#9e9ea8")
    readonly property color onFill: isBright(fillCol) ? "#111318" : "#ffffff"
    readonly property color onAcc: isBright(accCol) ? "#111318" : "#ffffff"
    readonly property color pillBg: styleMode === "auto" ? Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, 0.08) : (useDark ? "#282930" : "#e6e6ee")

    property string hh12: "02"
    property string hh24: "02"
    property string mmStr: "30"
    property string ampm: "AM"
    property int dayNum: 31
    property string dayStr: "31"
    property string prevDayStr: "30"
    property string nextDayStr: "01"
    property string next2DayStr: "02"
    property string wdShort: "Thu"
    property string prevWdShort: "Wed"
    property string nextWdShort: "Fri"
    property string wdUpper: "THU"
    property string wdFull: "Thursday"
    property string monShort: "Jan"
    property string monUpper: "JAN"
    property string monFull: "January"
    property int yearNum: 2025
    property int firstWd: 3
    property int daysInMon: 31
    property string greetStr: "Hello!"

    function pad2(n) { return n < 10 ? "0" + n : "" + n }

    function syncNow() {
        var d = new Date()
        var wds = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        var wdf = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        var mns = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        var mnf = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

        var h = d.getHours()
        var m = d.getMinutes()
        ampm = h >= 12 ? "PM" : "AM"
        var h12 = h % 12
        if (h12 === 0) h12 = 12
        hh12 = pad2(h12)
        hh24 = pad2(h)
        mmStr = pad2(m)

        greetStr = h < 12 ? "Good Morning!" : (h < 18 ? "Good Afternoon!" : "Good Evening!")

        dayNum = d.getDate()
        dayStr = pad2(dayNum)
        wdShort = wds[d.getDay()]
        wdUpper = wdShort.toUpperCase()
        wdFull = wdf[d.getDay()]
        monShort = mns[d.getMonth()]
        monUpper = monShort.toUpperCase()
        monFull = mnf[d.getMonth()]
        yearNum = d.getFullYear()

        var dp = new Date(d.getTime() - 86400000)
        var dn = new Date(d.getTime() + 86400000)
        var dn2 = new Date(d.getTime() + 172800000)
        prevDayStr = pad2(dp.getDate())
        prevWdShort = wds[dp.getDay()]
        nextDayStr = pad2(dn.getDate())
        nextWdShort = wds[dn.getDay()]
        next2DayStr = pad2(dn2.getDate())

        firstWd = new Date(yearNum, d.getMonth(), 1).getDay()
        daysInMon = new Date(yearNum, d.getMonth() + 1, 0).getDate()
    }

    Component.onCompleted: syncNow()

    Timer {
        interval: 5000
        running: !root.previewMode
        repeat: true
        onTriggered: root.syncNow()
    }

    // 1. Three Date (2x2)
    Rectangle {
        visible: root.variant === "m3_three_date"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Row {
            anchors.centerIn: parent; spacing: 8
            Column {
                spacing: 8
                Rectangle {
                    width: 44; height: 92; radius: 22; color: root.pillBg
                    Column {
                        anchors.centerIn: parent; spacing: 2
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.prevDayStr; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.prevWdShort; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
                    }
                }
                Rectangle {
                    width: 44; height: 44; radius: 22; color: root.pillBg
                    Text { anchors.centerIn: parent; text: root.hh12; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                }
            }
            Column {
                spacing: 8
                Rectangle {
                    width: 44; height: 44; radius: 22; color: root.fillCol
                    Text { anchors.centerIn: parent; text: root.ampm; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                }
                Rectangle {
                    width: 44; height: 92; radius: 22; color: root.fillCol
                    Column {
                        anchors.centerIn: parent; spacing: 2
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dayStr; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 17; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.wdShort; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
                    }
                }
            }
            Column {
                spacing: 8
                Rectangle {
                    width: 44; height: 92; radius: 22; color: root.pillBg
                    Column {
                        anchors.centerIn: parent; spacing: 2
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.nextDayStr; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.nextWdShort; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
                    }
                }
                Rectangle {
                    width: 44; height: 44; radius: 22; color: root.pillBg
                    Text { anchors.centerIn: parent; text: root.mmStr; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                }
            }
        }
    }

    // 2. Date Script (2x2)
    Rectangle {
        visible: root.variant === "m3_date_script"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Text { x: 64; y: 12; text: root.hh12; color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.25); font.family: "sans-serif"; font.pixelSize: 58; font.bold: true }
        Text { x: 64; y: 74; text: root.mmStr; color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.25); font.family: "sans-serif"; font.pixelSize: 58; font.bold: true }
        Column {
            x: 16; y: 102; spacing: 2
            Text { text: root.wdFull; color: root.fgPrimary; font.family: "serif"; font.pixelSize: 22; font.italic: true; font.bold: true }
            Text { text: root.monShort + " " + root.dayStr; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
        }
    }

    // 3. Time Date Block (2x2)
    Rectangle {
        visible: root.variant === "m3_time_date_block"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 12; text: root.hh12; color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.22); font.family: "sans-serif"; font.pixelSize: 58; font.bold: true }
        Rectangle {
            anchors.centerIn: parent; width: 140; height: 28; radius: 14; color: root.fillCol
            Text { anchors.centerIn: parent; text: root.wdShort + ", " + root.monShort + " " + root.dayStr; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 104; text: root.mmStr; color: Qt.rgba(root.fgPrimary.r, root.fgPrimary.g, root.fgPrimary.b, 0.22); font.family: "sans-serif"; font.pixelSize: 58; font.bold: true }
    }

    // 4. Month Grid (2x2)
    Rectangle {
        visible: root.variant === "m3_month_grid"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 14; spacing: 5
            Text { text: root.monShort; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
            Text { text: root.yearNum.toString(); color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 12; font.weight: Font.Medium }
        }
        Grid {
            x: 16; y: 36; width: 148; columns: 7; rowSpacing: 3; columnSpacing: 2
            Repeater {
                model: ["S", "M", "T", "W", "T", "F", "S"]
                delegate: Text { width: 19; horizontalAlignment: Text.AlignHCenter; text: modelData; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 9; font.bold: true }
            }
            Repeater {
                model: 42
                delegate: Item {
                    readonly property int dVal: index - root.firstWd + 1
                    readonly property bool valid: dVal >= 1 && dVal <= root.daysInMon
                    readonly property bool isToday: dVal === root.dayNum
                    width: 19; height: 17
                    Rectangle {
                        anchors.centerIn: parent; width: 17; height: 17; radius: 5
                        visible: isToday; color: root.fillCol
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: valid
                        text: valid ? dVal.toString() : ""
                        color: isToday ? root.onFill : root.fgPrimary
                        font.family: "sans-serif"; font.pixelSize: 9; font.bold: isToday
                    }
                }
            }
        }
    }

    // 5. Time Date Pills (2x2)
    Item {
        visible: root.variant === "m3_time_date_pills"
        anchors.fill: parent
        Rectangle {
            x: 0; y: 4; width: 180; height: 78; radius: 24; color: root.bgCard
            Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "󰥔"; color: root.fgMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 22 }
            Rectangle {
                x: 54; anchors.verticalCenter: parent.verticalCenter; width: 112; height: 32; radius: 16; color: root.fillCol
                Text { anchors.centerIn: parent; text: root.hh12 + ":" + root.mmStr + " " + root.ampm; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
            }
        }
        Rectangle {
            x: 0; y: 98; width: 180; height: 78; radius: 24; color: root.bgCard
            Rectangle {
                x: 14; anchors.verticalCenter: parent.verticalCenter; width: 112; height: 32; radius: 16; color: root.fillCol
                Text { anchors.centerIn: parent; text: root.wdShort + ", " + root.dayStr + " " + root.monShort; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
            }
            Text { x: 142; anchors.verticalCenter: parent.verticalCenter; text: "󰃭"; color: root.fgMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 20 }
        }
    }

    // 6. Time & Date (2x2)
    Item {
        visible: root.variant === "m3_time_and_date"
        anchors.fill: parent
        Rectangle {
            x: 0; y: 4; width: 180; height: 78; radius: 24; color: root.bgCard
            Row {
                anchors.centerIn: parent; spacing: 12
                Text { text: root.hh24; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 30; font.weight: Font.Light }
                Rectangle { width: 1; height: 28; anchors.verticalCenter: parent.verticalCenter; color: root.fgMuted }
                Text { text: root.mmStr; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 30; font.weight: Font.Light }
            }
        }
        Rectangle {
            x: 0; y: 98; width: 180; height: 78; radius: 24; color: root.bgCard
            Row {
                anchors.centerIn: parent; spacing: 8
                Text { text: root.dayStr; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 26; font.weight: Font.Medium }
                Text { text: root.wdUpper; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 26; font.weight: Font.Light }
            }
        }
    }

    // 7. Date Greeting (2x2)
    Rectangle {
        visible: root.variant === "m3_date_greeting"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Column {
            x: 16; y: 16; spacing: 2
            Text { text: root.greetStr; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
            Text { text: root.hh12 + ":" + root.mmStr + " " + root.ampm; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
            Text { text: root.wdShort + "."; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 34; font.bold: true }
            Text { text: root.monFull + ", " + root.yearNum; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
        }
        Row {
            x: 16; y: 132; spacing: 8
            Repeater {
                model: [
                    { t: root.prevDayStr, act: false },
                    { t: root.dayStr, act: true },
                    { t: root.nextDayStr, act: false },
                    { t: root.next2DayStr, act: false }
                ]
                delegate: Rectangle {
                    width: 31; height: 31; radius: 16
                    color: modelData.act ? root.fillCol : root.pillBg
                    Text { anchors.centerIn: parent; text: modelData.t; color: modelData.act ? root.onFill : root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                }
            }
        }
    }

    // 8. Time Date Card (2x2)
    Rectangle {
        visible: root.variant === "m3_time_date_card"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 20; text: root.wdFull; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 14; font.weight: Font.Medium }
        Row {
            anchors.centerIn: parent; spacing: 10
            Rectangle {
                width: 64; height: 64; radius: 18; color: root.fillCol
                Text { anchors.centerIn: parent; text: root.hh12; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
            }
            Rectangle {
                width: 64; height: 64; radius: 18; color: root.fillCol
                Text { anchors.centerIn: parent; text: root.mmStr; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
            }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 142; text: root.dayStr + " " + root.monFull; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 13; font.weight: Font.Medium }
    }

    // 9. Time Date Badge (2x2)
    Item {
        visible: root.variant === "m3_time_date_badge"
        anchors.fill: parent
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 8; spacing: 14
            Rectangle {
                width: 72; height: 72; radius: 36; color: root.fillCol
                Text { anchors.centerIn: parent; text: root.hh12; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 26; font.bold: true }
            }
            Item {
                width: 72; height: 72
                Canvas {
                    anchors.fill: parent
                    property color col: root.fillCol
                    onColChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.clearRect(0,0,72,72)
                        ctx.fillStyle = col; ctx.beginPath()
                        var cx=36, cy=36, pts=10
                        for (var i=0; i<pts*2; i++) {
                            var a = i * Math.PI / pts
                            var r = (i%2===0) ? 35 : 30.5
                            if (i===0) ctx.moveTo(cx+r*Math.cos(a), cy+r*Math.sin(a))
                            else ctx.lineTo(cx+r*Math.cos(a), cy+r*Math.sin(a))
                        }
                        ctx.closePath(); ctx.fill()
                    }
                }
                Text { anchors.centerIn: parent; text: root.mmStr; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 26; font.bold: true }
            }
        }
        Rectangle {
            x: 8; y: 98; width: 164; height: 70; radius: 35; color: root.bgCard
            Text { anchors.centerIn: parent; text: root.dayStr + " " + root.monUpper; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
        }
    }

    // 10. Week Row (2x2)
    Rectangle {
        visible: root.variant === "m3_week_row"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Column {
            anchors.horizontalCenter: parent.horizontalCenter; y: 20; spacing: 2
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.yearNum.toString(); color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.monFull; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 18; font.weight: Font.Medium }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 88; spacing: 10
            Column {
                anchors.verticalCenter: parent.verticalCenter; width: 38; spacing: 1
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.prevWdShort; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.prevDayStr; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
            }
            Item {
                width: 58; height: 58
                Canvas {
                    anchors.fill: parent
                    property color col: root.fillCol
                    onColChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.clearRect(0,0,58,58)
                        ctx.fillStyle = col; ctx.beginPath()
                        var cx=29, cy=29, pts=10
                        for (var i=0; i<pts*2; i++) {
                            var a = i * Math.PI / pts
                            var r = (i%2===0) ? 28 : 24
                            if (i===0) ctx.moveTo(cx+r*Math.cos(a), cy+r*Math.sin(a))
                            else ctx.lineTo(cx+r*Math.cos(a), cy+r*Math.sin(a))
                        }
                        ctx.closePath(); ctx.fill()
                    }
                }
                Column {
                    anchors.centerIn: parent; spacing: 1
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.wdShort; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dayStr; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter; width: 38; spacing: 1
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.nextWdShort; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.nextDayStr; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
            }
        }
    }

    // 11. Day Face (2x2)
    Item {
        visible: root.variant === "m3_day_face"
        anchors.fill: parent
        Canvas {
            anchors.fill: parent
            property color bg: root.bgCard
            property color fg: root.fgPrimary
            property color acc: root.accCol
            onBgChanged: requestPaint(); onFgChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0,0,180,180)
                ctx.fillStyle = bg
                ctx.beginPath(); ctx.arc(62, 62, 56, 0, Math.PI*2); ctx.fill()
                ctx.beginPath(); ctx.arc(118, 62, 56, 0, Math.PI*2); ctx.fill()
                ctx.beginPath(); ctx.arc(62, 118, 56, 0, Math.PI*2); ctx.fill()
                ctx.beginPath(); ctx.arc(118, 118, 56, 0, Math.PI*2); ctx.fill()
                // Cheeks
                ctx.fillStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.35)
                ctx.beginPath(); ctx.arc(54, 58, 10, 0, Math.PI*2); ctx.fill()
                ctx.beginPath(); ctx.arc(126, 58, 10, 0, Math.PI*2); ctx.fill()
                // Eyes
                ctx.fillStyle = fg
                ctx.beginPath(); ctx.arc(64, 52, 6, 0, Math.PI*2); ctx.fill()
                ctx.beginPath(); ctx.arc(116, 52, 6, 0, Math.PI*2); ctx.fill()
                // Cute 'w' mouth
                ctx.strokeStyle = fg; ctx.lineWidth = 2.5; ctx.lineCap = "round"
                ctx.beginPath(); ctx.arc(85, 51, 5, 0.1, Math.PI-0.1); ctx.stroke()
                ctx.beginPath(); ctx.arc(95, 51, 5, 0.1, Math.PI-0.1); ctx.stroke()
            }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; y: 90
            width: 96; height: 28; radius: 14; color: root.fillCol
            Text { anchors.centerIn: parent; text: root.hh12 + ":" + root.mmStr + " " + root.ampm; color: root.onFill; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 132; spacing: 14
            Text { text: root.prevWdShort; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
            Text { text: root.wdShort; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
            Text { text: root.nextWdShort; color: root.fgMuted; font.family: "sans-serif"; font.pixelSize: 11; font.weight: Font.Medium }
        }
    }

    // 12. Month Day (2x2)
    Item {
        visible: root.variant === "m3_month_day"
        anchors.fill: parent
        Canvas {
            anchors.fill: parent
            property color bg: root.bgCard
            onBgChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.clearRect(0,0,180,180)
                ctx.fillStyle = bg; ctx.beginPath()
                ctx.moveTo(40, 12)
                ctx.lineTo(140, 12)
                ctx.quadraticCurveTo(168, 12, 168, 42)
                ctx.lineTo(168, 92)
                ctx.quadraticCurveTo(168, 168, 90, 168)
                ctx.quadraticCurveTo(12, 168, 12, 92)
                ctx.lineTo(12, 42)
                ctx.quadraticCurveTo(12, 12, 40, 12)
                ctx.closePath(); ctx.fill()
            }
        }
        Column {
            anchors.centerIn: parent; spacing: 2
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.monShort; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dayStr; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 56; font.bold: true }
        }
    }

    // 13. Big Day (2x2)
    Rectangle {
        visible: root.variant === "m3_big_day"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 20; text: root.wdFull; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.weight: Font.Medium }
        Text { anchors.centerIn: parent; text: root.dayStr; color: root.accCol; font.family: "sans-serif"; font.pixelSize: 64; font.bold: true }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 144; text: root.monFull; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.weight: Font.Medium }
    }

    // 14. Date Time Big (2x2)
    Rectangle {
        visible: root.variant === "m3_date_time_big"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 22; text: root.dayStr + " " + root.monFull; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.weight: Font.Medium }
        Text { anchors.centerIn: parent; text: root.hh12 + ":" + root.mmStr; color: root.accCol; font.family: "sans-serif"; font.pixelSize: 44; font.bold: true }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 144; text: root.wdFull; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.weight: Font.Medium }
    }
}
