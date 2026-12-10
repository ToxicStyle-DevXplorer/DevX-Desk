import QtQuick
import QtQuick.Layouts
import "../../theme"

Item {
    id: root

    property string sizeMode: "2x2" // "2x1", "2x2"
    property string styleMode: "auto"
    property real surfaceOpacity: 0.92
    property date nowDate: new Date()

    readonly property bool useLight: styleMode === "light"
    readonly property color bgCol: styleMode === "light" ? Qt.rgba(0.98, 0.98, 0.99, surfaceOpacity)
                                 : (styleMode === "dark" ? Qt.rgba(0.11, 0.12, 0.14, surfaceOpacity) : Qt.alpha(Theme.bgElevated, surfaceOpacity))
    readonly property color fgPrimary: useLight ? "#111318" : Theme.textPrimary
    readonly property color tickCol: useLight ? "#9ca3af" : Theme.textSecondary

    implicitWidth: 178
    implicitHeight: sizeMode === "2x1" ? 84 : 178

    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: { root.nowDate = new Date(); dial.requestPaint() }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.sizeMode === "2x1" ? 42 : width / 2
        color: root.bgCol
        border.width: 1
        border.color: root.useLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.alpha(Theme.textPrimary, 0.09)

        RowLayout {
            anchors.fill: parent
            anchors.margins: root.sizeMode === "2x1" ? 12 : 6
            spacing: 12

            Canvas {
                id: dial
                Layout.preferredWidth: root.sizeMode === "2x1" ? 60 : parent.width
                Layout.preferredHeight: root.sizeMode === "2x1" ? 60 : parent.height
                Layout.alignment: Qt.AlignCenter
                antialiasing: true
                onWidthChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    var cx = width / 2, cy = height / 2, r = Math.min(width, height) / 2 - 4

                    for (var i = 0; i < 60; i++) {
                        var a = (i * 6 - 90) * Math.PI / 180
                        var isMajor = (i % 5 === 0)
                        var len = isMajor ? r * 0.12 : r * 0.06
                        ctx.beginPath()
                        ctx.lineWidth = isMajor ? Math.max(1.5, width * 0.018) : Math.max(1, width * 0.008)
                        ctx.lineCap = "round"
                        ctx.strokeStyle = isMajor ? root.fgPrimary : root.tickCol
                        ctx.moveTo(cx + Math.cos(a) * (r - len), cy + Math.sin(a) * (r - len))
                        ctx.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r)
                        ctx.stroke()
                    }

                    var d = root.nowDate
                    var secA = (d.getSeconds() * 6 - 90) * Math.PI / 180
                    var minA = ((d.getMinutes() + d.getSeconds() / 60) * 6 - 90) * Math.PI / 180
                    var hrA = (((d.getHours() % 12) + d.getMinutes() / 60) * 30 - 90) * Math.PI / 180

                    ctx.lineCap = "round"
                    ctx.strokeStyle = root.fgPrimary
                    ctx.lineWidth = Math.max(2.5, width * 0.036)
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(hrA) * r * 0.5, cy + Math.sin(hrA) * r * 0.5); ctx.stroke()

                    ctx.lineWidth = Math.max(2, width * 0.026)
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(minA) * r * 0.72, cy + Math.sin(minA) * r * 0.72); ctx.stroke()

                    ctx.strokeStyle = "#dc2626"
                    ctx.lineWidth = Math.max(1, width * 0.012)
                    ctx.beginPath(); ctx.moveTo(cx - Math.cos(secA) * r * 0.15, cy - Math.sin(secA) * r * 0.15); ctx.lineTo(cx + Math.cos(secA) * r * 0.82, cy + Math.sin(secA) * r * 0.82); ctx.stroke()

                    ctx.beginPath(); ctx.arc(cx, cy, Math.max(2, width * 0.025), 0, Math.PI * 2); ctx.fillStyle = "#dc2626"; ctx.fill()
                }
            }

            ColumnLayout {
                visible: root.sizeMode === "2x1"
                Layout.fillWidth: true; spacing: 0
                readonly property var wd: ["вс,", "пн,", "вт,", "ср,", "чт,", "пт,", "сб,"]
                readonly property var mo: ["янв.", "фев.", "мар.", "апр.", "мая", "июн.", "июл.", "авг.", "сен.", "окт.", "ноя.", "дек."]
                Text { text: wd[root.nowDate.getDay()]; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                Text { text: root.nowDate.getDate() + " " + mo[root.nowDate.getMonth()]; color: root.fgPrimary; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
            }
        }
    }
}
