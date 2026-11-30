import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

PanelWindow {
    id: notifWindow

    visible: NotifService.popups.count > 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        right: true
    }

    margins {
        top: 12
        right: 12
    }

    implicitWidth: 340
    implicitHeight: notifCol.implicitHeight + 10
    color: "transparent"

    Column {
        id: notifCol
        width: parent.width
        spacing: 8

        Repeater {
            model: NotifService.popups
            delegate: Rectangle {
                id: toastCard
                readonly property int nid: model.notifId
                readonly property var parsedActions: {
                    try { return JSON.parse(model.actionsJson || "[]"); }
                    catch (e) { return []; }
                }

                width: notifCol.width
                height: cardContent.implicitHeight + 24
                radius: Theme.radiusInner
                clip: true
                color: Theme.bgBase
                border.width: 1
                border.color: model.urgency === 2 ? Theme.accentPrimary : Theme.borderActive

                Timer {
                    interval: 5500
                    running: true
                    onTriggered: NotifService.dismissById(toastCard.nid)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotifService.dismissById(toastCard.nid)
                }

                Column {
                    id: cardContent
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 4

                    Row {
                        width: parent.width

                        Text {
                            width: parent.width - 20
                            text: model.appName.toUpperCase()
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.accentPrimary
                            elide: Text.ElideRight
                        }

                        Text {
                            width: 20
                            horizontalAlignment: Text.AlignRight
                            text: "×"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: Theme.textSecondary
                        }
                    }

                    Text {
                        width: parent.width
                        visible: model.summary !== ""
                        text: model.summary
                        font.family: Theme.fontDisplay
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        visible: model.body !== ""
                        text: model.body
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        color: Theme.textSecondary
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }

                    Flow {
                        width: parent.width
                        visible: toastCard.parsedActions.length > 0
                        spacing: 6
                        topPadding: 4

                        Repeater {
                            model: toastCard.parsedActions
                            delegate: Rectangle {
                                height: 22
                                width: actTxt.implicitWidth + 14
                                radius: 6
                                color: actMouse.containsMouse ? Theme.accentPrimary : Theme.bgElevated
                                border.width: 1
                                border.color: actMouse.containsMouse ? Theme.accentPrimary : Theme.borderDefault

                                Text {
                                    id: actTxt
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: actMouse.containsMouse ? Theme.bgBase : Theme.textPrimary
                                }

                                MouseArea {
                                    id: actMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NotifService.invokeAction(toastCard.nid, index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
