// =========================================================================
// [UI] DEVX SCREENSHOT — TOP OPTIONS & QUICK TOGGLES CARD
// =========================================================================
pragma ComponentBehavior: Bound
import QtQuick
import "../../theme"

Rectangle {
    id: topHeaderCard
    required property var host

    visible: !host.actionRunning
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: host.dockPosition === "top" ? undefined : parent.top
    anchors.bottom: host.dockPosition === "top" ? parent.bottom : undefined
    anchors.topMargin: host.dockPosition === "top" ? 0 : 20
    anchors.bottomMargin: host.dockPosition === "top" ? 20 : 0
    height: 44
    width: topHeaderRow.implicitWidth + 20
    radius: host.cardRadius
    color: host.bgCard
    border.width: 1
    border.color: host.borderCard

    Row {
        id: topHeaderRow
        anchors.centerIn: parent
        spacing: 10

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            radius: 8
            color: topHeaderCard.host.accentSoft

            Text {
                anchors.centerIn: parent
                text: "\uf030"
                textFormat: Text.PlainText
                font.family: Theme.fontMono
                font.pixelSize: 13
                color: topHeaderCard.host.accentFg
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Text {
                text: "Screenshot"
                textFormat: Text.PlainText
                font.family: topHeaderCard.host.fontSansName
                font.pixelSize: 12
                font.bold: true
                color: topHeaderCard.host.fg
            }
            Text {
                text: topHeaderCard.host.imgWidth + "×" + topHeaderCard.host.imgHeight + " · "
                      + (topHeaderCard.host.saveToFile ? "Save" : "Clipboard only")
                textFormat: Text.PlainText
                font.family: topHeaderCard.host.fontSansName
                font.pixelSize: 10
                color: topHeaderCard.host.fgMuted
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 20
            color: topHeaderCard.host.borderCard
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            width: prefsBtnRow.implicitWidth + 16
            radius: 9
            color: topHeaderCard.host.quickPrefsOpen
                   ? topHeaderCard.host.accentSoftHover
                   : (prefsMa.containsMouse ? topHeaderCard.host.accentSoft : "transparent")
            border.width: topHeaderCard.host.quickPrefsOpen ? 1 : 0
            border.color: topHeaderCard.host.accent

            Row {
                id: prefsBtnRow
                anchors.centerIn: parent
                spacing: 5
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⚙"
                    textFormat: Text.PlainText
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: topHeaderCard.host.accentFg
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Options"
                    textFormat: Text.PlainText
                    font.family: topHeaderCard.host.fontSansName
                    font.pixelSize: 11
                    font.bold: true
                    color: topHeaderCard.host.fg
                }
            }

            MouseArea {
                id: prefsMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: topHeaderCard.host.quickPrefsOpen = !topHeaderCard.host.quickPrefsOpen
            }
        }
    }
}
