import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

Rectangle {
    required property var cc
    Layout.fillWidth: true
    Layout.preferredHeight: 88
    radius: Theme.radiusInner
    color: Theme.bgCard
    border.width: 1
    border.color: Theme.borderDefault
    clip: true

    // Переключатель стилей часов в правом верхнем углу
    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 8
        anchors.rightMargin: 9
        spacing: 4
        z: 10

        Rectangle {
            width: 16
            height: 16
            radius: 5
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault
            Text {
                anchors.centerIn: parent
                text: "<"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: Theme.textSecondary
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: cc.clockStyleIndex = (cc.clockStyleIndex - 1 + cc.clockStyles.length) % cc.clockStyles.length
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: cc.clockStyles[cc.clockStyleIndex]
            font.family: Theme.fontMono
            font.pixelSize: 7
            font.bold: true
            color: Theme.textSecondary
        }

        Rectangle {
            width: 16
            height: 16
            radius: 5
            color: Theme.bgElevated
            border.width: 1
            border.color: Theme.borderDefault
            Text {
                anchors.centerIn: parent
                text: ">"
                font.family: Theme.fontMono
                font.pixelSize: 9
                font.bold: true
                color: Theme.textSecondary
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: cc.clockStyleIndex = (cc.clockStyleIndex + 1) % cc.clockStyles.length
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 3

        // СТИЛЬ 0: MODERN (Современный крупный + неоновый бейдж секунд + прогресс минуты)
        Item {
            visible: cc.clockStyleIndex === 0
            Layout.fillWidth: true
            Layout.preferredHeight: 38

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Text {
                    text: Qt.formatTime(cc.now, SystemState.cfgTime24h ? "HH" : "hh")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 28
                    font.bold: true
                    color: Theme.textPrimary
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: ":"
                    font.family: Theme.fontDisplay
                    font.pixelSize: 24
                    font.bold: true
                    color: Theme.accentPrimary
                    opacity: (cc.now.getSeconds() % 2 === 0) ? 1.0 : 0.45
                }

                Text {
                    text: Qt.formatTime(cc.now, "mm")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 28
                    font.weight: Font.Medium
                    color: Theme.textPrimary
                }

                // Неоновая капсула секунд
                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 4
                    width: 22
                    height: 15
                    radius: 5
                    color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.16)
                    border.width: 1
                    border.color: Theme.accentPrimary

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -2
                        radius: 7
                        color: "transparent"
                        border.width: 1.5
                        border.color: Theme.accentPrimary
                        opacity: 0.35
                    }

                    Text {
                        anchors.centerIn: parent
                        text: Qt.formatTime(cc.now, "ss")
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.accentPrimary
                    }
                }
            }

            // Тонкая неоновая шкала прогресса текущей минуты
            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: 124
                height: 2
                radius: 1
                color: Theme.bgElevated

                Rectangle {
                    width: parent.width * (cc.now.getSeconds() / 59.0)
                    height: parent.height
                    radius: 1
                    color: Theme.accentPrimary
                }
            }
        }

        // СТИЛЬ 1: DIGITAL (Электронное табло с фантомными сегментами 88:88)
        Item {
            visible: cc.clockStyleIndex === 1
            Layout.fillWidth: true
            Layout.preferredHeight: 38

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 138
                height: 32
                radius: 6
                color: Theme.bgBase
                border.width: 1
                border.color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.45)

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "88:88"
                    font.family: Theme.fontMono
                    font.pixelSize: 22
                    font.bold: true
                    color: Theme.matrixOff
                    opacity: 0.45
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatTime(cc.now, SystemState.cfgTime24h ? "HH:mm" : "hh:mm")
                    font.family: Theme.fontMono
                    font.pixelSize: 22
                    font.bold: true
                    color: Theme.textPrimary
                }

                // Неоновые секунды справа внутри табло
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 5
                    text: Qt.formatTime(cc.now, "ss")
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.accentPrimary
                    style: Text.Outline
                    styleColor: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.35)
                }
            }
        }

        // СТИЛЬ 2: PIXEL (Пиксельный ретро-блок с шаговыми точками секунд)
        Item {
            visible: cc.clockStyleIndex === 2
            Layout.fillWidth: true
            Layout.preferredHeight: 38

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Rectangle {
                    width: 44
                    height: 30
                    radius: 3
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderActive
                    Text {
                        anchors.centerIn: parent
                        text: Qt.formatTime(cc.now, SystemState.cfgTime24h ? "HH" : "hh")
                        font.family: Theme.fontMono
                        font.pixelSize: 21
                        font.bold: true
                        font.letterSpacing: 1.5
                        color: Theme.textPrimary
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Rectangle { width: 4; height: 4; color: Theme.accentPrimary }
                    Rectangle { width: 4; height: 4; color: Theme.accentPrimary }
                }

                Rectangle {
                    width: 44
                    height: 30
                    radius: 3
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: Theme.borderActive
                    Text {
                        anchors.centerIn: parent
                        text: Qt.formatTime(cc.now, "mm")
                        font.family: Theme.fontMono
                        font.pixelSize: 21
                        font.bold: true
                        font.letterSpacing: 1.5
                        color: Theme.textPrimary
                    }
                }

                // Неоновый пиксельный блок секунд
                Rectangle {
                    width: 28
                    height: 30
                    radius: 3
                    color: Qt.rgba(Theme.accentPrimary.r, Theme.accentPrimary.g, Theme.accentPrimary.b, 0.18)
                    border.width: 1
                    border.color: Theme.accentPrimary
                    Text {
                        anchors.centerIn: parent
                        text: Qt.formatTime(cc.now, "ss")
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.accentPrimary
                    }
                }
            }
        }

        // СТИЛЬ 3: DEFAULT (Классический как в исходнике + неоновые секунды)
        Row {
            visible: cc.clockStyleIndex === 3
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            spacing: 4

            Text {
                text: Qt.formatTime(cc.now, SystemState.cfgTime24h ? "HH:mm" : "hh:mm AP")
                font.family: Theme.fontMono
                font.pixelSize: SystemState.cfgTime24h ? 27 : 21
                font.bold: true
                color: Theme.textPrimary
            }

            Item {
                width: 22
                height: 20
                Rectangle {
                    anchors.centerIn: parent
                    width: 20
                    height: 15
                    radius: 4
                    color: Theme.accentPrimary
                    opacity: 0.2
                }
                Text {
                    anchors.centerIn: parent
                    text: Qt.formatTime(cc.now, "ss")
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.accentPrimary
                }
            }
        }

        Text {
            text: cc.dayNames[cc.now.getDay()] + ", " +
                  cc.now.getDate() + " " + cc.monthNames[cc.now.getMonth()]
            font.family: Theme.fontDisplay
            font.pixelSize: 11
            color: Theme.textSecondary
        }

        Row {
            spacing: 8
            Text {
                text: "󰃭 Week " + cc.weekNumber(cc.now)
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: Theme.textSecondary
            }
            Text {
                text: "󰥔 Day " + cc.dayOfYear(cc.now) + "/365"
                font.family: Theme.fontMono
                font.pixelSize: 9
                color: Theme.textSecondary
            }
        }
    }
}
