import QtQuick
import "../../../theme"

Item {
    id: root
    property string variant: "m3_st_bar"
    property string styleMode: "auto"
    property real surfaceOpacity: 1.0
    property bool previewMode: false
    property var screenData: ({ totalSeconds: 16200, apps: [], otherSeconds: 0 })

    implicitWidth: 180
    implicitHeight: 180

    readonly property bool darkTheme: styleMode === "dark" ? true : (styleMode === "light" ? false : ((Theme.bgBase.r * 0.299 + Theme.bgBase.g * 0.587 + Theme.bgBase.b * 0.114) < 0.5))
    readonly property color _bgBase: darkTheme ? "#1c1c1e" : "#f2f2f5"
    readonly property color bgCard: surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_bgBase.r, _bgBase.g, _bgBase.b, Math.max(0, Math.min(1, surfaceOpacity)))
    readonly property color trackCol: darkTheme ? "#2c2c32" : "#c7c7cc"
    readonly property color fillCol: darkTheme ? Theme.accentPrimary : "#525258"
    readonly property color fgPrimary: darkTheme ? "#f2f2f7" : "#2c2c30"
    readonly property color fgDim: darkTheme ? "#98989f" : "#636366"

    readonly property int totalSec: previewMode ? 16200 : Math.max(0, screenData.totalSeconds || 0)
    readonly property int hrs: Math.floor(totalSec / 3600)
    readonly property int mins: Math.floor((totalSec % 3600) / 60)
    readonly property real dayRatio: Math.max(0.08, Math.min(1.0, totalSec / (8 * 3600)))

    // 1. Screen Time Bar (2x2)
    Rectangle {
        visible: root.variant === "m3_st_bar"
        anchors.fill: parent; radius: 28; color: root.bgCard
        Rectangle {
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 16
            height: 44; radius: 14; color: root.trackCol; clip: true
            Rectangle {
                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: Math.max(24, parent.width * root.dayRatio); radius: 14; color: root.fillCol
            }
        }
        Column {
            anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 18; spacing: 2
            Text { text: root.hrs + "hr " + root.mins + "mins"; color: root.fgPrimary; font.pixelSize: 20; font.bold: true }
            Text { text: "SCREEN TIME"; color: root.fgDim; font.pixelSize: 10; font.bold: true }
        }
    }

    // 2. Screen Time Ring (2x2)
    Item {
        visible: root.variant === "m3_st_ring"
        anchors.fill: parent
        Rectangle { anchors.fill: parent; radius: 90; color: root.bgCard }
        Canvas {
            id: ringC
            anchors.fill: parent
            property real p: root.dayRatio
            onPChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var cx = width / 2, cy = height / 2, r = 68
                ctx.lineWidth = 22; ctx.lineCap = "round"
                ctx.strokeStyle = root.trackCol
                ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.stroke()
                ctx.strokeStyle = root.fillCol
                ctx.beginPath(); ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * p); ctx.stroke()
            }
        }
        Column {
            anchors.centerIn: parent; spacing: 4
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰄜"; color: root.fgDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.hrs + "h " + root.mins + "m"; color: root.fgPrimary; font.pixelSize: 14; font.bold: true }
        }
    }

    // 3. Screen Time Mini (1x1)
    Item {
        visible: root.variant === "m3_st_mini"
        anchors.fill: parent
        Canvas {
            anchors.centerIn: parent; width: 142; height: 142
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var cx = width / 2, cy = height / 2, r = 58
                ctx.beginPath()
                for (var i = 0; i <= 140; i++) {
                    var a = (i / 140) * Math.PI * 2
                    var rad = r * (1.0 + 0.06 * Math.cos(10 * a))
                    var px = cx + rad * Math.cos(a), py = cy + rad * Math.sin(a)
                    if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
                }
                ctx.closePath(); ctx.fillStyle = root.bgCard; ctx.fill()
            }
        }
        Column {
            anchors.centerIn: parent; spacing: 4
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰄜"; color: root.fgDim; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 20 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.hrs + "h " + root.mins + "m"; color: root.fgPrimary; font.pixelSize: 15; font.bold: true }
        }
    }

    // 4. Screen Time Face (2x2)
    Rectangle {
        visible: root.variant === "m3_st_face"
        anchors.fill: parent; radius: 34; color: root.bgCard
        Canvas {
            anchors.fill: parent
            property real r: root.dayRatio
            onRChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                ctx.fillStyle = root.fgDim
                ctx.beginPath(); ctx.arc(width * 0.32, height * 0.36, 11, 0, Math.PI * 2); ctx.fill()
                ctx.beginPath(); ctx.arc(width * 0.68, height * 0.36, 11, 0, Math.PI * 2); ctx.fill()
                ctx.beginPath()
                if (r < 0.75) {
                    ctx.arc(width / 2, height * 0.50, 44, 0, Math.PI)
                } else {
                    ctx.arc(width / 2, height * 0.72, 40, Math.PI, Math.PI * 2)
                }
                ctx.closePath(); ctx.fill()
            }
        }
    }
}
