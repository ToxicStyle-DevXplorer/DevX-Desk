import QtQuick
import QtQuick.Layouts
import "../../../theme"

Rectangle {
    id: card

    property string sizeMode: "2x2" // "2x1", "2x2", "4x2"
    property string styleMode: "auto"
    property real surfaceOpacity: 0.92
    property var reminders: []
    signal addRequested()

    function onAccent(c) {
        var lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        return lum > 0.55 ? "#111318" : "#ffffff"
    }

    readonly property bool useLight: styleMode === "light" || (styleMode === "auto" && !Theme.uiIsDark)
    readonly property color fgPrimary: useLight ? "#111318" : Theme.uiText
    readonly property color fgSecondary: useLight ? "#6b7280" : Theme.uiTextDim
    readonly property color sunColor: "#e11d48"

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

    readonly property date nowDate: new Date()
    readonly property var monthsShort: ["ЯНВ.", "ФЕВ.", "МАРТ", "АПР.", "МАЙ", "ИЮНЬ", "ИЮЛЬ", "АВГ.", "СЕНТ.", "ОКТ.", "НОЯБ.", "ДЕК."]
    readonly property var weekFull: ["воскресенье", "понедельник", "вторник", "среда", "четверг", "пятница", "суббота"]
    readonly property var weekDays: ["П", "В", "С", "Ч", "П", "С", "В"]

    function buildMonthCells() {
        const y = nowDate.getFullYear(), m = nowDate.getMonth()
        const startOffset = (new Date(y, m, 1).getDay() + 6) % 7
        const daysInMonth = new Date(y, m + 1, 0).getDate()
        let cells = []
        for (let i = 0; i < startOffset; i++) cells.push({ day: "", isSun: (i % 7 === 6), isToday: false })
        for (let d = 1; d <= daysInMonth; d++) {
            const col = (startOffset + d - 1) % 7
            cells.push({ day: String(d), isSun: col === 6, isToday: d === nowDate.getDate() })
        }
        return cells
    }

    // 2X1: Круг с датой + месяц и день недели
    RowLayout {
        visible: card.sizeMode === "2x1"
        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 16; spacing: 12
        Rectangle {
            width: 56; height: 56; radius: 28
            color: card.useLight ? "#e5e7eb" : Qt.alpha(Theme.uiText, 0.12)
            Text { anchors.centerIn: parent; text: card.nowDate.getDate(); color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
        }
        ColumnLayout {
            spacing: 1
            Text { text: card.monthsShort[card.nowDate.getMonth()]; color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
            Text { text: card.weekFull[card.nowDate.getDay()]; color: card.fgSecondary; font.family: "sans-serif"; font.pixelSize: 12 }
        }
    }

    // 2X2: Большая дата по центру
    ColumnLayout {
        visible: card.sizeMode === "2x2"
        anchors.centerIn: parent
        spacing: 2
        Text { Layout.alignment: Qt.AlignHCenter; text: card.monthsShort[card.nowDate.getMonth()] + " " + card.nowDate.getFullYear(); color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
        Text { Layout.alignment: Qt.AlignHCenter; text: card.weekFull[card.nowDate.getDay()]; color: card.fgSecondary; font.family: "sans-serif"; font.pixelSize: 13 }
        Text { Layout.alignment: Qt.AlignHCenter; text: card.nowDate.getDate(); color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 56; font.bold: true }
    }

    // 4X2: Мини-календарь слева + события и кнопка "+" справа
    RowLayout {
        visible: card.sizeMode === "4x2"
        anchors.fill: parent; anchors.margins: 14; spacing: 14

        GridLayout {
            Layout.preferredWidth: 158; Layout.fillHeight: true
            columns: 7; rowSpacing: 1; columnSpacing: 1
            Repeater {
                model: card.weekDays
                delegate: Text {
                    required property string modelData; required property int index
                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                    text: modelData; color: index === 6 ? card.sunColor : card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 9; font.bold: true
                }
            }
            Repeater {
                model: card.buildMonthCells()
                delegate: Item {
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredHeight: 19
                    Rectangle { visible: modelData.isToday; anchors.centerIn: parent; width: 17; height: 17; radius: 5; color: card.useLight ? "#111318" : Theme.uiAccent }
                    Text { anchors.centerIn: parent; text: modelData.day; color: modelData.isToday ? (card.useLight ? "#ffffff" : Theme.uiBg) : (modelData.isSun ? card.sunColor : card.fgPrimary); font.family: "sans-serif"; font.pixelSize: 9; font.bold: modelData.isToday }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Text { text: card.nowDate.getDate() + " " + card.monthsShort[card.nowDate.getMonth()]; color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 15; font.bold: true }
                Item { Layout.fillWidth: true }
                Rectangle {
                    width: 28; height: 28; radius: 14; color: card.styleMode === "auto" ? Theme.uiAccent : "#4f86f7"
                    Text { anchors.centerIn: parent; text: "+"; color: card.styleMode === "auto" ? card.onAccent(Theme.uiAccent) : "#ffffff"; font.pixelSize: 18; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: card.addRequested() }
                }
            }

            Column {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 5
                Text {
                    visible: !card.reminders || card.reminders.length === 0
                    text: "Сегодня нет событий"
                    color: card.fgSecondary; font.family: "sans-serif"; font.pixelSize: 12
                }
                Repeater {
                    model: card.reminders ? card.reminders.slice(0, 4) : []
                    delegate: RowLayout {
                        required property var modelData
                        width: parent.width; spacing: 6
                        Rectangle { width: 4; height: 12; radius: 2; color: card.styleMode === "auto" ? Theme.uiAccent : "#4f86f7" }
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.title; color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.strikeout: !!modelData.done }
                        Text { text: modelData.time || ""; color: card.fgSecondary; font.family: "sans-serif"; font.pixelSize: 10 }
                    }
                }
            }
        }
    }
}
