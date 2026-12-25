pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../theme"

Item {
    id: card

    property string styleMode: "auto"
    property real surfaceOpacity: 0.94
    property bool previewMode: false
    property string city1: "Tashkent"
    property int offset1: 5
    property string city2: "London"
    property int offset2: 0
    property date nowUtc: new Date()

    implicitWidth: 370
    implicitHeight: 178

    Timer {
        interval: 1000
        running: !card.previewMode
        repeat: true
        onTriggered: { card.nowUtc = new Date(); dial1.requestPaint(); dial2.requestPaint() }
    }

    function timeInOffset(offHours) {
        var utcMs = nowUtc.getTime() + nowUtc.getTimezoneOffset() * 60000
        return new Date(utcMs + offHours * 3600000)
    }

    function onAccent(c) {
        var lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        return lum > 0.56 ? "#111318" : "#ffffff"
    }

    function diffText(off) {
        var d = off - offset1
        if (d === 0) return "Local time zone"
        return (d > 0 ? "+" : "") + d + " h"
    }

    Canvas {
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        layer.enabled: true
        antialiasing: true
        property real op: card.surfaceOpacity
        property color c1: card.styleMode === "auto" ? Qt.alpha(Theme.uiCard, op) : (card.styleMode === "dark" ? Qt.rgba(0.12, 0.13, 0.16, op) : Qt.rgba(0.98, 0.98, 0.99, op))
        property color c2: card.styleMode === "auto" ? Qt.alpha(Theme.uiAccent, op) : Qt.rgba(0.41, 0.35, 0.78, op)
        onOpChanged: requestPaint()
        onC1Changed: requestPaint()
        onC2Changed: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            if (op <= 0.01) return
            ctx.save()
            ctx.beginPath()
            ctx.roundedRect(0, 0, width, height, 32, 32)
            ctx.clip()
            ctx.fillStyle = c1
            ctx.fillRect(0, 0, width / 2, height)
            ctx.fillStyle = c2
            ctx.fillRect(width / 2, 0, width / 2, height)
            ctx.restore()
        }
    }

    component MiniDial: Canvas {
        property date d: new Date()
        property bool darkDial: false
        renderStrategy: Canvas.Cooperative
        antialiasing: true
        onWidthChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2, cy = height / 2, r = Math.min(width, height) / 2 - 2
            ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2)
            ctx.fillStyle = darkDial ? "#0b0c10" : "#ffffff"; ctx.fill()

            var fg = darkDial ? "#ffffff" : "#111318"
            var tick = darkDial ? "#6b7280" : "#9ca3af"
            for (var i = 0; i < 60; i++) {
                var a = (i * 6 - 90) * Math.PI / 180
                var isMajor = (i % 5 === 0)
                var len = isMajor ? r * 0.14 : r * 0.07
                ctx.beginPath(); ctx.lineWidth = isMajor ? 1.8 : 1.0; ctx.lineCap = "round"
                ctx.strokeStyle = isMajor ? fg : tick
                ctx.moveTo(cx + Math.cos(a) * (r - len - 2), cy + Math.sin(a) * (r - len - 2))
                ctx.lineTo(cx + Math.cos(a) * (r - 2), cy + Math.sin(a) * (r - 2))
                ctx.stroke()
            }
            var secA = (d.getSeconds() * 6 - 90) * Math.PI / 180
            var minA = ((d.getMinutes() + d.getSeconds() / 60) * 6 - 90) * Math.PI / 180
            var hrA = (((d.getHours() % 12) + d.getMinutes() / 60) * 30 - 90) * Math.PI / 180

            ctx.lineCap = "round"; ctx.strokeStyle = fg; ctx.lineWidth = 3.0
            ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(hrA) * r * 0.48, cy + Math.sin(hrA) * r * 0.48); ctx.stroke()
            ctx.lineWidth = 2.2
            ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(minA) * r * 0.72, cy + Math.sin(minA) * r * 0.72); ctx.stroke()
            ctx.strokeStyle = "#dc2626"; ctx.lineWidth = 1.2
            ctx.beginPath(); ctx.moveTo(cx - Math.cos(secA) * r * 0.14, cy - Math.sin(secA) * r * 0.14); ctx.lineTo(cx + Math.cos(secA) * r * 0.80, cy + Math.sin(secA) * r * 0.80); ctx.stroke()
            ctx.beginPath(); ctx.arc(cx, cy, 2.5, 0, Math.PI * 2); ctx.fillStyle = "#dc2626"; ctx.fill()
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            ColumnLayout {
                anchors.centerIn: parent; spacing: 4
                MiniDial { id: dial1; Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 102; Layout.preferredHeight: 102; darkDial: false; d: card.timeInOffset(card.offset1) }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: card.city1; color: "#111318"; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: card.diffText(card.offset1); color: "#6b7280"; font.family: "sans-serif"; font.pixelSize: 10 }
            }
        }

        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            ColumnLayout {
                anchors.centerIn: parent; spacing: 4
                MiniDial { id: dial2; Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 102; Layout.preferredHeight: 102; darkDial: true; d: card.timeInOffset(card.offset2) }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: card.city2; color: card.styleMode === "auto" ? card.onAccent(Theme.uiAccent) : "#ffffff"; font.family: "sans-serif"; font.pixelSize: 13; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: card.diffText(card.offset2); color: card.styleMode === "auto" ? Qt.alpha(card.onAccent(Theme.uiAccent), 0.78) : Qt.rgba(1, 1, 1, 0.8); font.family: "sans-serif"; font.pixelSize: 10 }
            }
        }
    }
}
