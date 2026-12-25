pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../theme"

Rectangle {
    id: card

    property string sizeMode: "2x2"
    property string styleMode: "auto"
    property real surfaceOpacity: 0.92
    property var screenData: ({ totalSeconds: 0, apps: [], otherSeconds: 0 })

    readonly property bool useLight: styleMode === "light" || (styleMode === "auto" && !Theme.uiIsDark)
    readonly property color fgPrimary: useLight ? "#111318" : Theme.uiText
    readonly property color fgSecondary: useLight ? "#6b7280" : Theme.uiTextDim

    implicitWidth: (sizeMode === "4x1" || sizeMode === "4x2") ? 370 : 178
    implicitHeight: (sizeMode === "2x1" || sizeMode === "4x1") ? 84 : 178
    radius: (sizeMode === "2x1" || sizeMode === "4x1") ? height / 2 : 32

    color: {
        if (surfaceOpacity <= 0.01) return "transparent"
        if (styleMode === "light") return Qt.rgba(0.98, 0.98, 0.99, surfaceOpacity)
        if (styleMode === "dark")  return Qt.rgba(0.11, 0.12, 0.14, surfaceOpacity)
        return Qt.alpha(Theme.uiCard, surfaceOpacity)
    }
    border.width: surfaceOpacity <= 0.01 ? 0 : 1
    border.color: useLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.alpha(Theme.uiText, 0.09)

    function fmtDuration(sec) {
        sec = Math.max(0, sec || 0)
        var h = Math.floor(sec / 3600)
        var m = Math.floor((sec % 3600) / 60)
        if (h > 0) return h + " h " + m + " min"
        return Math.max(1, m) + " min"
    }

    onScreenDataChanged: donut.requestPaint()

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: (card.sizeMode === "2x1" || card.sizeMode === "4x1") ? 20 : 18
        anchors.rightMargin: (card.sizeMode === "2x1" || card.sizeMode === "4x1") ? 18 : 16
        anchors.topMargin: 14
        anchors.bottomMargin: 14
        spacing: 10

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4

            Text { textFormat: Text.PlainText; text: "Screen time"; color: card.fgSecondary; font.family: "sans-serif"; font.pixelSize: 11 }
            Text {
                textFormat: Text.PlainText
                text: card.fmtDuration(card.screenData.totalSeconds || 0)
                color: card.fgPrimary; font.family: "sans-serif"
                font.pixelSize: (card.sizeMode === "4x2") ? 22 : (card.sizeMode === "2x1" ? 15 : 17)
                font.bold: true
            }
            Item { Layout.fillHeight: true; visible: card.sizeMode === "2x2" || card.sizeMode === "4x2" }

            Column {
                visible: card.sizeMode === "2x2" || card.sizeMode === "4x2"
                spacing: 4
                Repeater {
                    model: (card.screenData && card.screenData.apps) ? card.screenData.apps : []
                    delegate: Row {
                        required property var modelData
                        spacing: 6
                        Rectangle { width: 3.5; height: 12; radius: 2; anchors.verticalCenter: parent.verticalCenter; color: parent.modelData.color || "#3b82f6" }
                        Text {
                            width: card.sizeMode === "4x2" ? 155 : 68; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: parent.modelData.name + (card.sizeMode === "4x2" ? ("  " + card.fmtDuration(parent.modelData.seconds)) : "")
                            color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 11
                        }
                    }
                }
            }
        }

        Column {
            visible: card.sizeMode === "4x1"
            Layout.alignment: Qt.AlignVCenter
            spacing: 3
            Repeater {
                model: (card.screenData && card.screenData.apps) ? card.screenData.apps : []
                delegate: Row {
                    required property var modelData
                    spacing: 6
                    Rectangle { width: 3.5; height: 11; radius: 2; anchors.verticalCenter: parent.verticalCenter; color: parent.modelData.color || "#3b82f6" }
                    Text { width: 92; elide: Text.ElideRight; textFormat: Text.PlainText; text: parent.modelData.name; color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 11 }
                }
            }
        }

        Canvas {
            id: donut
            readonly property int dSize: (card.sizeMode === "4x2") ? 96 : ((card.sizeMode === "2x1" || card.sizeMode === "4x1") ? 52 : 66)
            Layout.alignment: (card.sizeMode === "2x2") ? (Qt.AlignRight | Qt.AlignBottom) : Qt.AlignVCenter
            Layout.preferredWidth: dSize
            Layout.preferredHeight: dSize
            renderStrategy: Canvas.Cooperative
            antialiasing: true
            onWidthChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var cx = width / 2, cy = height / 2
                var lw = (card.sizeMode === "4x2") ? 15 : 10
                var r = Math.min(width, height) / 2 - lw / 2 - 1
                var apps = (card.screenData && card.screenData.apps) ? card.screenData.apps : []
                var other = (card.screenData && card.screenData.otherSeconds) ? card.screenData.otherSeconds : 0
                var total = other
                for (var i = 0; i < apps.length; i++) total += (apps[i].seconds || 0)

                ctx.lineWidth = lw
                ctx.lineCap = "butt"
                if (total <= 0) {
                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2)
                    ctx.strokeStyle = card.useLight ? "#d1d5db" : Qt.alpha(Theme.uiText, 0.16)
                    ctx.stroke(); return
                }
                var start = -Math.PI / 2
                for (var j = 0; j < apps.length; j++) {
                    var seg = (apps[j].seconds / total) * Math.PI * 2
                    if (seg > 0.01) {
                        ctx.beginPath(); ctx.arc(cx, cy, r, start, start + seg)
                        ctx.strokeStyle = apps[j].color || "#3b82f6"; ctx.stroke()
                        start += seg
                    }
                }
                if (other > 0) {
                    ctx.beginPath(); ctx.arc(cx, cy, r, start, Math.PI * 2 - Math.PI / 2)
                    ctx.strokeStyle = "#9ca3af"; ctx.stroke()
                }
            }
        }
    }
}
