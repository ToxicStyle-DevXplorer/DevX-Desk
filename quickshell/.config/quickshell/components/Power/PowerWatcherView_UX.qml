import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: watchView
    required property var power
    visible: power.centerTab === 0
    spacing: 0

    readonly property bool isTargetShutdown: power.watcherTargetAction === "poweroff"

    // 1. Single-line live telemetry row
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 36

        Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: "↓ " + watchView.power.formatSpeed(watchView.power.currentRxKBs)
                  + " · ↑ " + watchView.power.formatSpeed(watchView.power.currentTxKBs)
                  + " · Wi-Fi: " + (watchView.power.wifiConnected ? (watchView.power.wifiSsid || "OK") : "Disconnected")
                  + " · " + (watchView.power.watcherArmed ? watchView.power.watcherStatusText : watchView.power.activeDownloadsList)
            font.family: watchView.power.fontMono
            font.pixelSize: 11
            font.weight: Font.Medium
            color: watchView.power.watcherArmed ? watchView.power.kInk : watchView.power.kMuted
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: watchView.power.kHairline
        }

        // Sharp 2px progress hairline while armed and counting
        Rectangle {
            visible: watchView.power.watcherArmed && watchView.power.watcherProgress > 0
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            height: 2
            width: parent.width * watchView.power.watcherProgress
            radius: 0
            color: watchView.isTargetShutdown ? watchView.power.kCrimson : watchView.power.kInk
            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        }
    }

    // 2. Row 1: Torrent trigger (toggle + 30s/1m/3m)
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 46

        RowLayout {
            anchors.fill: parent
            spacing: 10

            Item {
                implicitWidth: torLbl.implicitWidth
                implicitHeight: 24

                Text {
                    id: torLbl
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Torrent  " + (watchView.power.triggerTorrentEnabled ? "[ON]" : "[OFF]")
                    font.family: watchView.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: watchView.power.triggerTorrentEnabled || torTogMa.containsMouse ? watchView.power.kInk : watchView.power.kMuted
                    Behavior on color { ColorAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    id: torTogMa
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        watchView.power.triggerTorrentEnabled = !watchView.power.triggerTorrentEnabled;
                        watchView.power.watcherMode = "torrent";
                        watchView.power.idleHoldElapsedSec = 0;
                        watchView.power.savePowerCfg();
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Row {
                spacing: 12
                opacity: watchView.power.triggerTorrentEnabled ? 1.0 : 0.45
                Behavior on opacity { NumberAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }

                Repeater {
                    model: [
                        { value: 30,  label: "30s" },
                        { value: 60,  label: "1m"  },
                        { value: 180, label: "3m"  }
                    ]
                    delegate: Text {
                        id: torOpt
                        required property var modelData
                        readonly property bool isSel: watchView.power.torrentHoldSec === modelData.value
                        text: modelData.label
                        font.family: watchView.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        font.underline: watchView.power.triggerTorrentEnabled && isSel
                        color: (watchView.power.triggerTorrentEnabled && isSel) || torOptMa.containsMouse ? watchView.power.kInk : watchView.power.kMuted
                        Behavior on color { ColorAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }

                        MouseArea {
                            id: torOptMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                watchView.power.triggerTorrentEnabled = true;
                                watchView.power.watcherMode = "torrent";
                                watchView.power.torrentHoldSec = torOpt.modelData.value;
                                watchView.power.idleHoldElapsedSec = 0;
                                watchView.power.savePowerCfg();
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: watchView.power.kHairline
        }
    }

    // 3. Row 2: Wi-Fi Drop trigger (toggle + 5m/10m/15m/30m)
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 46

        RowLayout {
            anchors.fill: parent
            spacing: 10

            Item {
                implicitWidth: wfLbl.implicitWidth
                implicitHeight: 24

                Text {
                    id: wfLbl
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Wi-Fi Drop  " + (watchView.power.triggerWifiEnabled ? "[ON]" : "[OFF]")
                    font.family: watchView.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: watchView.power.triggerWifiEnabled || wfTogMa.containsMouse ? watchView.power.kInk : watchView.power.kMuted
                    Behavior on color { ColorAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    id: wfTogMa
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        watchView.power.triggerWifiEnabled = !watchView.power.triggerWifiEnabled;
                        watchView.power.watcherMode = "wifi_stop";
                        watchView.power.zeroTrafficElapsedSec = 0;
                        watchView.power.savePowerCfg();
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Row {
                spacing: 12
                opacity: watchView.power.triggerWifiEnabled ? 1.0 : 0.45
                Behavior on opacity { NumberAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }

                Repeater {
                    model: [
                        { value: 5,  label: "5m"  },
                        { value: 10, label: "10m" },
                        { value: 15, label: "15m" },
                        { value: 30, label: "30m" }
                    ]
                    delegate: Text {
                        id: wfOpt
                        required property var modelData
                        readonly property bool isSel: watchView.power.wifiStopMinutes === modelData.value
                        text: modelData.label
                        font.family: watchView.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        font.underline: watchView.power.triggerWifiEnabled && isSel
                        color: (watchView.power.triggerWifiEnabled && isSel) || wfOptMa.containsMouse ? watchView.power.kInk : watchView.power.kMuted
                        Behavior on color { ColorAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }

                        MouseArea {
                            id: wfOptMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                watchView.power.triggerWifiEnabled = true;
                                watchView.power.watcherMode = "wifi_stop";
                                watchView.power.wifiStopMinutes = wfOpt.modelData.value;
                                watchView.power.zeroTrafficElapsedSec = 0;
                                watchView.power.savePowerCfg();
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: watchView.power.kHairline
        }
    }

    // 4. Row 3: Process trigger (toggle + individual selectable chips)
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 46

        RowLayout {
            anchors.fill: parent
            spacing: 10

            Item {
                implicitWidth: prcLbl.implicitWidth
                implicitHeight: 24

                Text {
                    id: prcLbl
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Process  " + (watchView.power.triggerProcessEnabled ? "[ON]" : "[OFF]")
                    font.family: watchView.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: watchView.power.triggerProcessEnabled || prcTogMa.containsMouse ? watchView.power.kInk : watchView.power.kMuted
                    Behavior on color { ColorAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    id: prcTogMa
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        watchView.power.triggerProcessEnabled = !watchView.power.triggerProcessEnabled;
                        watchView.power.watcherMode = "process";
                        watchView.power.procHoldElapsedSec = 0;
                        watchView.power.savePowerCfg();
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Row {
                spacing: 12
                opacity: watchView.power.triggerProcessEnabled ? 1.0 : 0.55
                Behavior on opacity { NumberAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }

                Repeater {
                    model: watchView.power.processPresets
                    delegate: Item {
                        id: procChip
                        required property string modelData
                        readonly property bool isSel: watchView.power.isProcessWatched(modelData)
                        readonly property bool isAlive: watchView.power.isProcessRunning(modelData)
                        width: chipRow.implicitWidth
                        height: 24

                        Row {
                            id: chipRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Rectangle {
                                visible: procChip.isAlive
                                anchors.verticalCenter: parent.verticalCenter
                                width: 4
                                height: 4
                                radius: 0
                                color: procChip.isSel ? watchView.power.kInk : watchView.power.kMuted
                            }

                            Text {
                                text: procChip.modelData
                                font.family: watchView.power.fontMono
                                font.pixelSize: 11
                                font.weight: procChip.isAlive ? Font.Bold : Font.Medium
                                font.underline: procChip.isSel
                                color: (procChip.isSel && watchView.power.triggerProcessEnabled) || procChipMa.containsMouse
                                       ? watchView.power.kInk
                                       : watchView.power.kMuted
                                Behavior on color { ColorAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }
                            }
                        }

                        MouseArea {
                            id: procChipMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: watchView.power.toggleWatchedProcess(procChip.modelData)
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: watchView.power.kHairline
        }
    }

    // 5. Row 4: Battery trigger (toggle + 10%/15%/20%/30%)
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 46

        RowLayout {
            anchors.fill: parent
            spacing: 10

            Item {
                implicitWidth: batLbl.implicitWidth
                implicitHeight: 24

                Text {
                    id: batLbl
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Battery  " + (watchView.power.triggerBatteryEnabled ? "[ON]" : "[OFF]")
                    font.family: watchView.power.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: watchView.power.triggerBatteryEnabled || batTogMa.containsMouse ? watchView.power.kInk : watchView.power.kMuted
                    Behavior on color { ColorAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    id: batTogMa
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        watchView.power.triggerBatteryEnabled = !watchView.power.triggerBatteryEnabled;
                        watchView.power.watcherMode = "battery";
                        watchView.power.savePowerCfg();
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Row {
                spacing: 12
                opacity: watchView.power.triggerBatteryEnabled ? 1.0 : 0.45
                Behavior on opacity { NumberAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }

                Repeater {
                    model: [
                        { value: 10, label: "10%" },
                        { value: 15, label: "15%" },
                        { value: 20, label: "20%" },
                        { value: 30, label: "30%" }
                    ]
                    delegate: Text {
                        id: batOpt
                        required property var modelData
                        readonly property bool isSel: watchView.power.batteryThresholdPct === modelData.value
                        text: modelData.label
                        font.family: watchView.power.fontMono
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        font.underline: watchView.power.triggerBatteryEnabled && isSel
                        color: (watchView.power.triggerBatteryEnabled && isSel) || batOptMa.containsMouse ? watchView.power.kInk : watchView.power.kMuted
                        Behavior on color { ColorAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }

                        MouseArea {
                            id: batOptMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                watchView.power.triggerBatteryEnabled = true;
                                watchView.power.watcherMode = "battery";
                                watchView.power.batteryThresholdPct = batOpt.modelData.value;
                                watchView.power.savePowerCfg();
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: watchView.power.kHairline
        }
    }

    Item { Layout.fillHeight: true; Layout.minimumHeight: 16 }

    // 6. Full-width sharp primary ARM / DISARM strip
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        Layout.bottomMargin: 16
        radius: 0
        color: {
            if (watchView.power.watcherArmed) {
                return armMa.containsMouse ? watchView.power.kInk : watchView.power.kCrimson;
            }
            if (watchView.isTargetShutdown) {
                return armMa.containsMouse ? watchView.power.kInk : watchView.power.kCrimson;
            }
            return armMa.containsMouse ? watchView.power.kMuted : watchView.power.kInk;
        }
        Behavior on color { ColorAnimation { duration: watchView.power.animMs; easing.type: Easing.OutCubic } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: watchView.power.watcherArmed
                      ? ("DISARM · " + watchView.power.activeTriggerSummary().toUpperCase())
                      : ("ARM → " + watchView.power.actionLabel(watchView.power.watcherTargetAction).toUpperCase())
                font.family: watchView.power.fontMono
                font.pixelSize: 12
                font.weight: Font.Medium
                font.letterSpacing: 1
                color: "#FFFFFF"
            }

            Text {
                text: watchView.power.watcherArmed
                      ? "[ARMED]"
                      : (watchView.power.anyTriggerEnabled ? "[READY]" : "[NO TRIGGER]")
                font.family: watchView.power.fontMono
                font.pixelSize: 11
                font.weight: Font.Medium
                color: Qt.rgba(1, 1, 1, 0.90)
            }
        }

        MouseArea {
            id: armMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: watchView.power.toggleTriggerArm()
        }
    }
}
