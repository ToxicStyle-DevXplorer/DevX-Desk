pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../theme"

Rectangle {
    id: card

    property string sizeMode: "2x2"
    property string styleMode: "auto"
    property real surfaceOpacity: 0.92

    readonly property bool useLight: styleMode === "light" || (styleMode === "auto" && !Theme.uiIsDark)
    readonly property color fgPrimary: useLight ? "#111318" : Theme.uiText
    readonly property color fgSecondary: useLight ? "#6b7280" : Theme.uiTextDim
    readonly property var weekLetters: ["S", "M", "T", "W", "T", "F", "S"]

    implicitWidth: sizeMode === "4x2" ? 370 : 178
    implicitHeight: sizeMode === "2x1" ? 84 : 178
    radius: sizeMode === "2x1" ? 42 : 32
    color: {
        if (surfaceOpacity <= 0.01) return "transparent"
        if (styleMode === "light") return Qt.rgba(0.98, 0.98, 0.99, surfaceOpacity)
        if (styleMode === "dark")  return Qt.rgba(0.11, 0.12, 0.14, surfaceOpacity)
        return Qt.alpha(Theme.uiCard, surfaceOpacity)
    }
    border.width: surfaceOpacity <= 0.01 ? 0 : 1
    border.color: useLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.alpha(Theme.uiText, 0.09)

    component HeartRings: Canvas {
        property real p1: 0.72
        property real p2: 0.84
        property real p3: 0.91
        renderStrategy: Canvas.Cooperative
        layer.enabled: true
        antialiasing: true
        onWidthChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2, cy = height / 2
            var colors = ["#65d000", "#0ea5e9", "#9333ea"]
            var bgColors = [Qt.rgba(0.4, 0.82, 0, 0.2), Qt.rgba(0.05, 0.65, 0.91, 0.2), Qt.rgba(0.58, 0.2, 0.92, 0.2)]
            var progs = [p1, p2, p3]
            var lw = Math.max(3, width * 0.085)

            for (var i = 0; i < 3; i++) {
                var r = (width / 2 - lw) * (1.0 - i * 0.24)
                if (r <= 2) continue
                ctx.lineCap = "round"
                ctx.lineWidth = lw
                ctx.beginPath()
                ctx.arc(cx, cy, r, -Math.PI * 0.5, Math.PI * 1.5)
                ctx.strokeStyle = bgColors[i]
                ctx.stroke()

                ctx.beginPath()
                ctx.arc(cx, cy, r, -Math.PI * 0.5, -Math.PI * 0.5 + Math.PI * 2 * Math.min(1.0, progs[i]))
                ctx.strokeStyle = colors[i]
                ctx.stroke()
            }
        }
    }

    component StatRow: Row {
        id: sr
        property color dotColor: "#65d000"
        property string valText: ""
        property string goalText: ""
        property int dotSize: 12
        property int fontSize: 12
        spacing: 7

        Rectangle {
            width: sr.dotSize
            height: sr.dotSize
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            color: sr.dotColor
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: sr.valText
            color: card.fgPrimary
            font.family: "sans-serif"
            font.pixelSize: sr.fontSize
            font.bold: true
        }
        Text {
            visible: sr.goalText !== ""
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: sr.goalText
            color: card.fgSecondary
            font.family: "sans-serif"
            font.pixelSize: Math.max(10, sr.fontSize - 2)
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: card.sizeMode === "2x1" ? comp2x1 : (card.sizeMode === "4x2" ? comp4x2 : comp2x2)
    }

    Component {
        id: comp2x1
        RowLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12
            HeartRings { Layout.preferredWidth: 52; Layout.preferredHeight: 52 }
            Column {
                spacing: 2
                StatRow { dotColor: "#65d000"; valText: "4 350"; dotSize: 10; fontSize: 11 }
                StatRow { dotColor: "#0ea5e9"; valText: "76"; dotSize: 10; fontSize: 11 }
                StatRow { dotColor: "#9333ea"; valText: "458"; dotSize: 10; fontSize: 11 }
            }
        }
    }

    Component {
        id: comp2x2
        Item {
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 10
                HeartRings { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 70; Layout.preferredHeight: 70 }
                Column {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 4
                    StatRow { dotColor: "#65d000"; valText: "4 350"; dotSize: 13; fontSize: 13 }
                    StatRow { dotColor: "#0ea5e9"; valText: "76"; dotSize: 13; fontSize: 13 }
                    StatRow { dotColor: "#9333ea"; valText: "458"; dotSize: 13; fontSize: 13 }
                }
            }
        }
    }

    Component {
        id: comp4x2
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                spacing: 18
                HeartRings { Layout.preferredWidth: 78; Layout.preferredHeight: 78 }
                Column {
                    Layout.fillWidth: true
                    spacing: 6
                    StatRow { dotColor: "#65d000"; valText: "4 350"; goalText: "/ 6 000"; dotSize: 15; fontSize: 14 }
                    StatRow { dotColor: "#0ea5e9"; valText: "76"; goalText: "/ 90 min"; dotSize: 15; fontSize: 14 }
                    StatRow { dotColor: "#9333ea"; valText: "458"; goalText: "/ 500 kcal"; dotSize: 15; fontSize: 14 }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Repeater {
                    model: card.weekLetters
                    delegate: Column {
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        spacing: 3
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            textFormat: Text.PlainText
                            text: parent.modelData
                            color: (parent.index === 0 || parent.index === 6) ? "#e11d48" : card.fgSecondary
                            font.family: "sans-serif"
                            font.pixelSize: 10
                        }
                        HeartRings {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 28
                            height: 28
                            p1: (parent.index % 2 === 0) ? 0.9 : 0.6
                            p2: 0.8
                            p3: 0.7
                        }
                    }
                }
            }
        }
    }
}
