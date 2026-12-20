// =========================================================================
// [UI] STUDIO DEPENDENCY CARD — Graceful Degradation Missing-Package Card
// Displays install command, copy button & re-check without crashing shell.
// =========================================================================
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../services"

Rectangle {
    id: depCard

    property string studioId: ""
    property string engineId: ""
    readonly property var info: engineId !== ""
                                ? StudioDepsService.engineMissingInfo(studioId, engineId)
                                : StudioDepsService.missingInfo(studioId)
    readonly property var badges: StudioDepsService.engineBadges(studioId)

    visible: info.missing
    Layout.fillWidth: true
    implicitHeight: depCol.implicitHeight + 28
    radius: Theme.uiRad(12)
    color: Qt.alpha(Theme.uiWarning, Theme.uiIsDark ? 0.14 : 0.10)
    border.width: 1
    border.color: Qt.alpha(Theme.uiWarning, 0.55)

    property bool copied: false
    Timer { id: copiedTimer; interval: 1800; onTriggered: depCard.copied = false }
    Process { id: copyCmdProc }

    ColumnLayout {
        id: depCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: 14
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: "\uf071"
                color: Theme.uiWarning
                font.family: Theme.uiFontMono
                font.pixelSize: 14
            }
            Text {
                Layout.fillWidth: true
                text: depCard.info.title
                color: Theme.uiText
                font.family: Theme.uiFontDisplay
                font.pixelSize: 13
                font.bold: true
                elide: Text.ElideRight
            }
        }

        Text {
            visible: depCard.info.note !== ""
            Layout.fillWidth: true
            text: depCard.info.note
            color: Theme.uiTextDim
            font.family: Theme.uiFontDisplay
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        // Command box
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: Theme.uiRad(8)
            color: Theme.uiIsDark ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(0, 0, 0, 0.06)
            border.width: 1
            border.color: Theme.uiBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: depCard.info.cmd
                    color: Theme.uiText
                    font.family: Theme.uiFontMono
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Rectangle {
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: cpTxt.implicitWidth + 14
                    radius: Theme.uiRad(6)
                    color: cpM.containsMouse ? Qt.alpha(Theme.uiAccent, 0.25) : Qt.alpha(Theme.uiAccent, 0.14)
                    border.width: 1
                    border.color: Qt.alpha(Theme.uiAccent, 0.55)
                    Text {
                        id: cpTxt
                        anchors.centerIn: parent
                        text: depCard.copied ? "Скопировано" : "Копировать"
                        color: Theme.uiAccent
                        font.family: Theme.uiFontDisplay
                        font.pixelSize: 10
                        font.bold: true
                    }
                    MouseArea {
                        id: cpM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            copyCmdProc.command = ["wl-copy", depCard.info.cmd];
                            copyCmdProc.running = false;
                            copyCmdProc.running = true;
                            depCard.copied = true;
                            copiedTimer.restart();
                        }
                    }
                }
            }
        }

        // Engine status chips + Re-check button
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Flow {
                Layout.fillWidth: true
                spacing: 5
                Repeater {
                    model: depCard.badges
                    delegate: Rectangle {
                        required property var modelData
                        height: 22
                        width: bTxt.implicitWidth + 12
                        radius: Theme.uiRad(5)
                        color: modelData.ok ? Qt.alpha(Theme.uiSuccess, 0.15) : Qt.alpha(Theme.uiText, 0.06)
                        border.width: 1
                        border.color: modelData.ok ? Qt.alpha(Theme.uiSuccess, 0.55) : Theme.uiBorder
                        Text {
                            id: bTxt
                            anchors.centerIn: parent
                            text: (modelData.ok ? "✓ " : "× ") + modelData.name
                            color: modelData.ok ? Theme.uiSuccess : Theme.uiTextDim
                            font.family: Theme.uiFontMono
                            font.pixelSize: 10
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredHeight: 24
                Layout.preferredWidth: reTxt.implicitWidth + 14
                radius: Theme.uiRad(6)
                color: reM.containsMouse ? Qt.alpha(Theme.uiText, 0.12) : Qt.alpha(Theme.uiText, 0.06)
                border.width: 1
                border.color: Theme.uiBorder
                Text {
                    id: reTxt
                    anchors.centerIn: parent
                    text: "Перепроверить"
                    color: Theme.uiText
                    font.family: Theme.uiFontDisplay
                    font.pixelSize: 10
                    font.weight: Font.Medium
                }
                MouseArea {
                    id: reM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: StudioDepsService.refresh()
                }
            }
        }
    }
}
