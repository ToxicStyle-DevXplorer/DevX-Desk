pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: root

    property string variant: "date_big"
    property string styleMode: "auto"
    property real surfaceOpacity: 0.94
    property bool previewMode: false
    property var reminders: []
    signal addRequested()

    property date nowDate: new Date()

    Timer {
        interval: 15000
        running: !root.previewMode
        repeat: true
        onTriggered: root.nowDate = new Date()
    }

    function isBright(c) { return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) > 0.56 }
    function onAccent(c) { return isBright(c) ? "#111318" : "#ffffff" }

    readonly property color _cardBgRaw: styleMode === "dark" ? "#1c1f24" : (styleMode === "light" ? "#fafafb" : Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0))
    readonly property bool useDark: styleMode === "dark" || (styleMode === "auto" && !isBright(_cardBgRaw))
    readonly property color _sysAccRaw: Qt.rgba(Theme.uiAccent.r, Theme.uiAccent.g, Theme.uiAccent.b, 1.0)
    readonly property color sysAcc: (!useDark && _sysAccRaw.hslLightness > 0.48)
        ? Qt.hsla(_sysAccRaw.hslHue, Math.min(1, _sysAccRaw.hslSaturation * 1.08), 0.40, 1.0)
        : _sysAccRaw

    readonly property color cardBg: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_cardBgRaw.r, _cardBgRaw.g, _cardBgRaw.b, root.surfaceOpacity)
    readonly property color fgMain: styleMode === "dark" ? "#f9fafb" : (styleMode === "light" ? "#111318" : Theme.uiText)
    readonly property color fgSub: styleMode === "dark" ? "#9ca3af" : (styleMode === "light" ? "#6b7280" : Theme.uiTextDim)
    readonly property color blueAcc: styleMode === "auto" ? sysAcc : "#3b82f6"
    readonly property color redAcc: styleMode === "auto" ? Qt.lighter(sysAcc, 1.18) : "#f43f5e"
    readonly property color cyanAcc: styleMode === "auto" ? Qt.darker(sysAcc, 1.15) : "#06b6d4"

    readonly property bool is1x1: variant === "cal_mini"
    readonly property bool is2x1: variant === "day_oval" || variant === "date_oval" || variant === "date_oval_2"
    readonly property bool is4x2: variant === "five_days" || variant === "cal_month" || variant === "event_cal" || variant === "cal_large" || variant === "cal_bar" || variant === "cal_bar_2"

    implicitWidth: is1x1 ? 96 : (is4x2 ? 370 : 178)
    implicitHeight: is1x1 ? 96 : (is2x1 ? 84 : ((variant === "cal_bar" || variant === "cal_bar_2") ? 104 : 178))

    readonly property var mUpper: ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    readonly property var mFull: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var wUpper: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    readonly property var wFull: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    readonly property var weekLetters: ["M", "T", "W", "T", "F", "S", "S"]

    function pad2(n) { return n < 10 ? ("0" + n) : String(n) }
    readonly property string hhStr: pad2(nowDate.getHours())
    readonly property string mmStr: pad2(nowDate.getMinutes())
    readonly property string hmStr: hhStr + ":" + mmStr
    readonly property int dayNum: nowDate.getDate()

    function buildMonthCells() {
        var y = nowDate.getFullYear(), m = nowDate.getMonth()
        var startOffset = (new Date(y, m, 1).getDay() + 6) % 7
        var daysInMonth = new Date(y, m + 1, 0).getDate()
        var cells = []
        for (var i = 0; i < startOffset; i++) cells.push({ day: "", isSun: (i % 7 === 6), isToday: false })
        for (var d = 1; d <= daysInMonth; d++) {
            var col = (startOffset + d - 1) % 7
            cells.push({ day: String(d), isSun: col === 6, isToday: d === nowDate.getDate() })
        }
        return cells
    }

    function fiveDaysModel() {
        var arr = []
        for (var i = -2; i <= 2; i++) {
            var d = new Date(nowDate.getTime() + i * 86400000)
            arr.push({ wd: wUpper[d.getDay()], day: d.getDate(), isToday: i === 0 })
        }
        return arr
    }

    function dayRemaining() {
        var minsLeft = (23 - nowDate.getHours()) * 60 + (60 - nowDate.getMinutes())
        return Math.floor(minsLeft / 60) + "h " + (minsLeft % 60) + "m"
    }
    function dayProgress() {
        return (nowDate.getHours() * 60 + nowDate.getMinutes()) / 1440.0
    }
    function monthProgress() {
        var total = new Date(nowDate.getFullYear(), nowDate.getMonth() + 1, 0).getDate()
        return { pct: Math.round((dayNum / total) * 100), rem: total - dayNum, prog: dayNum / total }
    }
    function yearProgress() {
        var start = new Date(nowDate.getFullYear(), 0, 1)
        var end = new Date(nowDate.getFullYear() + 1, 0, 1)
        var passed = Math.floor((nowDate - start) / 86400000) + 1
        var total = Math.round((end - start) / 86400000)
        return { pct: Math.round((passed / total) * 100), rem: total - passed, prog: passed / total }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: {
            switch (root.variant) {
            case "date_big": return compDateBig
            case "date_time_box": return compDateTimeBox
            case "date_time_block": return compDateTimeBlock
            case "date_dot_2": return compDateDot2
            case "day_stack": return compDayStack
            case "cal_day": return compCalDay
            case "date_slash": return compDateSlash
            case "flip_date": return compFlipDate
            case "five_days": return compFiveDays
            case "day_prog":
            case "month_prog":
            case "year_prog": return compProgress
            case "cal_month": return compCalMonth
            case "cal_mini": return compCalMini
            case "day_oval": return compDayOval
            case "date_oval": return compDateOval
            case "date_oval_2": return compDateOval2
            case "event_cal": return compEventCal
            case "cal_large": return compCalLarge
            case "cal_bar": return compCalBar
            case "cal_bar_2": return compCalBar2
            default: return compDateBig
            }
        }
    }

    // 1. DATE BIG (2x2)
    Component {
        id: compDateBig
        Rectangle {
            radius: 32; color: root.cardBg
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 18
                Text { textFormat: Text.PlainText; text: root.mUpper[root.nowDate.getMonth()] + " " + root.nowDate.getFullYear(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                Item { Layout.fillHeight: true }
                Row {
                    spacing: 6
                    Text { anchors.baseline: sunT.baseline; textFormat: Text.PlainText; text: String(root.dayNum); color: root.redAcc; font.family: "sans-serif"; font.pixelSize: 54; font.bold: true }
                    Text { id: sunT; textFormat: Text.PlainText; text: root.wUpper[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                }
            }
        }
    }

    // 2. DATE TIME BOX (2x2)
    Component {
        id: compDateTimeBox
        RowLayout {
            spacing: 8
            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true; radius: 26; color: root.blueAcc
                Column {
                    anchors.centerIn: parent; spacing: -6
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.hhStr; color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 38; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.mmStr; color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 38; font.bold: true }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 22; color: root.cardBg
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.wUpper[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: 22; color: root.cardBg
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: String(root.dayNum); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
                }
            }
        }
    }

    // 3. DATE TIME BLOCK (2x2)
    Component {
        id: compDateTimeBlock
        ColumnLayout {
            spacing: 8
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
                Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 22; color: root.cardBg; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.hhStr; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true } }
                Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 22; color: root.cardBg; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.mmStr; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true } }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; radius: 22; color: root.redAcc
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.onAccent(root.redAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
            }
        }
    }

    // 4. DATE DOT MATRIX 2 (2x2)
    Component {
        id: compDateDot2
        Rectangle {
            radius: 32; color: root.cardBg
            ColumnLayout {
                anchors.centerIn: parent; spacing: 2
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: String(root.dayNum); color: root.blueAcc; font.family: "sans-serif"; font.pixelSize: 56; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.mFull[root.nowDate.getMonth()] + " " + root.nowDate.getFullYear(); color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
            }
        }
    }

    // 5. DAY STACK (2x2)
    Component {
        id: compDayStack
        Rectangle {
            radius: 32; color: root.cardBg
            ColumnLayout {
                anchors.centerIn: parent; spacing: 2
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: "HAVE A GOOD"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.blueAcc; opacity: 0.25; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.blueAcc; font.family: "sans-serif"; font.pixelSize: 20; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.blueAcc; opacity: 0.25; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.hmStr; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
            }
        }
    }

    // 6. CALENDAR DAY (2x2)
    Component {
        id: compCalDay
        Rectangle {
            radius: 32; color: root.cardBg
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 16
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: "DATE"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                Item { Layout.fillHeight: true }
                Row {
                    Layout.alignment: Qt.AlignHCenter; spacing: 2
                    Text { textFormat: Text.PlainText; text: root.wUpper[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                    Text { textFormat: Text.PlainText; text: root.mUpper[root.nowDate.getMonth()]; color: root.redAcc; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                }
                Item { Layout.fillHeight: true }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: String(root.dayNum); color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
            }
        }
    }

    // 7. DATE SLASH (2x2)
    Component {
        id: compDateSlash
        Rectangle {
            radius: 32; color: root.cardBg
            Text {
                anchors.centerIn: parent; anchors.verticalCenterOffset: -12; textFormat: Text.PlainText
                text: String(root.dayNum)
                color: root.blueAcc; opacity: 0.65
                font.family: "sans-serif"; font.pixelSize: 82; font.bold: true
            }
            Column {
                anchors.centerIn: parent; anchors.verticalCenterOffset: 24; spacing: 1
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: "TODAY IS " + root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.hmStr; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
            }
        }
    }

    // 8. FLIP DATE (2x2)
    Component {
        id: compFlipDate
        Rectangle {
            radius: 32; color: root.cardBg
            ColumnLayout {
                anchors.centerIn: parent; spacing: 10
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
                Row {
                    Layout.alignment: Qt.AlignHCenter; spacing: 8
                    Rectangle {
                        width: 56; height: 56; radius: 14
                        gradient: Gradient { GradientStop { position: 0.0; color: root.blueAcc } GradientStop { position: 1.0; color: Qt.lighter(root.blueAcc, 1.35) } }
                        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.hhStr; color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 26; font.bold: true }
                    }
                    Rectangle {
                        width: 56; height: 56; radius: 14
                        gradient: Gradient { GradientStop { position: 0.0; color: root.blueAcc } GradientStop { position: 1.0; color: Qt.lighter(root.blueAcc, 1.35) } }
                        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.mmStr; color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 26; font.bold: true }
                    }
                }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.dayNum + " " + root.mUpper[root.nowDate.getMonth()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
            }
        }
    }

    // 9. 5 DAYS CALENDAR (4x2)
    Component {
        id: compFiveDays
        Rectangle {
            radius: 32; color: root.cardBg
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 18; spacing: 12
                RowLayout {
                    Layout.fillWidth: true
                    Text { textFormat: Text.PlainText; text: root.mFull[root.nowDate.getMonth()] + " " + root.nowDate.getFullYear(); color: root.blueAcc; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                    Item { Layout.fillWidth: true }
                    Text { textFormat: Text.PlainText; text: root.hmStr; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                }
                RowLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
                    Repeater {
                        model: root.fiveDaysModel()
                        delegate: Rectangle {
                            id: fdDel
                            required property var modelData
                            Layout.fillWidth: true; Layout.fillHeight: true; radius: 14
                            color: modelData.isToday ? root.blueAcc : Qt.alpha(root.fgMain, 0.06)
                            Column {
                                anchors.centerIn: parent; spacing: 4
                                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: fdDel.modelData.wd; color: fdDel.modelData.isToday ? root.onAccent(root.blueAcc) : root.fgSub; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: String(fdDel.modelData.day); color: fdDel.modelData.isToday ? root.onAccent(root.blueAcc) : root.fgMain; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                            }
                        }
                    }
                }
            }
        }
    }

    // 10. DAY / MONTH / YEAR PROGRESS (2x2)
    Component {
        id: compProgress
        Rectangle {
            id: progCard
            radius: 32; color: root.cardBg
            readonly property color barCol: root.variant === "day_prog" ? root.blueAcc : (root.variant === "month_prog" ? root.redAcc : root.cyanAcc)
            readonly property string headTxt: root.variant === "day_prog" ? "Today" : (root.variant === "month_prog" ? root.mFull[root.nowDate.getMonth()] : ("Year " + root.nowDate.getFullYear()))
            readonly property string bigTxt: root.variant === "day_prog" ? root.dayRemaining() : (root.variant === "month_prog" ? (root.monthProgress().pct + "%") : (root.yearProgress().pct + "%"))
            readonly property string subTxt: root.variant === "day_prog" ? "REMAINING" : (root.variant === "month_prog" ? (root.monthProgress().rem + " DAYS REMAINING") : (root.yearProgress().rem + " DAYS REMAINING"))
            readonly property real progVal: root.variant === "day_prog" ? root.dayProgress() : (root.variant === "month_prog" ? root.monthProgress().prog : root.yearProgress().prog)

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 18; spacing: 6
                Text { textFormat: Text.PlainText; text: progCard.headTxt; color: progCard.barCol; font.family: "sans-serif"; font.pixelSize: 17; font.bold: true }
                Item { Layout.fillHeight: true }
                Text { textFormat: Text.PlainText; text: progCard.bigTxt; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
                Text { textFormat: Text.PlainText; text: progCard.subTxt; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 9; font.bold: true }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 22; radius: 11
                    color: Qt.alpha(root.fgMain, 0.1)
                    Rectangle {
                        width: Math.max(22, parent.width * Math.min(1.0, progCard.progVal))
                        height: parent.height; radius: 11; color: progCard.barCol
                    }
                }
            }
        }
    }

    // 11. CALENDAR MONTH (4x2)
    Component {
        id: compCalMonth
        Rectangle {
            radius: 32; color: root.cardBg
            RowLayout {
                anchors.fill: parent; anchors.margins: 16; spacing: 14
                ColumnLayout {
                    Layout.preferredWidth: 118; Layout.fillHeight: true
                    Item { Layout.fillHeight: true }
                    Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: String(root.dayNum); color: root.redAcc; font.family: "sans-serif"; font.pixelSize: 52; font.bold: true }
                    Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                    Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: root.mFull[root.nowDate.getMonth()] + " " + root.nowDate.getFullYear(); color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                    Item { Layout.fillHeight: true }
                }
                GridLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; columns: 7; rowSpacing: 1; columnSpacing: 1
                    Repeater {
                        model: root.weekLetters
                        delegate: Text { required property string modelData; required property int index; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: modelData; color: index === 6 ? root.redAcc : root.fgMain; font.family: "sans-serif"; font.pixelSize: 9; font.bold: true }
                    }
                    Repeater {
                        model: root.buildMonthCells()
                        delegate: Item {
                            required property var modelData; Layout.fillWidth: true; Layout.preferredHeight: 18
                            Rectangle { visible: parent.modelData.isToday; anchors.centerIn: parent; width: 17; height: 17; radius: 5; color: root.redAcc }
                            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: parent.modelData.day; color: parent.modelData.isToday ? root.onAccent(root.redAcc) : (parent.modelData.isSun ? root.redAcc : root.fgMain); font.family: "sans-serif"; font.pixelSize: 9; font.bold: parent.modelData.isToday }
                        }
                    }
                }
            }
        }
    }

    // 12. CALENDAR MINI (1x1)
    Component {
        id: compCalMini
        Rectangle {
            radius: 28; color: root.cardBg
            Column {
                anchors.centerIn: parent; spacing: -2
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: String(root.dayNum); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 32; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.wUpper[root.nowDate.getDay()]; color: root.blueAcc; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
            }
        }
    }

    // 13. DAY OVAL (2x1)
    Component {
        id: compDayOval
        Rectangle {
            radius: 28; color: root.cardBg
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
        }
    }

    // 14. DATE OVAL (2x1)
    Component {
        id: compDateOval
        Rectangle {
            radius: 42; color: root.cardBg
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 16; spacing: 10
                Rectangle {
                    Layout.preferredWidth: 56; Layout.preferredHeight: 56; radius: 28; color: root.blueAcc
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: String(root.dayNum); color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
                }
                Column {
                    spacing: 0
                    Text { textFormat: Text.PlainText; text: root.mUpper[root.nowDate.getMonth()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                    Text { textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()]; color: root.blueAcc; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                }
            }
        }
    }

    // 15. DATE OVAL 2 (2x1)
    Component {
        id: compDateOval2
        Rectangle {
            radius: 28; color: root.cardBg
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.dayNum + " " + root.mUpper[root.nowDate.getMonth()] + " " + root.nowDate.getFullYear(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 20; font.bold: true }
        }
    }

    // 16. EVENT CALENDAR (4x2)
    Component {
        id: compEventCal
        Rectangle {
            radius: 32; color: root.cardBg
            RowLayout {
                anchors.fill: parent; anchors.margins: 14; spacing: 14
                GridLayout {
                    Layout.preferredWidth: 158; Layout.fillHeight: true; columns: 7; rowSpacing: 1; columnSpacing: 1
                    Repeater {
                        model: root.weekLetters
                        delegate: Text { required property string modelData; required property int index; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: modelData; color: index === 6 ? root.blueAcc : root.fgMain; font.family: "sans-serif"; font.pixelSize: 9; font.bold: true }
                    }
                    Repeater {
                        model: root.buildMonthCells()
                        delegate: Item {
                            required property var modelData; Layout.fillWidth: true; Layout.preferredHeight: 19
                            Rectangle { visible: parent.modelData.isToday; anchors.centerIn: parent; width: 17; height: 17; radius: 6; color: root.blueAcc }
                            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: parent.modelData.day; color: parent.modelData.isToday ? root.onAccent(root.blueAcc) : (parent.modelData.isSun ? root.blueAcc : root.fgMain); font.family: "sans-serif"; font.pixelSize: 9; font.bold: parent.modelData.isToday }
                        }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        Text { textFormat: Text.PlainText; text: root.dayNum + " " + root.mUpper[root.nowDate.getMonth()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 13; color: Qt.alpha(root.fgMain, 0.12)
                            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "+"; color: root.fgMain; font.pixelSize: 16; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.addRequested() }
                        }
                    }
                    Column {
                        Layout.fillWidth: true; Layout.fillHeight: true; spacing: 4
                        Text { visible: !root.reminders || root.reminders.length === 0; textFormat: Text.PlainText; text: "| No events. Enjoy your day!"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                        Repeater {
                            model: root.reminders ? root.reminders.slice(0, 4) : []
                            delegate: RowLayout {
                                required property var modelData; width: parent.width; spacing: 6
                                Rectangle { Layout.preferredWidth: 4; Layout.preferredHeight: 12; radius: 2; color: root.blueAcc }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: parent.modelData.title; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 11; font.strikeout: !!parent.modelData.done }
                            }
                        }
                    }
                }
            }
        }
    }

    // 17. CALENDAR LARGE (4x2)
    Component {
        id: compCalLarge
        ColumnLayout {
            spacing: 8
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
                Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 24; color: root.cardBg; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.hmStr; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 32; font.bold: true } }
                Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 24; color: root.cardBg; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.wUpper[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 32; font.bold: true } }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 74; radius: 24; color: root.blueAcc
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.dayNum + " " + root.mFull[root.nowDate.getMonth()].toUpperCase() + " " + root.nowDate.getFullYear(); color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
            }
        }
    }

    // 18. CALENDAR BAR (4x1/4x2)
    Component {
        id: compCalBar
        RowLayout {
            spacing: 8
            Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 26; color: root.cardBg; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.hmStr; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true } }
            Rectangle { Layout.preferredWidth: 82; Layout.fillHeight: true; radius: 26; color: root.blueAcc; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.wUpper[root.nowDate.getDay()]; color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true } }
            Rectangle { Layout.preferredWidth: 82; Layout.fillHeight: true; radius: 26; color: root.cyanAcc; Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: String(root.dayNum); color: root.onAccent(root.cyanAcc); font.family: "sans-serif"; font.pixelSize: 26; font.bold: true } }
        }
    }

    // 19. CALENDAR BAR 2 (4x1/4x2)
    Component {
        id: compCalBar2
        Rectangle {
            radius: 30; color: root.cardBg
            RowLayout {
                anchors.fill: parent; spacing: 0
                Column {
                    Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; spacing: 2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.wFull[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.PlainText; text: root.mFull[root.nowDate.getMonth()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                }
                Rectangle {
                    Layout.preferredWidth: 108; Layout.fillHeight: true; radius: 30; color: root.redAcc
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: String(root.dayNum); color: root.onAccent(root.redAcc); font.family: "sans-serif"; font.pixelSize: 32; font.bold: true }
                }
            }
        }
    }
}
