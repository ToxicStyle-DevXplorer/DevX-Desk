// =========================================================================
// [UI] DEVX SCREENSHOT — TOP OPTIONS & QUICK TOGGLES CARD
// =========================================================================
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"
import "../Shared"

    Rectangle {
        id: topHeaderCard
    required property var host
    readonly property var root: host
        visible: !root.actionRunning
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: root.dockPosition === "top" ? undefined : parent.top
        anchors.bottom: root.dockPosition === "top" ? parent.bottom : undefined
        anchors.topMargin: root.dockPosition === "top" ? 0 : 20
        anchors.bottomMargin: root.dockPosition === "top" ? 20 : 0
        height: 44
        width: topHeaderRow.implicitWidth + 20
        radius: root.cardRadius
        color: root.bgCard
        border.width: 1
        border.color: root.borderCard

        Row {
            id: topHeaderRow
            anchors.centerIn: parent
            spacing: 10

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28
                radius: 8
                color: root.accentSoft

                Canvas {
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    property color c: root.accent
                    onCChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, 15, 15);
                        ctx.strokeStyle = c;
                        ctx.lineWidth = 1.6;
                        ctx.beginPath();
                        ctx.moveTo(2, 5); ctx.lineTo(2, 2); ctx.lineTo(5, 2);
                        ctx.moveTo(10, 2); ctx.lineTo(13, 2); ctx.lineTo(13, 5);
                        ctx.moveTo(13, 10); ctx.lineTo(13, 13); ctx.lineTo(10, 13);
                        ctx.moveTo(5, 13); ctx.lineTo(2, 13); ctx.lineTo(2, 10);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.arc(7.5, 7.5, 2.2, 0, Math.PI * 2);
                        ctx.stroke();
                    }
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                Text {
                    text: "Screenshot"
                    font { family: root.fontSansName; pixelSize: 12; bold: true }
                    color: root.fg
                }
                Text {
                    text: root.imgWidth + "×" + root.imgHeight + " · " + (root.saveToFile ? "Save" : "Clipboard only")
                    font { family: root.fontSansName; pixelSize: 10 }
                    color: root.fgMuted
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 20
                color: root.borderCard
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 28
                width: prefsBtnRow.implicitWidth + 16
                radius: 9
                color: root.quickPrefsOpen ? root.accentSoftHover : (prefsMa.containsMouse ? root.accentSoft : "transparent")
                border.width: root.quickPrefsOpen ? 1 : 0
                border.color: root.accent

                Row {
                    id: prefsBtnRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "⚙"
                        font { family: Theme.fontMono; pixelSize: 12 }
                        color: root.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Options"
                        font { family: root.fontSansName; pixelSize: 11; bold: true }
                        color: root.fg
                    }
                }

                MouseArea {
                    id: prefsMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.quickPrefsOpen = !root.quickPrefsOpen
                }
            }
        }
    }

