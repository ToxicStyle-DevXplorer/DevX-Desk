import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: root

    property string sizeMode: "2x2"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property date nowDate: new Date()

    readonly property bool useLight: styleMode === "light" || (styleMode === "auto" && !Theme.uiIsDark)
    readonly property color _bgColRaw: styleMode === "light" ? "#fafafb"
                                 : (styleMode === "dark" ? "#1c1e24" : Qt.rgba(Theme.uiCard.r, Theme.uiCard.g, Theme.uiCard.b, 1.0))
    readonly property color bgCol: root.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgColRaw.r, _bgColRaw.g, _bgColRaw.b, root.surfaceOpacity)
    readonly property color fgPrimary: useLight ? "#111318" : (styleMode === "dark" ? "#f9fafb" : Theme.uiText)
    readonly property color tickCol: useLight ? "#9ca3af" : Theme.uiTextDim

    implicitWidth: 178
    implicitHeight: sizeMode === "2x1" ? 84 : 178

    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: { root.nowDate = new Date(); dial2x1.requestPaint(); dial2x2.requestPaint() }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.sizeMode === "2x1" ? 42 : width / 2
        color: root.bgCol
        border.width: 1
        border.color: root.useLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.alpha(Theme.uiText, 0.09)

        // 2X1: Мини-циферблат слева + дата и время справа
        RowLayout {
            visible: root.sizeMode === "2x1"
            anchors.fill: parent
            anchors.leftMargin: 12; anchors.rightMargin: 16; spacing: 12

            Canvas {
                id: dial2x1
                Layout.preferredWidth: 58; Layout.preferredHeight: 58
                antialiasing: true
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var cx = width / 2, cy = height / 2, r = Math.min(width, height) / 2 - 2
                    for (var i = 0; i < 60; i++) {
                        var a = (i * 6 - 90) * Math.PI / 180
                        var maj = (i % 5 === 0)
                        ctx.beginPath(); ctx.lineWidth = maj ? 1.5 : 0.8; ctx.lineCap = "round"
                        ctx.strokeStyle = maj ? root.fgPrimary : root.tickCol
                        ctx.moveTo(cx + Math.cos(a) * (r - (maj ? 5 : 2.5)), cy + Math.sin(a) * (r - (maj ? 5 : 2.5)))
                        ctx.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r); ctx.stroke()
                    }
                    var d = root.nowDate
                    var secA = (d.getSeconds() * 6 - 90) * Math.PI / 180
                    var minA = ((d.getMinutes() + d.getSeconds() / 60) * 6 - 90) * Math.PI / 180
                    var hrA = (((d.getHours() % 12) + d.getMinutes() / 60) * 30 - 90) * Math.PI / 180
                    ctx.lineCap = "round"; ctx.strokeStyle = root.fgPrimary
                    ctx.lineWidth = 2.4; ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(hrA) * r * 0.5, cy + Math.sin(hrA) * r * 0.5); ctx.stroke()
                    ctx.lineWidth = 1.8; ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(minA) * r * 0.72, cy + Math.sin(minA) * r * 0.72); ctx.stroke()
                    ctx.strokeStyle = "#dc2626"; ctx.lineWidth = 1.0
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(secA) * r * 0.82, cy + Math.sin(secA) * r * 0.82); ctx.stroke()
                }
            }

            Column {
                Layout.fillWidth: true; spacing: 1
                readonly property var wd: ["вс,", "пн,", "вт,", "ср,", "чт,", "пт,", "сб,"]
                readonly property var mo: ["янв.", "фев.", "мар.", "апр.", "мая", "июн.", "июл.", "авг.", "сен.", "окт.", "ноя.", "дек."]
                Text {
                    text: parent.wd[root.nowDate.getDay()] + " " + root.nowDate.getDate() + " " + parent.mo[root.nowDate.getMonth()]
                    color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true
                }
                Text {
                    text: String(root.nowDate.getHours()).padStart(2, "0") + ":" + String(root.nowDate.getMinutes()).padStart(2, "0")
                    color: root.tickCol; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true
                }
            }
        }

        // 2X2: Большой круглый циферблат
        Canvas {
            id: dial2x2
            visible: root.sizeMode === "2x2"
            anchors.fill: parent; anchors.margins: 6
            antialiasing: true
            onWidthChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.reset()
                var cx = width / 2, cy = height / 2, r = Math.min(width, height) / 2 - 4
                for (var i = 0; i < 60; i++) {
                    var a = (i * 6 - 90) * Math.PI / 180
                    var maj = (i % 5 === 0)
                    ctx.beginPath(); ctx.lineWidth = maj ? 2.2 : 1.0; ctx.lineCap = "round"
                    ctx.strokeStyle = maj ? root.fgPrimary : root.tickCol
                    ctx.moveTo(cx + Math.cos(a) * (r - (maj ? r * 0.12 : r * 0.06)), cy + Math.sin(a) * (r - (maj ? r * 0.12 : r * 0.06)))
                    ctx.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r); ctx.stroke()
                }
                var d = root.nowDate
                var secA = (d.getSeconds() * 6 - 90) * Math.PI / 180
                var minA = ((d.getMinutes() + d.getSeconds() / 60) * 6 - 90) * Math.PI / 180
                var hrA = (((d.getHours() % 12) + d.getMinutes() / 60) * 30 - 90) * Math.PI / 180
                ctx.lineCap = "round"; ctx.strokeStyle = root.fgPrimary
                ctx.lineWidth = 4.5; ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(hrA) * r * 0.5, cy + Math.sin(hrA) * r * 0.5); ctx.stroke()
                ctx.lineWidth = 3.2; ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(minA) * r * 0.72, cy + Math.sin(minA) * r * 0.72); ctx.stroke()
                ctx.strokeStyle = "#dc2626"; ctx.lineWidth = 1.5
                ctx.beginPath(); ctx.moveTo(cx - Math.cos(secA) * r * 0.15, cy - Math.sin(secA) * r * 0.15); ctx.lineTo(cx + Math.cos(secA) * r * 0.82, cy + Math.sin(secA) * r * 0.82); ctx.stroke()
                ctx.beginPath(); ctx.arc(cx, cy, 3.5, 0, Math.PI * 2); ctx.fillStyle = "#dc2626"; ctx.fill()
            }
        }
    }
}
