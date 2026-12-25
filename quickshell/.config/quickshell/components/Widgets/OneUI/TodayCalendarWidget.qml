pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../theme"

Rectangle {
    id: card

    property string sizeMode: "2x2"
    property string styleMode: "auto"
    property real surfaceOpacity: 0.92
    property var reminders: []
    signal addRequested()

    function onAccent(c) {
        var lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        return lum > 0.56 ? "#111318" : "#ffffff"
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
    readonly property var monthsShort: ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    readonly property var weekFull: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    readonly property var weekDays: ["M", "T", "W", "T", "F", "S", "S"]

    function buildMonthCells() {
        var y = nowDate.getFullYear(), m = nowDate.getMonth()
        var startOffset = (new Date(y, m, 1).getDay() + 6) % 7
        var daysInMonth = new Date(y, m + 1, 0).getDate()
        var cells = []
        for (var i = 0; i < startOffset; i++) cells.push({ day: "", isSun: (i % 7 === 6), isToday: false })
        for (var d = 1; d <= daysInMonth; d++) {
            var col = (startOffset + d - 1) % 7
            cells.push({ day: String(d), isSun: col === 6, isToday: d === nowDate.getDate() })
        }
        return cells
    }

    Loader {
        anchors.fill: parent
        sourceComponent: card.sizeMode === "2x1" ? comp2x1 : (card.sizeMode === "4x2" ? comp4x2 : comp2x2)
    }

    Component {
        id: comp2x1
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 16; spacing: 12
            Rectangle {
                Layout.preferredWidth: 56; Layout.preferredHeight: 56; radius: 28
                color: card.useLight ? "#e5e7eb" : Qt.alpha(Theme.uiText, 0.12)
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: String(card.nowDate.getDate()); color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 22; font.bold: true }
            }
            ColumnLayout {
                spacing: 1
                Text { textFormat: Text.PlainText; text: card.monthsShort[card.nowDate.getMonth()]; color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 16; font.bold: true }
                Text { textFormat: Text.PlainText; text: card.weekFull[card.nowDate.getDay()]; color: card.fgSecondary; font.family: "sans-serif"; font.pixelSize: 12 }
            }
        }
    }

    Component {
        id: comp2x2
        Item {
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 2
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: card.monthsShort[card.nowDate.getMonth()] + " " + card.nowDate.getFullYear(); color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 14; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: card.weekFull[card.nowDate.getDay()]; color: card.fgSecondary; font.family: "sans-serif"; font.pixelSize: 13 }
                Text { Layout.alignment: Qt.AlignHCenter; textFormat: Text.PlainText; text: String(card.nowDate.getDate()); color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 56; font.bold: true }
            }
        }
    }

    Component {
        id: comp4x2
        RowLayout {
            anchors.fill: parent; anchors.margins: 14; spacing: 14

            GridLayout {
                Layout.preferredWidth: 158; Layout.fillHeight: true
                columns: 7; rowSpacing: 1; columnSpacing: 1
                Repeater {
                    model: card.weekDays
                    delegate: Text {
                        required property string modelData; required property int index
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText
                        text: modelData; color: index === 6 ? card.sunColor : card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 9; font.bold: true
                    }
                }
                Repeater {
                    model: card.buildMonthCells()
                    delegate: Item {
                        required property var modelData
                        Layout.fillWidth: true; Layout.preferredHeight: 19
                        Rectangle { visible: parent.modelData.isToday; anchors.centerIn: parent; width: 17; height: 17; radius: 5; color: card.useLight ? "#111318" : Theme.uiAccent }
                        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: parent.modelData.day; color: parent.modelData.isToday ? (card.useLight ? "#ffffff" : Theme.uiBg) : (parent.modelData.isSun ? card.sunColor : card.fgPrimary); font.family: "sans-serif"; font.pixelSize: 9; font.bold: parent.modelData.isToday }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    Text { textFormat: Text.PlainText; text: card.nowDate.getDate() + " " + card.monthsShort[card.nowDate.getMonth()]; color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 15; font.bold: true }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14; color: card.styleMode === "auto" ? Theme.uiAccent : "#4f86f7"
                        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "+"; color: card.styleMode === "auto" ? card.onAccent(Theme.uiAccent) : "#ffffff"; font.pixelSize: 18; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: card.addRequested() }
                    }
                }

                Column {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 5
                    Text {
                        visible: !card.reminders || card.reminders.length === 0
                        textFormat: Text.PlainText
                        text: "Сегодня нет событий"
                        color: card.fgSecondary; font.family: "sans-serif"; font.pixelSize: 12
                    }
                    Repeater {
                        model: card.reminders ? card.reminders.slice(0, 4) : []
                        delegate: RowLayout {
                            required property var modelData
                            width: parent.width; spacing: 6
                            Rectangle { Layout.preferredWidth: 4; Layout.preferredHeight: 12; radius: 2; color: card.styleMode === "auto" ? Theme.uiAccent : "#4f86f7" }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: parent.modelData.title; color: card.fgPrimary; font.family: "sans-serif"; font.pixelSize: 11; font.strikeout: !!parent.modelData.done }
                            Text { textFormat: Text.PlainText; text: parent.modelData.time || ""; color: card.fgSecondary; font.family: "sans-serif"; font.pixelSize: 10 }
                        }
                    }
                }
            }
        }
    }
}
