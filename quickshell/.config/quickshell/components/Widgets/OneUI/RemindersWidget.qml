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
    signal toggleDone(string remId)

    function onAccent(c) {
        var lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        return lum > 0.56 ? "#111318" : "#ffffff"
    }

    readonly property bool useLight: styleMode === "light" || (styleMode === "auto" && !Theme.uiIsDark)
    readonly property color fgPrimary: useLight ? "#111318" : Theme.uiText
    readonly property color fgSecondary: useLight ? "#6b7280" : Theme.uiTextDim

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

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: card.sizeMode === "2x1" ? 12 : 16
        spacing: 8

        RowLayout {
            visible: card.sizeMode !== "2x1"
            Layout.fillWidth: true
            Text {
                textFormat: Text.PlainText
                text: card.sizeMode === "4x2" ? "All Reminders" : "All"
                color: card.fgPrimary; font.family: "sans-serif"
                font.pixelSize: card.sizeMode === "4x2" ? 15 : 14; font.bold: true
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 13
                color: card.styleMode === "auto" ? Theme.uiAccent : "#4f86f7"
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "+"; color: card.styleMode === "auto" ? card.onAccent(Theme.uiAccent) : "#ffffff"; font.pixelSize: 17; font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: card.addRequested() }
            }
        }

        Rectangle {
            visible: card.sizeMode !== "2x1"
            Layout.fillWidth: true; Layout.preferredHeight: 1
            color: card.useLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.alpha(Theme.uiText, 0.1)
        }

        Column {
            Layout.fillWidth: true; Layout.fillHeight: true
            spacing: card.sizeMode === "2x1" ? 4 : 8

            Repeater {
                model: card.reminders ? card.reminders.slice(0, 3) : []
                delegate: RowLayout {
                    id: remDel
                    required property var modelData
                    width: parent.width; spacing: 8

                    Rectangle {
                        readonly property int sz: card.sizeMode === "2x1" ? 12 : 16
                        Layout.preferredWidth: sz
                        Layout.preferredHeight: sz
                        radius: sz / 2
                        color: remDel.modelData.done ? "#4f86f7" : "transparent"
                        border.width: 1.5
                        border.color: remDel.modelData.done ? (card.styleMode === "auto" ? Theme.uiAccent : "#4f86f7") : card.fgSecondary
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.toggleDone(remDel.modelData.id)
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: parent.modelData.title
                        color: parent.modelData.done ? card.fgSecondary : card.fgPrimary
                        font.family: "sans-serif"
                        font.pixelSize: card.sizeMode === "2x1" ? 11 : 13
                        font.strikeout: !!parent.modelData.done
                    }

                    Text {
                        visible: card.sizeMode === "4x2"
                        textFormat: Text.PlainText
                        text: parent.modelData.time || ""
                        color: card.fgSecondary; font.family: "sans-serif"; font.pixelSize: 11
                    }
                }
            }
        }
    }
}
