import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    required property var cc
    Layout.fillWidth: true
    Layout.preferredHeight: 162
    radius: Theme.radiusInner
    color: Theme.bgCard
    border.width: 1
    border.color: Theme.borderDefault

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: cc.monthNames[cc.viewMonth] + " " + cc.viewYear
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                color: Theme.textPrimary
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "<"
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.bold: true
                color: Theme.textSecondary
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cc.prevMonth()
                }
            }
            Text {
                text: ">"
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.bold: true
                color: Theme.textSecondary
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cc.nextMonth()
                }
            }
        }

        Grid {
            Layout.fillWidth: true
            columns: 7
            Repeater {
                model: ["M", "T", "W", "T", "F", "S", "S"]
                delegate: Item {
                    width: parent.width / 7
                    height: 14
                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.textSecondary
                    }
                }
            }
        }

        Grid {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            Repeater {
                model: cc.calDays
                delegate: Item {
                    width: parent.width / 7
                    height: 20

                    Rectangle {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        radius: 9
                        color: modelData.today ? Theme.accentPrimary : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modelData.day
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: modelData.today
                            color: modelData.today
                                   ? Theme.bgBase
                                   : (modelData.current ? Theme.textPrimary : Theme.matrixOff)
                        }
                    }
                }
            }
        }
    }
}
