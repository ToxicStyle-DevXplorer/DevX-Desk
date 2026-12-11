import QtQuick
import QtQuick.Layouts

Rectangle {
    id: wc
    property var ui
    property string label: ""
    property int cardHeight: 204
    default property alias preview: wcPreview.data
    signal clicked()

    Layout.fillWidth: true
    Layout.preferredHeight: cardHeight
    radius: wc.ui.r(24)
    color: wcM.containsMouse ? wc.ui.glass(wc.ui.accent, 0.10) : wc.ui.glass(wc.ui.cSurface, 0.55)
    border.width: 1
    border.color: wcM.containsMouse ? wc.ui.accent : wc.ui.glass(wc.ui.cText, 0.06)
    scale: wcM.pressed ? 0.985 : 1.0
    Behavior on color { ColorAnimation { duration: wc.ui.dur(140) } }
    Behavior on border.color { ColorAnimation { duration: wc.ui.dur(140) } }
    Behavior on scale { NumberAnimation { duration: wc.ui.dur(180); easing.type: wc.ui.easeEmph } }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        Item {
            id: wcPreview
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 2
            spacing: 8
            Text {
                Layout.fillWidth: true
                text: wc.label
                color: wc.ui.cText
                font.family: wc.ui.fontUi
                font.pixelSize: wc.ui.fs(12)
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Rectangle {
                height: 24
                width: wcAddLbl.implicitWidth + 14
                radius: wc.ui.r(12)
                color: wcM.containsMouse ? wc.ui.accent : wc.ui.glass(wc.ui.accent, 0.14)
                Behavior on color { ColorAnimation { duration: wc.ui.dur(140) } }
                Text {
                    id: wcAddLbl
                    anchors.centerIn: parent
                    text: "+ Add"
                    color: wcM.containsMouse ? wc.ui.onAccent : wc.ui.accent
                    font.family: wc.ui.fontUi
                    font.pixelSize: wc.ui.fs(10)
                    font.bold: true
                }
            }
        }
    }

    MouseArea {
        id: wcM
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: wc.clicked()
    }
}
