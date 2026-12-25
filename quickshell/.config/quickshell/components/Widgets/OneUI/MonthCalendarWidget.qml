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
    readonly property color sunColor: "#e11d48"

    implicitWidth: sizeMode === "4x2" ? 370 : 178
    implicitHeight: 178
    radius: 32
    color: {
        if (surfaceOpacity <= 0.01) return "transparent"
        if (styleMode === "light") return Qt.rgba(0.98, 0.98, 0.99, surfaceOpacity)
        if (styleMode === "dark")  return Qt.rgba(0.11, 0.12, 0.14, surfaceOpacity)
        return Qt.alpha(Theme.uiCard, surfaceOpacity)
    }
    border.width: surfaceOpacity <= 0.01 ? 0 : 1
    border.color: useLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.alpha(Theme.uiText, 0.09)

    readonly property var monthNames: ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    readonly property var weekDays: ["M", "T", "W", "T", "F", "S", "S"]

    function buildMonthCells(year, month) {
        var first = new Date(year, month, 1)
        var startOffset = (first.getDay() + 6) % 7
        var daysInMonth = new Date(year, month + 1, 0).getDate()
        var cells = []
        for (var i = 0; i < startOffset; i++) cells.push({ day: "", isSun: (i % 7 === 6), isToday: false })
        var now = new Date()
        for (var d = 1; d <= daysInMonth; d++) {
            var col = (startOffset + d - 1) % 7
            var today = (year === now.getFullYear() && month === now.getMonth() && d === now.getDate())
            cells.push({ day: String(d), isSun: col === 6, isToday: today })
        }
        return cells
    }

    readonly property date curDate: new Date()
    readonly property int curYear: curDate.getFullYear()
    readonly property int curMonth: curDate.getMonth()
    readonly property int nextYear: curMonth === 11 ? curYear + 1 : curYear
    readonly property int nextMonth: (curMonth + 1) % 12
    readonly property var curCells: buildMonthCells(curYear, curMonth)
    readonly property var nextCells: sizeMode === "4x2" ? buildMonthCells(nextYear, nextMonth) : []

    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 16

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Text {
                Layout.alignment: Qt.AlignHCenter
                textFormat: Text.PlainText
                text: card.monthNames[card.curMonth]
                color: card.fgPrimary
                font.family: "sans-serif"
                font.pixelSize: 13
                font.bold: true
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 7
                rowSpacing: 1
                columnSpacing: 1

                Repeater {
                    model: card.weekDays
                    delegate: Text {
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        textFormat: Text.PlainText
                        text: modelData
                        color: index === 6 ? card.sunColor : card.fgPrimary
                        font.family: "sans-serif"
                        font.pixelSize: 9
                        font.bold: true
                    }
                }

                Repeater {
                    model: card.curCells
                    delegate: Item {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 17
                        Rectangle {
                            visible: parent.modelData.isToday
                            anchors.centerIn: parent
                            width: 17; height: 17; radius: 5
                            color: card.useLight ? "#111318" : Theme.uiAccent
                        }
                        Text {
                            anchors.centerIn: parent
                            textFormat: Text.PlainText
                            text: parent.modelData.day
                            color: parent.modelData.isToday ? (card.useLight ? "#ffffff" : Theme.uiBg) : (parent.modelData.isSun ? card.sunColor : card.fgPrimary)
                            font.family: "sans-serif"
                            font.pixelSize: 9
                            font.bold: parent.modelData.isToday
                        }
                    }
                }
            }
        }

        Loader {
            active: card.sizeMode === "4x2"
            visible: active
            Layout.fillWidth: active
            Layout.fillHeight: active
            sourceComponent: ColumnLayout {
                spacing: 6

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    textFormat: Text.PlainText
                    text: card.monthNames[card.nextMonth] + (card.nextMonth === 0 ? (" " + card.nextYear) : "")
                    color: card.fgPrimary
                    font.family: "sans-serif"
                    font.pixelSize: 13
                    font.bold: true
                }

                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 7
                    rowSpacing: 1
                    columnSpacing: 1

                    Repeater {
                        model: card.weekDays
                        delegate: Text {
                            required property string modelData
                            required property int index
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            textFormat: Text.PlainText
                            text: modelData
                            color: index === 6 ? card.sunColor : card.fgPrimary
                            font.family: "sans-serif"
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }

                    Repeater {
                        model: card.nextCells
                        delegate: Item {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 17
                            Text {
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: parent.modelData.day
                                color: parent.modelData.isSun ? card.sunColor : card.fgPrimary
                                font.family: "sans-serif"
                                font.pixelSize: 9
                            }
                        }
                    }
                }
            }
        }
    }
}
