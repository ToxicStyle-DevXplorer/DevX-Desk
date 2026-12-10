import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: root

    property string variant: "date_big"
    property string styleMode: "auto"
    property real surfaceOpacity: 0.94
    property var reminders: []
    signal addRequested()

    property date nowDate: new Date()

    Timer {
        interval: 10000
        running: true
        repeat: true
        onTriggered: root.nowDate = new Date()
    }

    readonly property bool useLight: styleMode !== "dark"
    readonly property color _cardBgRaw: {
        if (styleMode === "dark") return Qt.rgba(0.11, 0.12, 0.14, surfaceOpacity)
        if (styleMode === "light") return Qt.rgba(0.98, 0.98, 0.99, surfaceOpacity)
        return Qt.alpha(Theme.bgElevated, surfaceOpacity)
    }
    readonly property color cardBg: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_cardBgRaw.r, _cardBgRaw.g, _cardBgRaw.b, root.surfaceOpacity)
    readonly property color fgMain: styleMode === "dark" ? "#f9fafb" : (styleMode === "light" ? "#111318" : Theme.textPrimary)
    readonly property color fgSub: styleMode === "dark" ? "#9ca3af" : (styleMode === "light" ? "#6b7280" : Theme.textSecondary)
    readonly property color blueAcc: styleMode === "auto" ? Theme.accentPrimary : "#3b82f6"
    readonly property color redAcc: styleMode === "auto" ? Qt.lighter(Theme.accentPrimary, 1.18) : "#f43f5e"
    readonly property color cyanAcc: styleMode === "auto" ? Qt.darker(Theme.accentPrimary, 1.15) : "#06b6d4"

    readonly property bool is1x1: variant === "cal_mini"
    readonly property bool is2x1: variant === "day_oval" || variant === "date_oval" || variant === "date_oval_2"
    readonly property bool is4x2: variant === "five_days" || variant === "cal_month" || variant === "event_cal" || variant === "cal_large" || variant === "cal_bar" || variant === "cal_bar_2"

    implicitWidth: is1x1 ? 96 : (is4x2 ? 370 : 178)
    implicitHeight: is1x1 ? 96 : (is2x1 ? 84 : ((variant === "cal_bar" || variant === "cal_bar_2") ? 104 : 178))

    readonly property var mUpper: ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    readonly property var mFull: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var wUpper: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    readonly property var wFull: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    function onAccent(c) {
        var lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        return lum > 0.55 ? "#111318" : "#ffffff"
    }

    function pad2(n) { return String(n).padStart(2, "0") }
    function hhStr() { return pad2(nowDate.getHours()) }
    function mmStr() { return pad2(nowDate.getMinutes()) }
    function hmStr() { return hhStr() + ":" + mmStr() }
    function dayNum() { return nowDate.getDate() }

    function buildMonthCells() {
        const y = nowDate.getFullYear(), m = nowDate.getMonth()
        const startOffset = (new Date(y, m, 1).getDay() + 6) % 7
        const daysInMonth = new Date(y, m + 1, 0).getDate()
        let cells = []
        for (let i = 0; i < startOffset; i++) cells.push({ day: "", isSun: (i % 7 === 6), isToday: false })
        for (let d = 1; d <= daysInMonth; d++) {
            const col = (startOffset + d - 1) % 7
            cells.push({ day: String(d), isSun: col === 6, isToday: d === nowDate.getDate() })
        }
        return cells
    }

    function fiveDaysModel() {
        let arr = []
        for (let i = -2; i <= 2; i++) {
            const d = new Date(nowDate.getTime() + i * 86400000)
            arr.push({ wd: wUpper[d.getDay()], day: d.getDate(), isToday: i === 0 })
        }
        return arr
    }

    function dayRemaining() {
        const minsLeft = (23 - nowDate.getHours()) * 60 + (60 - nowDate.getMinutes())
        return Math.floor(minsLeft / 60) + "h " + (minsLeft % 60) + "m"
    }
    function dayProgress() {
        return (nowDate.getHours() * 60 + nowDate.getMinutes()) / 1440.0
    }
    function monthProgress() {
        const total = new Date(nowDate.getFullYear(), nowDate.getMonth() + 1, 0).getDate()
        return { pct: Math.round((dayNum() / total) * 100), rem: total - dayNum(), prog: dayNum() / total }
    }
    function yearProgress() {
        const start = new Date(nowDate.getFullYear(), 0, 1)
        const end = new Date(nowDate.getFullYear() + 1, 0, 1)
        const passed = Math.floor((nowDate - start) / 86400000) + 1
        const total = Math.round((end - start) / 86400000)
        return { pct: Math.round((passed / total) * 100), rem: total - passed, prog: passed / total }
    }

    // 1. DATE BIG (2x2)
    Rectangle {
        visible: root.variant === "date_big"
        anchors.fill: parent; radius: 32; color: root.cardBg
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 18
            Text { text: root.mUpper[root.nowDate.getMonth()] + " " + root.nowDate.getFullYear(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
            Item { Layout.fillHeight: true }
            Row {
                spacing: 6
                Text { anchors.baseline: sunT.baseline; text: root.dayNum(); color: root.redAcc; font.family: "sans-serif"; font.pixelSize: 54; font.bold: true }
                Text { id: sunT; text: root.wUpper[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
            }
        }
    }

    // 2. DATE TIME BOX (2x2)
    RowLayout {
        visible: root.variant === "date_time_box"
        anchors.fill: parent; spacing: 8
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; radius: 26; color: root.blueAcc
            Column {
                anchors.centerIn: parent; spacing: -6
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.hhStr(); color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 38; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.mmStr(); color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 38; font.bold: true }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true; radius: 22; color: root.cardBg
                Text { anchors.centerIn: parent; text: root.wUpper[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 24; font.bold: true }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true; radius: 22; color: root.cardBg
                Text { anchors.centerIn: parent; text: root.dayNum(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 28; font.bold: true }
            }
        }
    }

    // 3. DATE TIME BLOCK (2x2)
    ColumnLayout {
        visible: root.variant === "date_time_block"
        anchors.fill: parent; spacing: 8
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
            Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 22; color: root.cardBg; Text { anchors.centerIn: parent; text: root.hhStr(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true } }
            Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 22; color: root.cardBg; Text { anchors.centerIn: parent; text: root.mmStr(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true } }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 72; radius: 22; color: root.redAcc
            Text { anchors.centerIn: parent; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.onAccent(root.redAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
        }
    }

    // 4. DATE DOT MATRIX 2 (2x2)
    Rectangle {
        visible: root.variant === "date_dot_2"
        anchors.fill: parent; radius: 32; color: root.cardBg
        ColumnLayout {
            anchors.centerIn: parent; spacing: 2
            Text { Layout.alignment: Qt.AlignHCenter; text: root.dayNum(); color: root.blueAcc; font.family: "sans-serif"; font.pixelSize: 56; font.bold: true }
            Text { Layout.alignment: Qt.AlignHCenter; text: root.wFull[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
            Text { Layout.alignment: Qt.AlignHCenter; text: root.mFull[root.nowDate.getMonth()] + " " + root.nowDate.getFullYear(); color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
        }
    }

    // 5. DAY STACK (2x2)
    Rectangle {
        visible: root.variant === "day_stack"
        anchors.fill: parent; radius: 32; color: root.cardBg
        ColumnLayout {
            anchors.centerIn: parent; spacing: 2
            Text { Layout.alignment: Qt.AlignHCenter; text: "HAVE A GOOD"; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
            Text { Layout.alignment: Qt.AlignHCenter; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.blueAcc; opacity: 0.25; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
            Text { Layout.alignment: Qt.AlignHCenter; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.blueAcc; font.family: "sans-serif"; font.pixelSize: 20; font.bold: true }
            Text { Layout.alignment: Qt.AlignHCenter; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.blueAcc; opacity: 0.25; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
            Text { Layout.alignment: Qt.AlignHCenter; text: root.hmStr(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
        }
    }

    // 6. CALENDAR DAY (2x2)
    Rectangle {
        visible: root.variant === "cal_day"
        anchors.fill: parent; radius: 32; color: root.cardBg
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 16
            Text { Layout.alignment: Qt.AlignHCenter; text: "DATE"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
            Item { Layout.fillHeight: true }
            Row {
                Layout.alignment: Qt.AlignHCenter; spacing: 2
                Text { text: root.wUpper[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
                Text { text: root.mUpper[root.nowDate.getMonth()]; color: root.redAcc; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true }
            }
            Item { Layout.fillHeight: true }
            Text { Layout.alignment: Qt.AlignHCenter; text: root.dayNum(); color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
        }
    }

    // 7. DATE SLASH (2x2)
    Rectangle {
        visible: root.variant === "date_slash"
        anchors.fill: parent; radius: 32; color: root.cardBg
        Text {
            anchors.centerIn: parent; anchors.verticalCenterOffset: -12
            text: root.dayNum()
            color: root.blueAcc; opacity: 0.65
            font.family: "sans-serif"; font.pixelSize: 82; font.bold: true
        }
        Column {
            anchors.centerIn: parent; anchors.verticalCenterOffset: 24; spacing: 1
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "TODAY IS " + root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 11; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.hmStr(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
        }
    }

    // 8. FLIP DATE (2x2)
    Rectangle {
        visible: root.variant === "flip_date"
        anchors.fill: parent; radius: 32; color: root.cardBg
        ColumnLayout {
            anchors.centerIn: parent; spacing: 10
            Text { Layout.alignment: Qt.AlignHCenter; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
            Row {
                Layout.alignment: Qt.AlignHCenter; spacing: 8
                Rectangle {
                    width: 56; height: 56; radius: 14
                    gradient: Gradient { GradientStop { position: 0.0; color: root.blueAcc } GradientStop { position: 1.0; color: Qt.lighter(root.blueAcc, 1.35) } }
                    Text { anchors.centerIn: parent; text: root.hhStr(); color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 26; font.bold: true }
                }
                Rectangle {
                    width: 56; height: 56; radius: 14
                    gradient: Gradient { GradientStop { position: 0.0; color: root.blueAcc } GradientStop { position: 1.0; color: Qt.lighter(root.blueAcc, 1.35) } }
                    Text { anchors.centerIn: parent; text: root.mmStr(); color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 26; font.bold: true }
                }
            }
            Text { Layout.alignment: Qt.AlignHCenter; text: root.dayNum() + " " + root.mUpper[root.nowDate.getMonth()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 12; font.bold: true }
        }
    }

    // 9. 5 DAYS CALENDAR (4x2)
    Rectangle {
        visible: root.variant === "five_days"
        anchors.fill: parent; radius: 32; color: root.cardBg
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 18; spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Text { text: root.mFull[root.nowDate.getMonth()] + " " + root.nowDate.getFullYear(); color: root.blueAcc; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                Item { Layout.fillWidth: true }
                Text { text: root.hmStr(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
            }
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
                Repeater {
                    model: root.fiveDaysModel()
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 14
                        color: modelData.isToday ? root.blueAcc : Qt.alpha(root.fgMain, 0.06)
                        Column {
                            anchors.centerIn: parent; spacing: 4
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.wd; color: modelData.isToday ? root.onAccent(root.blueAcc) : root.fgSub; font.family: "sans-serif"; font.pixelSize: 10; font.bold: true }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.day; color: modelData.isToday ? root.onAccent(root.blueAcc) : root.fgMain; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                        }
                    }
                }
            }
        }
    }

    // 10. DAY / MONTH / YEAR PROGRESS (2x2)
    Rectangle {
        visible: root.variant === "day_prog" || root.variant === "month_prog" || root.variant === "year_prog"
        anchors.fill: parent; radius: 32; color: root.cardBg
        readonly property color barCol: root.variant === "day_prog" ? root.blueAcc : (root.variant === "month_prog" ? root.redAcc : root.cyanAcc)
        readonly property string headTxt: root.variant === "day_prog" ? "Today" : (root.variant === "month_prog" ? root.mFull[root.nowDate.getMonth()] : ("Year " + root.nowDate.getFullYear()))
        readonly property string bigTxt: root.variant === "day_prog" ? root.dayRemaining() : (root.variant === "month_prog" ? (root.monthProgress().pct + "%") : (root.yearProgress().pct + "%"))
        readonly property string subTxt: root.variant === "day_prog" ? "REMAINING" : (root.variant === "month_prog" ? (root.monthProgress().rem + " DAYS REMAINING") : (root.yearProgress().rem + " DAYS REMAINING"))
        readonly property real progVal: root.variant === "day_prog" ? root.dayProgress() : (root.variant === "month_prog" ? root.monthProgress().prog : root.yearProgress().prog)

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 18; spacing: 6
            Text { text: parent.parent.headTxt; color: parent.parent.barCol; font.family: "sans-serif"; font.pixelSize: 17; font.bold: true }
            Item { Layout.fillHeight: true }
            Text { text: parent.parent.bigTxt; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
            Text { text: parent.parent.subTxt; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 9; font.bold: true }
            Rectangle {
                Layout.fillWidth: true; height: 22; radius: 11
                color: Qt.alpha(root.fgMain, 0.1)
                Rectangle {
                    width: Math.max(22, parent.width * Math.min(1.0, parent.parent.parent.progVal))
                    height: parent.height; radius: 11; color: parent.parent.parent.barCol
                }
            }
        }
    }

    // 11. CALENDAR MONTH (4x2)
    Rectangle {
        visible: root.variant === "cal_month"
        anchors.fill: parent; radius: 32; color: root.cardBg
        RowLayout {
            anchors.fill: parent; anchors.margins: 16; spacing: 14
            ColumnLayout {
                Layout.preferredWidth: 118; Layout.fillHeight: true
                Item { Layout.fillHeight: true }
                Text { Layout.alignment: Qt.AlignHCenter; text: root.dayNum(); color: root.redAcc; font.family: "sans-serif"; font.pixelSize: 52; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; text: root.wFull[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; text: root.mFull[root.nowDate.getMonth()] + " " + root.nowDate.getFullYear(); color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                Item { Layout.fillHeight: true }
            }
            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; columns: 7; rowSpacing: 1; columnSpacing: 1
                Repeater {
                    model: ["M", "T", "W", "T", "F", "S", "S"]
                    delegate: Text { required property string modelData; required property int index; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: modelData; color: index === 6 ? root.redAcc : root.fgMain; font.family: "sans-serif"; font.pixelSize: 9; font.bold: true }
                }
                Repeater {
                    model: root.buildMonthCells()
                    delegate: Item {
                        required property var modelData; Layout.fillWidth: true; Layout.preferredHeight: 18
                        Rectangle { visible: modelData.isToday; anchors.centerIn: parent; width: 17; height: 17; radius: 5; color: root.redAcc }
                        Text { anchors.centerIn: parent; text: modelData.day; color: modelData.isToday ? root.onAccent(root.blueAcc) : (modelData.isSun ? root.redAcc : root.fgMain); font.family: "sans-serif"; font.pixelSize: 9; font.bold: modelData.isToday }
                    }
                }
            }
        }
    }

    // 12. CALENDAR MINI (1x1)
    Rectangle {
        visible: root.variant === "cal_mini"
        anchors.fill: parent; radius: 28; color: root.cardBg
        Column {
            anchors.centerIn: parent; spacing: -2
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dayNum(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 32; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.wUpper[root.nowDate.getDay()]; color: root.blueAcc; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
        }
    }

    // 13. DAY OVAL (2x1)
    Rectangle {
        visible: root.variant === "day_oval"
        anchors.fill: parent; radius: 28; color: root.cardBg
        Text { anchors.centerIn: parent; text: root.wFull[root.nowDate.getDay()].toUpperCase(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
    }

    // 14. DATE OVAL (2x1)
    Rectangle {
        visible: root.variant === "date_oval"
        anchors.fill: parent; radius: 42; color: root.cardBg
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 16; spacing: 10
            Rectangle {
                width: 56; height: 56; radius: 28; color: root.blueAcc
                Text { anchors.centerIn: parent; text: root.dayNum(); color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
            }
            Column {
                spacing: 0
                Text { text: root.mUpper[root.nowDate.getMonth()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                Text { text: root.wFull[root.nowDate.getDay()]; color: root.blueAcc; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
            }
        }
    }

    // 15. DATE OVAL 2 (2x1)
    Rectangle {
        visible: root.variant === "date_oval_2"
        anchors.fill: parent; radius: 28; color: root.cardBg
        Text { anchors.centerIn: parent; text: root.dayNum() + " " + root.mUpper[root.nowDate.getMonth()] + " " + root.nowDate.getFullYear(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 20; font.bold: true }
    }

    // 16. EVENT CALENDAR (4x2)
    Rectangle {
        visible: root.variant === "event_cal"
        anchors.fill: parent; radius: 32; color: root.cardBg
        RowLayout {
            anchors.fill: parent; anchors.margins: 14; spacing: 14
            GridLayout {
                Layout.preferredWidth: 158; Layout.fillHeight: true; columns: 7; rowSpacing: 1; columnSpacing: 1
                Repeater {
                    model: ["M", "T", "W", "T", "F", "S", "S"]
                    delegate: Text { required property string modelData; required property int index; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: modelData; color: index === 6 ? root.blueAcc : root.fgMain; font.family: "sans-serif"; font.pixelSize: 9; font.bold: true }
                }
                Repeater {
                    model: root.buildMonthCells()
                    delegate: Item {
                        required property var modelData; Layout.fillWidth: true; Layout.preferredHeight: 19
                        Rectangle { visible: modelData.isToday; anchors.centerIn: parent; width: 17; height: 17; radius: 6; color: root.blueAcc }
                        Text { anchors.centerIn: parent; text: modelData.day; color: modelData.isToday ? root.onAccent(root.blueAcc) : (modelData.isSun ? root.blueAcc : root.fgMain); font.family: "sans-serif"; font.pixelSize: 9; font.bold: modelData.isToday }
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: root.dayNum() + " " + root.mUpper[root.nowDate.getMonth()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        width: 26; height: 26; radius: 13; color: Qt.alpha(root.fgMain, 0.12)
                        Text { anchors.centerIn: parent; text: "+"; color: root.fgMain; font.pixelSize: 16; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.addRequested() }
                    }
                }
                Column {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 4
                    Text { visible: !root.reminders || root.reminders.length === 0; text: "| No events. Enjoy your day!"; color: root.fgSub; font.family: "sans-serif"; font.pixelSize: 11 }
                    Repeater {
                        model: root.reminders ? root.reminders.slice(0, 4) : []
                        delegate: RowLayout {
                            required property var modelData; width: parent.width; spacing: 6
                            Rectangle { width: 3.5; height: 12; radius: 2; color: root.blueAcc }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.title; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 11; font.strikeout: !!modelData.done }
                        }
                    }
                }
            }
        }
    }

    // 17. CALENDAR LARGE (4x2)
    ColumnLayout {
        visible: root.variant === "cal_large"
        anchors.fill: parent; spacing: 8
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
            Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 24; color: root.cardBg; Text { anchors.centerIn: parent; text: root.hmStr(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 32; font.bold: true } }
            Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 24; color: root.cardBg; Text { anchors.centerIn: parent; text: root.wUpper[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 32; font.bold: true } }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 74; radius: 24; color: root.blueAcc
            Text { anchors.centerIn: parent; text: root.dayNum() + " " + root.mFull[root.nowDate.getMonth()].toUpperCase() + " " + root.nowDate.getFullYear(); color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
        }
    }

    // 18. CALENDAR BAR (4x1/4x2)
    RowLayout {
        visible: root.variant === "cal_bar"
        anchors.fill: parent; spacing: 8
        Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 26; color: root.cardBg; Text { anchors.centerIn: parent; text: root.hmStr(); color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 30; font.bold: true } }
        Rectangle { Layout.preferredWidth: 82; Layout.fillHeight: true; radius: 26; color: root.blueAcc; Text { anchors.centerIn: parent; text: root.wUpper[root.nowDate.getDay()]; color: root.onAccent(root.blueAcc); font.family: "sans-serif"; font.pixelSize: 22; font.bold: true } }
        Rectangle { Layout.preferredWidth: 82; Layout.fillHeight: true; radius: 26; color: root.cyanAcc; Text { anchors.centerIn: parent; text: root.dayNum(); color: root.onAccent(root.cyanAcc); font.family: "sans-serif"; font.pixelSize: 26; font.bold: true } }
    }

    // 19. CALENDAR BAR 2 (4x1/4x2)
    Rectangle {
        visible: root.variant === "cal_bar_2"
        anchors.fill: parent; radius: 30; color: root.cardBg
        RowLayout {
            anchors.fill: parent; spacing: 0
            Column {
                Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.wFull[root.nowDate.getDay()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 18; font.bold: true }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.mFull[root.nowDate.getMonth()]; color: root.fgMain; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
            }
            Rectangle {
                Layout.preferredWidth: 108; Layout.fillHeight: true; radius: 30; color: root.redAcc
                Text { anchors.centerIn: parent; text: root.dayNum(); color: root.onAccent(root.redAcc); font.family: "sans-serif"; font.pixelSize: 32; font.bold: true }
            }
        }
    }
}
