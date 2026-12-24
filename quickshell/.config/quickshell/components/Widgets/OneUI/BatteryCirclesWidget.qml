import QtQuick
import QtQuick.Layouts
import "../../../theme"

Rectangle {
    id: card

    property var devices: []
    property string sizeMode: "2x2" // "2x1", "2x2", "4x1", "4x2"
    property string styleMode: "auto" // "auto", "light", "dark"
    property real surfaceOpacity: 0.92
    property int cellSize: 78
    property int cellGap: 14

    readonly property int cols: (sizeMode === "2x1" || sizeMode === "2x2") ? 2 : 4
    readonly property int rows: (sizeMode === "2x1" || sizeMode === "4x1") ? 1 : 2
    readonly property int slotCount: cols * rows
    readonly property int padH: Math.round(cellSize * 0.26)
    readonly property int padV: Math.round(cellSize * 0.23)

    readonly property bool useLight: styleMode === "light" || (styleMode === "auto" && !Theme.uiIsDark)
    readonly property color _cardBgRaw: {
        if (styleMode === "light") return Qt.rgba(0.98, 0.98, 0.99, surfaceOpacity)
        if (styleMode === "dark")  return Qt.rgba(0.11, 0.12, 0.14, surfaceOpacity)
        return Qt.alpha(Theme.uiCard, surfaceOpacity)
    }
    readonly property color cardBg: card.surfaceOpacity <= 0.01 ? "transparent" : Qt.rgba(_cardBgRaw.r, _cardBgRaw.g, _cardBgRaw.b, card.surfaceOpacity)
    readonly property color fgPrimary: useLight ? "#111318" : Theme.uiText
    readonly property color fgIcon: useLight ? "#5f6368" : Theme.uiTextDim
    readonly property color trackColor: useLight ? "#e4e6eb" : Qt.alpha(Theme.uiText, 0.14)
    readonly property color greenAccent: "#1ed760"
    readonly property color lowAccent: "#ef4444"

    implicitWidth: cols * cellSize + (cols - 1) * cellGap + padH * 2
    implicitHeight: rows * cellSize + (rows - 1) * cellGap + padV * 2

    radius: rows === 1 ? height / 2 : Math.round(cellSize * 0.38)
    color: cardBg
    border.width: 1
    border.color: useLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.alpha(Theme.uiText, 0.09)

    Behavior on implicitWidth { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on implicitHeight { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    GridLayout {
        anchors.centerIn: parent
        columns: card.cols
        rows: card.rows
        columnSpacing: card.cellGap
        rowSpacing: card.cellGap

        Repeater {
            model: card.slotCount
            delegate: Item {
                required property int index
                readonly property var dev: index < card.devices.length ? card.devices[index] : null
                readonly property bool hasDev: dev !== null
                readonly property int pct: hasDev ? dev.percentage : 0
                readonly property bool charging: hasDev ? !!dev.charging : false
                readonly property string devType: hasDev ? (dev.type || "device") : ""

                width: card.cellSize
                height: card.cellSize

                Canvas {
                    id: arcCanvas
                    anchors.fill: parent
                    antialiasing: true

                    property real progress: parent.hasDev ? parent.pct / 100.0 : 0.0
                    property color activeCol: (parent.pct <= 20) ? card.lowAccent : card.greenAccent
                    property color trackCol: card.trackColor
                    property color iconCol: card.fgIcon
                    property bool filled: parent.hasDev
                    property string dType: parent.devType

                    onProgressChanged: requestPaint()
                    onActiveColChanged: requestPaint()
                    onTrackColChanged: requestPaint()
                    onIconColChanged: requestPaint()
                    onFilledChanged: requestPaint()
                    onDTypeChanged: requestPaint()
                    onWidthChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()

                        var w = width
                        var h = height
                        var cx = w / 2
                        var cy = h / 2 - 2
                        var r = Math.min(w, h) / 2 - Math.max(6, w * 0.1)
                        var startA = 138 * Math.PI / 180
                        var sweep = 264 * Math.PI / 180
                        var endA = startA + sweep

                        ctx.lineCap = "round"
                        ctx.lineWidth = Math.max(4.5, w * 0.082)

                        // Фоновая дуга
                        ctx.beginPath()
                        ctx.arc(cx, cy, r, startA, endA, false)
                        ctx.strokeStyle = trackCol
                        ctx.stroke()

                        // Активная дуга заряда
                        if (filled && progress > 0) {
                            ctx.beginPath()
                            ctx.arc(cx, cy, r, startA, startA + sweep * Math.max(0.03, progress), false)
                            ctx.strokeStyle = activeCol
                            ctx.stroke()
                        }

                        if (!filled) return

                        // Векторная иконка устройства в стиле One UI
                        ctx.save()
                        ctx.translate(cx, cy - h * 0.02)
                        var s = w / 78.0
                        ctx.scale(s, s)
                        ctx.strokeStyle = iconCol
                        ctx.fillStyle = iconCol
                        ctx.lineWidth = 2.0
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"

                        if (dType === "laptop") {
                            ctx.beginPath()
                            ctx.roundedRect(-9, -7, 18, 11, 2, 2)
                            ctx.stroke()
                            ctx.beginPath()
                            ctx.moveTo(-12, 6); ctx.lineTo(12, 6)
                            ctx.stroke()
                        } else if (dType === "mouse") {
                            ctx.beginPath()
                            ctx.roundedRect(-6.5, -10, 13, 20, 6.5, 6.5)
                            ctx.stroke()
                            ctx.beginPath()
                            ctx.moveTo(0, -6); ctx.lineTo(0, -2)
                            ctx.stroke()
                        } else if (dType === "keyboard") {
                            ctx.beginPath()
                            ctx.roundedRect(-11, -6.5, 22, 13, 2.5, 2.5)
                            ctx.stroke()
                            for (var kx = -7; kx <= 7; kx += 4.5) {
                                ctx.fillRect(kx - 1, -3, 2.2, 2.2)
                                ctx.fillRect(kx - 1, 0.5, 2.2, 2.2)
                            }
                            ctx.fillRect(-5, 3.8, 10, 1.8)
                        } else if (dType === "headphones") {
                            ctx.beginPath()
                            ctx.arc(0, 0, 8.5, Math.PI, 0, false)
                            ctx.stroke()
                            ctx.beginPath()
                            ctx.roundedRect(-10.5, -1, 4, 8, 2, 2)
                            ctx.roundedRect(6.5, -1, 4, 8, 2, 2)
                            ctx.fill()
                        } else if (dType === "buds") {
                            ctx.beginPath()
                            ctx.arc(-4.5, -3, 3.3, 0, Math.PI * 2)
                            ctx.arc(4.5, -3, 3.3, 0, Math.PI * 2)
                            ctx.fill()
                            ctx.lineWidth = 2.4
                            ctx.beginPath()
                            ctx.moveTo(-3.5, 0); ctx.lineTo(-3.5, 7)
                            ctx.moveTo(3.5, 0); ctx.lineTo(3.5, 7)
                            ctx.stroke()
                        } else if (dType === "phone") {
                            ctx.beginPath()
                            ctx.roundedRect(-6, -10, 12, 20, 2.5, 2.5)
                            ctx.stroke()
                            ctx.fillRect(-1.5, -7.5, 3, 1.2)
                        } else if (dType === "watch" || dType === "band") {
                            ctx.beginPath()
                            ctx.arc(0, 0, 6.5, 0, Math.PI * 2)
                            ctx.stroke()
                            ctx.fillRect(-3.5, -10, 7, 3.5)
                            ctx.fillRect(-3.5, 6.5, 7, 3.5)
                        } else {
                            // Bluetooth-значок по умолчанию
                            ctx.beginPath()
                            ctx.moveTo(-3, -4); ctx.lineTo(4, 3); ctx.lineTo(0, 7); ctx.lineTo(0, -7); ctx.lineTo(4, -3); ctx.lineTo(-3, 4)
                            ctx.stroke()
                        }
                        ctx.restore()
                    }
                }

                Row {
                    visible: parent.hasDev
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.max(1, card.cellSize * 0.025)
                    spacing: 2

                    Text {
                        visible: parent.parent.charging
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u26a1"
                        color: card.fgPrimary
                        font.pixelSize: Math.max(9, Math.round(card.cellSize * 0.14))
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.parent.pct
                        color: card.fgPrimary
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(11, Math.round(card.cellSize * 0.19))
                        font.bold: true
                    }
                }
            }
        }
    }
}
