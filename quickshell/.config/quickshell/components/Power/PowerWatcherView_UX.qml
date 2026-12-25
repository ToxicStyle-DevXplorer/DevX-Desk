pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../services"

Item {
    id: watcherRoot

    required property var power

    implicitHeight: watcherCol.implicitHeight

    readonly property var torrentHoldPresets: [
        { "sec": 30,  "label": "30s" },
        { "sec": 60,  "label": "1m"  },
        { "sec": 180, "label": "3m"  }
    ]

    readonly property var wifiMinPresets: [
        { "mins": 5,  "label": "5m"  },
        { "mins": 10, "label": "10m" },
        { "mins": 15, "label": "15m" },
        { "mins": 30, "label": "30m" }
    ]

    readonly property var batPresets: [
        { "pct": 10, "label": "10%" },
        { "pct": 15, "label": "15%" },
        { "pct": 20, "label": "20%" },
        { "pct": 25, "label": "25%" }
    ]

    ColumnLayout {
        id: watcherCol
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 9

        // 1. Live Telemetry & Armed Status Card
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: statusInner.implicitHeight + 18
            radius: watcherRoot.power.rad10
            color: watcherRoot.power.watcherArmed ? watcherRoot.power.cDanger16 : watcherRoot.power.cTileBg
            border.width: 1
            border.color: watcherRoot.power.watcherArmed
                          ? Qt.alpha(watcherRoot.power.cDanger, 0.55)
                          : watcherRoot.power.cHairline

            ColumnLayout {
                id: statusInner
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 10
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: watcherRoot.power.watcherArmed ? "● ARMED" : "○ STANDBY"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: watcherRoot.power.watcherArmed ? watcherRoot.power.cDanger : watcherRoot.power.cTextDim
                    }

                    Text {
                        text: watcherRoot.power.watcherStatusText
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 10
                        color: watcherRoot.power.cText
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "↓" + watcherRoot.power.formatSpeed(watcherRoot.power.currentRxKBs)
                              + " ↑" + watcherRoot.power.formatSpeed(watcherRoot.power.currentTxKBs)
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        color: watcherRoot.power.cTextDim
                    }
                }

                Rectangle {
                    visible: watcherRoot.power.watcherArmed
                    Layout.fillWidth: true
                    Layout.preferredHeight: 3
                    radius: 2
                    color: watcherRoot.power.cHairline

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.round(parent.width * watcherRoot.power.watcherProgress)
                        radius: 2
                        color: watcherRoot.power.cDanger
                    }
                }
            }
        }

        // 2. Trigger 1: Torrent / Download Finish
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: torRow.implicitHeight + 16
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.triggerTorrentEnabled ? watcherRoot.power.cAccent14 : watcherRoot.power.cTileBg
            border.width: 1
            border.color: watcherRoot.power.triggerTorrentEnabled
                          ? Qt.alpha(watcherRoot.power.cAccent, 0.45)
                          : watcherRoot.power.cHairline

            RowLayout {
                id: torRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 10
                spacing: 8

                // Checkbox
                Rectangle {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    radius: 4
                    color: watcherRoot.power.triggerTorrentEnabled ? watcherRoot.power.cAccent : "transparent"
                    border.width: 1.5
                    border.color: watcherRoot.power.triggerTorrentEnabled ? watcherRoot.power.cAccent : watcherRoot.power.cTextDim

                    Text {
                        anchors.centerIn: parent
                        visible: watcherRoot.power.triggerTorrentEnabled
                        text: "✓"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: watcherRoot.power.cOnAccent
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            watcherRoot.power.triggerTorrentEnabled = !watcherRoot.power.triggerTorrentEnabled;
                            watcherRoot.power.savePowerCfg();
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "Downloads / Torrents"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontSans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: watcherRoot.power.cText
                    }
                    Text {
                        text: watcherRoot.power.torrentActiveCount > 0
                              ? (watcherRoot.power.torrentActiveCount + " active · hold after done")
                              : ("Active: " + watcherRoot.power.activeDownloadsList)
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 9
                        color: watcherRoot.power.cTextDim
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Row {
                    spacing: 4
                    Repeater {
                        model: watcherRoot.torrentHoldPresets
                        delegate: Rectangle {
                            id: thBtn
                            required property var modelData
                            readonly property bool sel: watcherRoot.power.torrentHoldSec === modelData.sec
                            width: 34
                            height: 24
                            radius: watcherRoot.power.rad6
                            color: sel ? watcherRoot.power.cAccent : watcherRoot.power.cPanelBg
                            border.width: 1
                            border.color: sel ? watcherRoot.power.cAccent : watcherRoot.power.cHairline

                            Text {
                                anchors.centerIn: parent
                                text: thBtn.modelData.label
                                textFormat: Text.PlainText
                                font.family: watcherRoot.power.fontMono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                color: thBtn.sel ? watcherRoot.power.cOnAccent : watcherRoot.power.cText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    watcherRoot.power.torrentHoldSec = thBtn.modelData.sec;
                                    if (!watcherRoot.power.triggerTorrentEnabled) watcherRoot.power.triggerTorrentEnabled = true;
                                    watcherRoot.power.savePowerCfg();
                                }
                            }
                        }
                    }
                }
            }
        }

        // 3. Trigger 2: Wi-Fi / Network Idle Drop
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: wifiRow.implicitHeight + 16
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.triggerWifiEnabled ? watcherRoot.power.cAccent14 : watcherRoot.power.cTileBg
            border.width: 1
            border.color: watcherRoot.power.triggerWifiEnabled
                          ? Qt.alpha(watcherRoot.power.cAccent, 0.45)
                          : watcherRoot.power.cHairline

            RowLayout {
                id: wifiRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 10
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    radius: 4
                    color: watcherRoot.power.triggerWifiEnabled ? watcherRoot.power.cAccent : "transparent"
                    border.width: 1.5
                    border.color: watcherRoot.power.triggerWifiEnabled ? watcherRoot.power.cAccent : watcherRoot.power.cTextDim

                    Text {
                        anchors.centerIn: parent
                        visible: watcherRoot.power.triggerWifiEnabled
                        text: "✓"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: watcherRoot.power.cOnAccent
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            watcherRoot.power.triggerWifiEnabled = !watcherRoot.power.triggerWifiEnabled;
                            watcherRoot.power.savePowerCfg();
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "Wi-Fi / Network Idle"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontSans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: watcherRoot.power.cText
                    }
                    Text {
                        text: watcherRoot.power.wifiConnected
                              ? ("Connected: " + (watcherRoot.power.wifiSsid || "online"))
                              : "Disconnected"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 9
                        color: watcherRoot.power.cTextDim
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Row {
                    spacing: 4
                    Repeater {
                        model: watcherRoot.wifiMinPresets
                        delegate: Rectangle {
                            id: wmBtn
                            required property var modelData
                            readonly property bool sel: watcherRoot.power.wifiStopMinutes === modelData.mins
                            width: 34
                            height: 24
                            radius: watcherRoot.power.rad6
                            color: sel ? watcherRoot.power.cAccent : watcherRoot.power.cPanelBg
                            border.width: 1
                            border.color: sel ? watcherRoot.power.cAccent : watcherRoot.power.cHairline

                            Text {
                                anchors.centerIn: parent
                                text: wmBtn.modelData.label
                                textFormat: Text.PlainText
                                font.family: watcherRoot.power.fontMono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                color: wmBtn.sel ? watcherRoot.power.cOnAccent : watcherRoot.power.cText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    watcherRoot.power.wifiStopMinutes = wmBtn.modelData.mins;
                                    if (!watcherRoot.power.triggerWifiEnabled) watcherRoot.power.triggerWifiEnabled = true;
                                    watcherRoot.power.savePowerCfg();
                                }
                            }
                        }
                    }
                }
            }
        }

        // 4. Trigger 3: Watched Process Exit
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: procCol.implicitHeight + 16
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.triggerProcessEnabled ? watcherRoot.power.cAccent14 : watcherRoot.power.cTileBg
            border.width: 1
            border.color: watcherRoot.power.triggerProcessEnabled
                          ? Qt.alpha(watcherRoot.power.cAccent, 0.45)
                          : watcherRoot.power.cHairline

            ColumnLayout {
                id: procCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 10
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        radius: 4
                        color: watcherRoot.power.triggerProcessEnabled ? watcherRoot.power.cAccent : "transparent"
                        border.width: 1.5
                        border.color: watcherRoot.power.triggerProcessEnabled ? watcherRoot.power.cAccent : watcherRoot.power.cTextDim

                        Text {
                            anchors.centerIn: parent
                            visible: watcherRoot.power.triggerProcessEnabled
                            text: "✓"
                            textFormat: Text.PlainText
                            font.family: watcherRoot.power.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: watcherRoot.power.cOnAccent
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                watcherRoot.power.triggerProcessEnabled = !watcherRoot.power.triggerProcessEnabled;
                                watcherRoot.power.savePowerCfg();
                            }
                        }
                    }

                    Text {
                        text: "Process Exit"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontSans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: watcherRoot.power.cText
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: watcherRoot.power.watchedProcessRunning ? "● RUNNING" : "○ IDLE"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: watcherRoot.power.watchedProcessRunning ? watcherRoot.power.cSuccess : watcherRoot.power.cTextDim
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    Repeater {
                        model: watcherRoot.power.processPresets
                        delegate: Rectangle {
                            id: pChip
                            required property string modelData
                            readonly property bool watched: watcherRoot.power.isProcessWatched(modelData)
                            readonly property bool alive: watcherRoot.power.isProcessRunning(modelData)

                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            radius: watcherRoot.power.rad6
                            color: watched ? watcherRoot.power.cAccent : watcherRoot.power.cPanelBg
                            border.width: 1
                            border.color: alive ? watcherRoot.power.cSuccess
                                        : (watched ? watcherRoot.power.cAccent : watcherRoot.power.cHairline)

                            Text {
                                anchors.centerIn: parent
                                text: (pChip.alive ? "● " : "") + pChip.modelData
                                textFormat: Text.PlainText
                                font.family: watcherRoot.power.fontMono
                                font.pixelSize: 10
                                font.weight: pChip.watched ? Font.Bold : Font.Medium
                                color: pChip.watched ? watcherRoot.power.cOnAccent : watcherRoot.power.cText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: watcherRoot.power.toggleWatchedProcess(pChip.modelData)
                            }
                        }
                    }
                }
            }
        }

        // 5. Trigger 4: Low Battery Threshold
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: batRow.implicitHeight + 16
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.triggerBatteryEnabled ? watcherRoot.power.cAccent14 : watcherRoot.power.cTileBg
            border.width: 1
            border.color: watcherRoot.power.triggerBatteryEnabled
                          ? Qt.alpha(watcherRoot.power.cAccent, 0.45)
                          : watcherRoot.power.cHairline

            RowLayout {
                id: batRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 10
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    radius: 4
                    color: watcherRoot.power.triggerBatteryEnabled ? watcherRoot.power.cAccent : "transparent"
                    border.width: 1.5
                    border.color: watcherRoot.power.triggerBatteryEnabled ? watcherRoot.power.cAccent : watcherRoot.power.cTextDim

                    Text {
                        anchors.centerIn: parent
                        visible: watcherRoot.power.triggerBatteryEnabled
                        text: "✓"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: watcherRoot.power.cOnAccent
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            watcherRoot.power.triggerBatteryEnabled = !watcherRoot.power.triggerBatteryEnabled;
                            watcherRoot.power.savePowerCfg();
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "Battery Threshold"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontSans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: watcherRoot.power.cText
                    }
                    Text {
                        text: SystemState.hasBattery
                              ? ("Now: " + SystemState.batteryPercent + "% (" + SystemState.batteryStatus + ")")
                              : "No battery detected"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 9
                        color: watcherRoot.power.cTextDim
                    }
                }

                Row {
                    spacing: 4
                    Repeater {
                        model: watcherRoot.batPresets
                        delegate: Rectangle {
                            id: bBtn
                            required property var modelData
                            readonly property bool sel: watcherRoot.power.batteryThresholdPct === modelData.pct
                            width: 36
                            height: 24
                            radius: watcherRoot.power.rad6
                            color: sel ? watcherRoot.power.cAccent : watcherRoot.power.cPanelBg
                            border.width: 1
                            border.color: sel ? watcherRoot.power.cAccent : watcherRoot.power.cHairline

                            Text {
                                anchors.centerIn: parent
                                text: bBtn.modelData.label
                                textFormat: Text.PlainText
                                font.family: watcherRoot.power.fontMono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                color: bBtn.sel ? watcherRoot.power.cOnAccent : watcherRoot.power.cText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    watcherRoot.power.batteryThresholdPct = bBtn.modelData.pct;
                                    if (!watcherRoot.power.triggerBatteryEnabled) watcherRoot.power.triggerBatteryEnabled = true;
                                    watcherRoot.power.savePowerCfg();
                                }
                            }
                        }
                    }
                }
            }
        }

        // 6. Target Action + Arm/Disarm Button
        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            Repeater {
                model: watcherRoot.power.automationActions
                delegate: Rectangle {
                    id: waBtn
                    required property var modelData
                    readonly property bool sel: watcherRoot.power.watcherTargetAction === modelData.id

                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: watcherRoot.power.rad8
                    color: sel ? watcherRoot.power.cAccent14
                         : (waMa.containsMouse ? watcherRoot.power.cHoverTint : watcherRoot.power.cTileBg)
                    border.width: 1
                    border.color: sel ? watcherRoot.power.cAccent : watcherRoot.power.cHairline

                    Text {
                        anchors.centerIn: parent
                        text: waBtn.modelData.label
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontSans
                        font.pixelSize: 11
                        font.weight: waBtn.sel ? Font.DemiBold : Font.Medium
                        color: waBtn.sel ? watcherRoot.power.cAccent : watcherRoot.power.cText
                    }

                    MouseArea {
                        id: waMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (!watcherRoot.power.watcherArmed) watcherRoot.power.watcherTargetAction = waBtn.modelData.id
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.watcherArmed
                   ? (armMa.containsMouse ? Qt.darker(watcherRoot.power.cDanger, 1.08) : watcherRoot.power.cDanger)
                   : (armMa.containsMouse ? Qt.lighter(watcherRoot.power.cAccent, 1.06) : watcherRoot.power.cAccent)

            Text {
                anchors.centerIn: parent
                text: watcherRoot.power.watcherArmed
                      ? "DISARM TRIGGERS"
                      : ("ARM TRIGGERS → " + watcherRoot.power.actionLabel(watcherRoot.power.watcherTargetAction).toUpperCase())
                textFormat: Text.PlainText
                font.family: watcherRoot.power.fontMono
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1
                color: watcherRoot.power.cOnAccent
            }

            MouseArea {
                id: armMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: watcherRoot.power.toggleTriggerArm()
            }
        }
    }
}
