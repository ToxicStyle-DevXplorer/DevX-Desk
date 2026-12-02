import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../theme"
import "../../services"

Item {
    id: root
    property bool expanded: false
    property real expandedHeight: 192
    signal requestCollapse()
    property string filterId: "feeds"
    property string icon: "󰖟"
    property string label: "FEEDS"

    function onMiddleAction() {
        SystemState.refreshFeeds();
        SystemState.showHwOsd("󰖟", "FEEDS SYNC", "UPDATING FX, TORRENTS & RSS", false);
    }

    property Component compactView: Row {
        spacing: 7

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: SystemState.torrentActiveCount > 0 ? "󰇚" : "󰖟"
            font.family: Theme.fontMono
            font.pixelSize: 12
            color: SystemState.torrentActiveCount > 0 ? "#22C55E" : Theme.accentPrimary
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: SystemState.torrentActiveCount > 0
                  ? ("DL " + SystemState.torrentSpeed + " • BTC " + SystemState.fxBtcUsd)
                  : ("USD " + SystemState.fxUsdUzs + " • BTC " + SystemState.fxBtcUsd)
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.bold: true
            color: Theme.textPrimary
            elide: Text.ElideRight
            width: Math.min(220, implicitWidth)
        }
    }

    property Component expandedView: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: [
                        { pair: "USD/UZS", val: SystemState.fxUsdUzs },
                        { pair: "EUR/USD", val: "$" + SystemState.fxEurUsd },
                        { pair: "BTC",     val: SystemState.fxBtcUsd },
                        { pair: "TON",     val: SystemState.fxTonUsd }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: 7
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: Theme.borderDefault

                        Column {
                            anchors.centerIn: parent
                            spacing: 1
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.pair
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                font.bold: true
                                color: Theme.textSecondary
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.val
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.accentPrimary
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    radius: 7
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: SystemState.torrentActiveCount > 0 ? "#22C55E" : Theme.borderDefault

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 6

                        Text {
                            text: "󰇚"
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                            color: SystemState.torrentActiveCount > 0 ? "#22C55E" : Theme.textSecondary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: "TORRENTS (" + SystemState.torrentActiveCount + ") • " + SystemState.torrentSpeed
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.bold: true
                                color: SystemState.torrentActiveCount > 0 ? "#4ADE80" : Theme.textSecondary
                            }
                            Text {
                                text: SystemState.torrentSummary
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 112
                    Layout.preferredHeight: 38
                    radius: 7
                    color: Theme.bgElevated
                    border.width: 1
                    border.color: SystemState.ghUnreadCount > 0 ? Theme.accentPrimary : Theme.borderDefault

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 5

                        Text {
                            text: "󰊤"
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                            color: SystemState.ghUnreadCount > 0 ? Theme.accentPrimary : Theme.textSecondary
                        }

                        Column {
                            spacing: 1
                            Text {
                                text: "GITHUB"
                                font.family: Theme.fontMono
                                font.pixelSize: 7
                                font.bold: true
                                color: Theme.textSecondary
                            }
                            Text {
                                text: SystemState.ghUnreadCount + " UNREAD"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                                color: SystemState.ghUnreadCount > 0 ? Theme.accentPrimary : Theme.textPrimary
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["xdg-open", "https://github.com/notifications"])
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 7
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.borderDefault

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 7
                    anchors.rightMargin: 6
                    spacing: 6

                    Text {
                        text: "󰑫 RSS"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.bold: true
                        color: "#F59E0B"
                    }

                    Text {
                        text: SystemState.rssHeadline
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        color: Theme.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        Layout.preferredHeight: 18
                        Layout.preferredWidth: refLbl.implicitWidth + 10
                        radius: 4
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderDefault

                        Text {
                            id: refLbl
                            anchors.centerIn: parent
                            text: "SYNC"
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: Theme.accentPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.refreshFeeds()
                        }
                    }
                }
            }
        }
    }
}