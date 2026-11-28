import QtQuick
import "../../theme"

Column {
    anchors.fill: parent
    spacing: 8

    Text {
        text: "TODAY CLASSES"
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: 10
        font.bold: true
    }
    Repeater {
        model: [
            { t: "09:00", s: "Calculus 1", r: "B-204" },
            { t: "10:30", s: "OOP 1 (C++)", r: "A-108" },
            { t: "13:00", s: "Intro to IT", r: "C-301" }
        ]
        Row {
            spacing: 8
            Text { text: modelData.t; color: Theme.accentPrimary; font.family: Theme.fontMono; font.pixelSize: 11 }
            Text { text: modelData.s; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 11 }
        }
    }
}
