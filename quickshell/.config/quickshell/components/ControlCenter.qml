import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import "../theme"
import "../services"

PanelWindow {
    id: ccWindow

    visible: SystemState.controlCenterOpen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        right: true
    }

    margins {
        top: 56
        right: 14
    }

    implicitWidth: 380
    implicitHeight: Math.min(720, mainCol.implicitHeight + 32)
    color: "transparent"

    property var activePlayer: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusOuter
        color: Theme.bgBase
        border.width: 1
        border.color: Theme.borderActive

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "CONTROL CENTER"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.accentPrimary
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    height: 24
                    width: wallBtnTxt.implicitWidth + 16
                    radius: 8
                    color: Theme.bgCard
                    border.width: 1
                    border.color: Theme.borderDefault

                    Text {
                        id: wallBtnTxt
                        anchors.centerIn: parent
                        text: "WALLPAPERS [W]"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.toggleWallpaperPicker()
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                visible: ccWindow.activePlayer !== null
                height: 76
                radius: Theme.radiusInner
                color: Theme.bgCard
                border.width: 1
                border.color: Theme.borderDefault

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    Rectangle {
                        width: 54
                        height: 54
                        radius: 8
                        color: Theme.bgElevated
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: ccWindow.activePlayer ? ccWindow.activePlayer.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: ccWindow.activePlayer ? (ccWindow.activePlayer.trackTitle || "Unknown Track") : ""
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: ccWindow.activePlayer ? (ccWindow.activePlayer.trackArtist || ccWindow.activePlayer.identity) : ""
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textSecondary
                            elide: Text.ElideRight
                        }

                        Row {
                            spacing: 14
                            Layout.topMargin: 4

                            Text {
                                text: "⏮"
                                font.pixelSize: 13
                                color: Theme.textPrimary
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (ccWindow.activePlayer) ccWindow.activePlayer.previous()
                                }
                            }

                            Text {
                                text: ccWindow.activePlayer && ccWindow.activePlayer.isPlaying ? "⏸" : "▶"
                                font.pixelSize: 13
                                color: Theme.accentPrimary
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (ccWindow.activePlayer) ccWindow.activePlayer.togglePlaying()
                                }
                            }

                            Text {
                                text: "⏭"
                                font.pixelSize: 13
                                color: Theme.textPrimary
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (ccWindow.activePlayer) ccWindow.activePlayer.next()
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: powerCol.implicitHeight + 20
                radius: Theme.radiusInner
                color: Theme.bgCard
                border.width: 1
                border.color: Theme.borderDefault

                ColumnLayout {
                    id: powerCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "POWER & BATTERY"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.textSecondary
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            visible: SystemState.hasBattery
                            height: 20
                            width: limTxt.implicitWidth + 12
                            radius: 6
                            color: SystemState.chargeThreshold === 75 ? Theme.accentPrimary : Theme.bgElevated
                            Text {
                                id: limTxt
                                anchors.centerIn: parent
                                text: "LIMIT: " + SystemState.chargeThreshold + "%"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: SystemState.chargeThreshold === 75 ? Theme.bgBase : Theme.textPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemState.toggleChargeLimit()
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [
                                { "id": "power-saver", "label": "SAVER" },
                                { "id": "balanced",    "label": "BALANCED" },
                                { "id": "performance", "label": "PERF" }
                            ]
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 26
                                radius: 8
                                property bool active: SystemState.powerProfile === modelData.id
                                color: active ? Theme.accentPrimary : Theme.bgElevated

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: active ? Theme.bgBase : Theme.textSecondary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemState.setPowerProfile(modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    height: 115
                    radius: Theme.radiusInner
                    color: Theme.bgCard
                    border.width: 1
                    border.color: SystemState.wifiEnabled ? Theme.borderActive : Theme.borderDefault

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "WI-FI"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: SystemState.wifiEnabled ? Theme.accentPrimary : Theme.textSecondary
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: SystemState.wifiEnabled ? "ON" : "OFF"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: SystemState.wifiEnabled ? Theme.textPrimary : Theme.textSecondary
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemState.toggleWifi()
                                }
                            }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            visible: SystemState.wifiEnabled
                            model: SystemState.wifiList
                            delegate: Text {
                                width: ListView.view.width
                                text: (modelData.active ? "● " : "○ ") + modelData.ssid
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: modelData.active ? Theme.accentPrimary : Theme.textPrimary
                                elide: Text.ElideRight

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (!modelData.active) SystemState.connectWifi(modelData.ssid)
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 115
                    radius: Theme.radiusInner
                    color: Theme.bgCard
                    border.width: 1
                    border.color: SystemState.btEnabled ? Theme.borderActive : Theme.borderDefault

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "BLUETOOTH"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: SystemState.btEnabled ? Theme.accentPrimary : Theme.textSecondary
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: SystemState.btEnabled ? "ON" : "OFF"
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: SystemState.btEnabled ? Theme.textPrimary : Theme.textSecondary
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemState.toggleBluetooth()
                                }
                            }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            visible: SystemState.btEnabled
                            model: SystemState.btDevices
                            delegate: Text {
                                width: ListView.view.width
                                text: (modelData.connected ? "● " : "○ ") + modelData.name
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                color: modelData.connected ? Theme.accentPrimary : Theme.textPrimary
                                elide: Text.ElideRight

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemState.toggleBtDevice(modelData.mac, modelData.connected)
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 185
                radius: Theme.radiusInner
                color: Theme.bgCard
                border.width: 1
                border.color: Theme.borderDefault

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "NOTIFICATIONS (" + NotifService.history.count + ")"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.textSecondary
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            visible: NotifService.history.count > 0
                            text: "CLEAR ALL"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.accentPrimary
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotifService.clearHistory()
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: NotifService.history.count === 0
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "NO RECENT NOTIFICATIONS"
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        color: Theme.textSecondary
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: NotifService.history.count > 0
                        clip: true
                        spacing: 6
                        model: NotifService.history

                        delegate: Rectangle {
                            width: ListView.view.width
                            height: histCol.implicitHeight + 12
                            radius: 8
                            color: Theme.bgElevated

                            Column {
                                id: histCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 6
                                spacing: 2

                                RowLayout {
                                    width: parent.width
                                    Text {
                                        text: model.appName.toUpperCase()
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.accentPrimary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: model.time
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        color: Theme.textSecondary
                                    }
                                }

                                Text {
                                    width: parent.width
                                    visible: model.summary !== ""
                                    text: model.summary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    visible: model.body !== ""
                                    text: model.body
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    color: Theme.textSecondary
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
