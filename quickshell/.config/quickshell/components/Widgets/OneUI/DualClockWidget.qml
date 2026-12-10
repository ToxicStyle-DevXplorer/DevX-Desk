import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: card

    property string sizeMode: "4x2"
    property string styleMode: "auto"
    property real surfaceOpacity: 0.94

    property string city1: "Ташкент"
    property int offset1: 5
    property string city2: "Лондон"
    property int offset2: 0

    property date nowUtc: new Date()

    readonly property int wRadius: (sizeMode === "2x1" || sizeMode === "4x1") ? Math.round(height / 2) : 32
    implicitWidth: (sizeMode === "4x1" || sizeMode === "4x2") ? 370 : 178
    implicitHeight: (sizeMode === "2x1" || sizeMode === "4x1") ? 84 : 178

    Timer {
        interval: 10000; running: true; repeat: true
        onTriggered: card.nowUtc = new Date()
    }

    function timeInOffset(offHours) {
        const utcMs = nowUtc.getTime() + nowUtc.getTimezoneOffset() * 60000
        return new Date(utcMs + offHours * 3600000)
    }

    function onAccent(c) {
        var lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        return lum > 0.55 ? "#111318" : "#ffffff"
    }

    function fmtHm(d) {
        return String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0")
    }

    function fmtDate(d) {
        const wd = ["вс", "пн", "вт", "ср", "чт", "пт", "сб"]
        const mo = ["янв.", "фев.", "мар.", "апр.", "мая", "июн.", "июл.", "авг.", "сен.", "окт.", "ноя.", "дек."]
        return wd[d.getDay()] + ", " + d.getDate() + " " + mo[d.getMonth()]
    }

    readonly property color leftBg: styleMode === "auto" ? Qt.alpha(Theme.bgElevated, surfaceOpacity) : (styleMode === "dark" ? Qt.rgba(0.12, 0.13, 0.16, surfaceOpacity) : Qt.rgba(0.98, 0.98, 0.99, surfaceOpacity))
    readonly property color leftFg: styleMode === "auto" ? Theme.textPrimary : (styleMode === "dark" ? "#f9fafb" : "#111318")
    readonly property color rightBg: styleMode === "auto" ? Qt.alpha(Theme.accentPrimary, surfaceOpacity) : Qt.rgba(0.41, 0.35, 0.78, surfaceOpacity)
    readonly property color rightFg: onAccent(rightBg)

    Canvas {
        id: bgCanvas
        anchors.fill: parent
        antialiasing: true
        property color c1: card.leftBg
        property color c2: card.rightBg
        property bool verticalSplit: card.sizeMode === "2x2"
        property int r: card.wRadius
        onC1Changed: requestPaint()
        onC2Changed: requestPaint()
        onVerticalSplitChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.save()
            ctx.beginPath()
            ctx.roundedRect(0, 0, width, height, r, r)
            ctx.clip()
            if (verticalSplit) {
                ctx.fillStyle = c1
                ctx.fillRect(0, 0, width, height / 2)
                ctx.fillStyle = c2
                ctx.fillRect(0, height / 2, width, height / 2)
            } else {
                ctx.fillStyle = c1
                ctx.fillRect(0, 0, width / 2, height)
                ctx.fillStyle = c2
                ctx.fillRect(width / 2, 0, width / 2, height)
            }
            ctx.restore()
        }
    }

    GridLayout {
        anchors.fill: parent
        columns: (card.sizeMode === "2x2") ? 1 : 2
        rows: (card.sizeMode === "2x2") ? 2 : 1
        columnSpacing: 0
        rowSpacing: 0

        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            ColumnLayout {
                anchors.centerIn: parent; spacing: 2
                Text { Layout.alignment: Qt.AlignHCenter; text: card.city1; color: card.leftFg; font.family: "sans-serif"; font.pixelSize: card.sizeMode === "2x1" ? 11 : 13; font.bold: true }
                Text { visible: card.sizeMode === "4x2"; Layout.alignment: Qt.AlignHCenter; text: card.fmtDate(card.timeInOffset(card.offset1)); color: card.leftFg; opacity: 0.7; font.family: "sans-serif"; font.pixelSize: 11 }
                Text { Layout.alignment: Qt.AlignHCenter; text: card.fmtHm(card.timeInOffset(card.offset1)); color: card.leftFg; font.family: "sans-serif"; font.pixelSize: card.sizeMode === "4x2" ? 30 : (card.sizeMode === "2x1" ? 18 : 24); font.bold: true }
                Text { visible: card.sizeMode === "4x1"; Layout.alignment: Qt.AlignHCenter; text: card.fmtDate(card.timeInOffset(card.offset1)); color: card.leftFg; opacity: 0.7; font.family: "sans-serif"; font.pixelSize: 10 }
            }
        }

        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            ColumnLayout {
                anchors.centerIn: parent; spacing: 2
                Text { Layout.alignment: Qt.AlignHCenter; text: card.city2; color: card.rightFg; font.family: "sans-serif"; font.pixelSize: card.sizeMode === "2x1" ? 11 : 13; font.bold: true }
                Text { visible: card.sizeMode === "4x2"; Layout.alignment: Qt.AlignHCenter; text: card.fmtDate(card.timeInOffset(card.offset2)); color: card.rightFg; opacity: 0.85; font.family: "sans-serif"; font.pixelSize: 11 }
                Text { Layout.alignment: Qt.AlignHCenter; text: card.fmtHm(card.timeInOffset(card.offset2)); color: card.rightFg; font.family: "sans-serif"; font.pixelSize: card.sizeMode === "4x2" ? 30 : (card.sizeMode === "2x1" ? 18 : 24); font.bold: true }
                Text { visible: card.sizeMode === "4x1"; Layout.alignment: Qt.AlignHCenter; text: card.fmtDate(card.timeInOffset(card.offset2)); color: card.rightFg; opacity: 0.85; font.family: "sans-serif"; font.pixelSize: 10 }
            }
        }
    }
}
