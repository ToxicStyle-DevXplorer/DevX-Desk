import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../theme"
import "../../services"

Item {
    id: root
    property string filterId: "feeds"
    property string icon: SystemState.torrentActiveCount > 0 ? "󰇚" : "󰖟"
    property string label: "FEEDS"
    property bool expanded: false
    readonly property real expandedHeight: 192
    signal requestCollapse()

    // --- Защита от повторного спама сетевого обновления ---
    property bool isSyncCooldown: false

    // Статичная модель ключей валют (делегаты создаются 1 раз и никогда не пересоздаются)
    readonly property var fxDefinitions: [
        { pair: "USD/UZS", key: "fxUsdUzs", prefix: "" },
        { pair: "EUR/USD", key: "fxEurUsd", prefix: "$" },
        { pair: "BTC",     key: "fxBtcUsd", prefix: "" },
        { pair: "TON",     key: "fxTonUsd", prefix: "" }
    ]

    Timer {
        id: syncCooldownTimer
        interval: 4000
        onTriggered: root.isSyncCooldown = false
    }

    function triggerFeedsSync(showOsd) {
        if (root.isSyncCooldown) return;
        root.isSyncCooldown = true;
        syncCooldownTimer.restart();
        SystemState.refreshFeeds();
        if (showOsd) {
            SystemState.showHwOsd("󰖟", "FEEDS SYNC", "UPDATING FX, TORRENTS & RSS", false);
        }
    }

    function onMiddleAction() {
        triggerFeedsSync(true);
    }

    // =========================================================================
    // КОМПАКТНЫЙ ВИД (АКТИВНЫЕ ТОРРЕНТЫ ИЛИ КУРСЫ ВАЛЮТ)
    // =========================================================================
    property Component compactView: Row {
        spacing: 7

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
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
            maximumLineCount: 1
            width: implicitWidth > 220 ? 220 : implicitWidth
        }
    }

    // =========================================================================
    // РАСКРЫТЫЙ ВИД (КУРСЫ ВАЛЮТ + ТОРРЕНТЫ + GITHUB УВЕДОМЛЕНИЯ + RSS)
    // =========================================================================
    property Component expandedView: Item {
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 5

            // =================================================================
            // РЯД 1: ВАЛЮТЫ И КРИПТО (СТАТИЧНЫЙ REPEATER БЕЗ ПЕРЕСОЗДАНИЯ)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: root.fxDefinitions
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
                                text: modelData.prefix + (SystemState[modelData.key] || "--")
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.accentPrimary
                            }
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 2: ТОРРЕНТ-КЛИЕНТ И GITHUB NOTIFICATIONS
            // =================================================================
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
                        onClicked: {
                            root.requestCollapse();
                            Quickshell.execDetached(["xdg-open", "https://github.com/notifications"]);
                        }
                    }
                }
            }

            // =================================================================
            // РЯД 3: RSS ЗАГОЛОВОК И КНОПКА СИНХРОНИЗАЦИИ
            // =================================================================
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
                        color: root.isSyncCooldown ? Theme.accentPrimary : Theme.bgCard
                        border.width: 1
                        border.color: root.isSyncCooldown ? Theme.accentPrimary : Theme.borderDefault

                        Text {
                            id: refLbl
                            anchors.centerIn: parent
                            text: root.isSyncCooldown ? "WAIT" : "SYNC"
                            font.family: Theme.fontMono
                            font.pixelSize: 7
                            font.bold: true
                            color: root.isSyncCooldown ? Theme.bgBase : Theme.accentPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.triggerFeedsSync(false)
                        }
                    }
                }
            }
        }
    }
}