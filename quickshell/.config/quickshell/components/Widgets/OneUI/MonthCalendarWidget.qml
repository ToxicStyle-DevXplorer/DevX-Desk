import QtQuick
import QtQuick.Layouts
import "../../../theme"

Rectangle {
    id: card

    property string sizeMode: "2x2" // "2x2", "4x2"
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

    readonly property var monthNames: ["ЯНВ.", "ФЕВ.", "МАРТ", "АПР.", "МАЙ", "ИЮНЬ", "ИЮЛЬ", "АВГ.", "СЕНТ.", "ОКТ.", "НОЯБ.", "ДЕК."]
    readonly property var weekDays: ["П", "В", "С", "Ч", "П", "С", "В"]

    function buildMonthCells(year, month) {
        const first = new Date(year, month, 1)
        const startOffset = (first.getDay() + 6) % 7
        const daysInMonth = new Date(year, month + 1, 0).getDate()
        let cells = []
        for (let i = 0; i < startOffset; i++) cells.push({ day: "", isSun: (i % 7 === 6), isToday: false })
        const now = new Date()
        for (let d = 1; d <= daysInMonth; d++) {
            const col = (startOffset + d - 1) % 7
            const today = (year === now.getFullYear() && month === now.getMonth() && d === now.getDate())
            cells.push({ day: String(d), isSun: col === 6, isToday: today })
        }
        return cells
    }

    readonly property date curDate: new Date()
    readonly property int curYear: curDate.getFullYear()
    readonly property int curMonth: curDate.getMonth()
    readonly property int nextYear: curMonth === 11 ? curYear + 1 : curYear
    readonly property int nextMonth: (curMonth + 1) % 12

    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 16

        // Текущий месяц
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Text {
                Layout.alignment: Qt.AlignHCenter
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
                        text: modelData
                        color: index === 6 ? card.sunColor : card.fgPrimary
                        font.family: "sans-serif"
                        font.pixelSize: 9
                        font.bold: true
                    }
                }

                Repeater {
                    model: card.buildMonthCells(card.curYear, card.curMonth)
                    delegate: Item {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 17
                        Rectangle {
                            visible: modelData.isToday
                            anchors.centerIn: parent
                            width: 17; height: 17; radius: 5
                            color: card.useLight ? "#111318" : Theme.uiAccent
                        }
                        Text {
                            anchors.centerIn: parent
                            text: modelData.day
                            color: modelData.isToday ? (card.useLight ? "#ffffff" : Theme.uiBg) : (modelData.isSun ? card.sunColor : card.fgPrimary)
                            font.family: "sans-serif"
                            font.pixelSize: 9
                            font.bold: modelData.isToday
                        }
                    }
                }
            }
        }

        // Следующий месяц (для 4x2)
        ColumnLayout {
            visible: card.sizeMode === "4x2"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Text {
                Layout.alignment: Qt.AlignHCenter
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
                        text: modelData
                        color: index === 6 ? card.sunColor : card.fgPrimary
                        font.family: "sans-serif"
                        font.pixelSize: 9
                        font.bold: true
                    }
                }

                Repeater {
                    model: card.buildMonthCells(card.nextYear, card.nextMonth)
                    delegate: Item {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 17
                        Text {
                            anchors.centerIn: parent
                            text: modelData.day
                            color: modelData.isSun ? card.sunColor : card.fgPrimary
                            font.family: "sans-serif"
                            font.pixelSize: 9
                        }
                    }
                }
            }
        }
    }
}
