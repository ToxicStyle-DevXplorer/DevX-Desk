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

    function presetIdx(list: var, key: string, val: int): int {
        for (let i = 0; i < list.length; i++) {
            if (list[i][key] === val) return i;
        }
        return -1;
    }

    function actionIdx(id: string): int {
        const list = power.automationActions;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === id) return i;
        }
        return 0;
    }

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

            Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
            Behavior on border.color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

            ColumnLayout {
                id: statusInner
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                anchors.rightMargin: 12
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

        // 2. Trigger 1: Torrent / Download Finish (unified left indent + right-pinned small pills)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(50, torRow.implicitHeight + 16)
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.triggerTorrentEnabled ? watcherRoot.power.cAccent14 : watcherRoot.power.cTileBg
            border.width: 1
            border.color: watcherRoot.power.triggerTorrentEnabled
                          ? Qt.alpha(watcherRoot.power.cAccent, 0.45)
                          : watcherRoot.power.cHairline

            Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
            Behavior on border.color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

            RowLayout {
                id: torRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                // Checkbox
                Rectangle {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    Layout.alignment: Qt.AlignVCenter
                    radius: 4
                    color: watcherRoot.power.triggerTorrentEnabled ? watcherRoot.power.cAccent : "transparent"
                    border.width: 1.5
                    border.color: watcherRoot.power.triggerTorrentEnabled ? watcherRoot.power.cAccent : watcherRoot.power.cTextDim
                    scale: torCbMa.pressed ? 0.88 : ((watcherRoot.power.iosAnimOn && torCbMa.containsMouse) ? 1.08 : 1.0)
                    Behavior on scale {
                        enabled: watcherRoot.power.iosAnimOn
                        NumberAnimation { duration: torCbMa.pressed ? 90 : 220; easing.type: torCbMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                    }
                    Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                    Behavior on border.color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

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
                        id: torCbMa
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            watcherRoot.power.triggerTorrentEnabled = !watcherRoot.power.triggerTorrentEnabled;
                            watcherRoot.power.savePowerCfg();
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Downloads / Torrents"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontSans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: watcherRoot.power.cText
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: watcherRoot.power.torrentActiveCount > 0
                              ? (watcherRoot.power.torrentActiveCount + " active · hold after done")
                              : ("Active: " + watcherRoot.power.activeDownloadsList)
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 9
                        color: watcherRoot.power.cTextDim
                    }
                }

                // Right-pinned compact preset group with GPU sliding capsule
                Item {
                    id: torSegBox
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    Layout.preferredWidth: torPresetRow.implicitWidth
                    Layout.preferredHeight: 24
                    readonly property int selIdx: watcherRoot.presetIdx(watcherRoot.torrentHoldPresets, "sec", watcherRoot.power.torrentHoldSec)
                    readonly property Item activeChip: (selIdx >= 0 && torRep.count > selIdx) ? torRep.itemAt(selIdx) : null

                    Rectangle {
                        visible: torSegBox.activeChip !== null
                        x: 0
                        y: 0
                        width: 36
                        height: 24
                        radius: watcherRoot.power.rad6
                        color: watcherRoot.power.cAccent
                        transform: Translate {
                            x: torSegBox.activeChip ? Math.round(torSegBox.activeChip.x) : 0
                            Behavior on x {
                                enabled: watcherRoot.power.iosAnimOn
                                NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.72 }
                            }
                        }
                    }

                    Row {
                        id: torPresetRow
                        spacing: 4
                        Repeater {
                            id: torRep
                            model: watcherRoot.torrentHoldPresets
                            delegate: Rectangle {
                                id: thBtn
                                required property var modelData
                                readonly property bool sel: watcherRoot.power.torrentHoldSec === modelData.sec
                                width: 36
                                height: 24
                                radius: watcherRoot.power.rad6
                                color: sel ? "transparent" : (thMa.containsMouse ? watcherRoot.power.cHoverTint : watcherRoot.power.cPanelBg)
                                border.width: sel ? 0 : 1
                                border.color: watcherRoot.power.cHairline
                                scale: thMa.pressed ? 0.94 : ((watcherRoot.power.iosAnimOn && thMa.containsMouse && !sel) ? 1.02 : 1.0)
                                Behavior on scale {
                                    enabled: watcherRoot.power.iosAnimOn
                                    NumberAnimation { duration: thMa.pressed ? 90 : 220; easing.type: thMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                                }
                                Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: thBtn.modelData.label
                                    textFormat: Text.PlainText
                                    font.family: watcherRoot.power.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    color: thBtn.sel ? watcherRoot.power.cOnAccent : watcherRoot.power.cText
                                    Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                                }

                                MouseArea {
                                    id: thMa
                                    anchors.fill: parent
                                    hoverEnabled: true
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
        }

        // 3. Trigger 2: Wi-Fi / Network Idle Drop
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(50, wifiRow.implicitHeight + 16)
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.triggerWifiEnabled ? watcherRoot.power.cAccent14 : watcherRoot.power.cTileBg
            border.width: 1
            border.color: watcherRoot.power.triggerWifiEnabled
                          ? Qt.alpha(watcherRoot.power.cAccent, 0.45)
                          : watcherRoot.power.cHairline

            Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
            Behavior on border.color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

            RowLayout {
                id: wifiRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    Layout.alignment: Qt.AlignVCenter
                    radius: 4
                    color: watcherRoot.power.triggerWifiEnabled ? watcherRoot.power.cAccent : "transparent"
                    border.width: 1.5
                    border.color: watcherRoot.power.triggerWifiEnabled ? watcherRoot.power.cAccent : watcherRoot.power.cTextDim
                    scale: wifiCbMa.pressed ? 0.88 : ((watcherRoot.power.iosAnimOn && wifiCbMa.containsMouse) ? 1.08 : 1.0)
                    Behavior on scale {
                        enabled: watcherRoot.power.iosAnimOn
                        NumberAnimation { duration: wifiCbMa.pressed ? 90 : 220; easing.type: wifiCbMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                    }
                    Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                    Behavior on border.color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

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
                        id: wifiCbMa
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            watcherRoot.power.triggerWifiEnabled = !watcherRoot.power.triggerWifiEnabled;
                            watcherRoot.power.savePowerCfg();
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Wi-Fi / Network Idle"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontSans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: watcherRoot.power.cText
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: watcherRoot.power.wifiConnected
                              ? ("Connected: " + (watcherRoot.power.wifiSsid || "online"))
                              : "Disconnected"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 9
                        color: watcherRoot.power.cTextDim
                    }
                }

                Item {
                    id: wifiSegBox
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    Layout.preferredWidth: wifiPresetRow.implicitWidth
                    Layout.preferredHeight: 24
                    readonly property int selIdx: watcherRoot.presetIdx(watcherRoot.wifiMinPresets, "mins", watcherRoot.power.wifiStopMinutes)
                    readonly property Item activeChip: (selIdx >= 0 && wifiRep.count > selIdx) ? wifiRep.itemAt(selIdx) : null

                    Rectangle {
                        visible: wifiSegBox.activeChip !== null
                        x: 0
                        y: 0
                        width: 36
                        height: 24
                        radius: watcherRoot.power.rad6
                        color: watcherRoot.power.cAccent
                        transform: Translate {
                            x: wifiSegBox.activeChip ? Math.round(wifiSegBox.activeChip.x) : 0
                            Behavior on x {
                                enabled: watcherRoot.power.iosAnimOn
                                NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.72 }
                            }
                        }
                    }

                    Row {
                        id: wifiPresetRow
                        spacing: 4
                        Repeater {
                            id: wifiRep
                            model: watcherRoot.wifiMinPresets
                            delegate: Rectangle {
                                id: wmBtn
                                required property var modelData
                                readonly property bool sel: watcherRoot.power.wifiStopMinutes === modelData.mins
                                width: 36
                                height: 24
                                radius: watcherRoot.power.rad6
                                color: sel ? "transparent" : (wmMa.containsMouse ? watcherRoot.power.cHoverTint : watcherRoot.power.cPanelBg)
                                border.width: sel ? 0 : 1
                                border.color: watcherRoot.power.cHairline
                                scale: wmMa.pressed ? 0.94 : ((watcherRoot.power.iosAnimOn && wmMa.containsMouse && !sel) ? 1.02 : 1.0)
                                Behavior on scale {
                                    enabled: watcherRoot.power.iosAnimOn
                                    NumberAnimation { duration: wmMa.pressed ? 90 : 220; easing.type: wmMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                                }
                                Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: wmBtn.modelData.label
                                    textFormat: Text.PlainText
                                    font.family: watcherRoot.power.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    color: wmBtn.sel ? watcherRoot.power.cOnAccent : watcherRoot.power.cText
                                    Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                                }

                                MouseArea {
                                    id: wmMa
                                    anchors.fill: parent
                                    hoverEnabled: true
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
        }

        // 4. Trigger 3: Watched Process Exit (5 equal-width 26px chips)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: procCol.implicitHeight + 18
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.triggerProcessEnabled ? watcherRoot.power.cAccent14 : watcherRoot.power.cTileBg
            border.width: 1
            border.color: watcherRoot.power.triggerProcessEnabled
                          ? Qt.alpha(watcherRoot.power.cAccent, 0.45)
                          : watcherRoot.power.cHairline

            Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
            Behavior on border.color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

            ColumnLayout {
                id: procCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        Layout.alignment: Qt.AlignVCenter
                        radius: 4
                        color: watcherRoot.power.triggerProcessEnabled ? watcherRoot.power.cAccent : "transparent"
                        border.width: 1.5
                        border.color: watcherRoot.power.triggerProcessEnabled ? watcherRoot.power.cAccent : watcherRoot.power.cTextDim
                        scale: procCbMa.pressed ? 0.88 : ((watcherRoot.power.iosAnimOn && procCbMa.containsMouse) ? 1.08 : 1.0)
                        Behavior on scale {
                            enabled: watcherRoot.power.iosAnimOn
                            NumberAnimation { duration: procCbMa.pressed ? 90 : 220; easing.type: procCbMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                        }
                        Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                        Behavior on border.color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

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
                            id: procCbMa
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                watcherRoot.power.triggerProcessEnabled = !watcherRoot.power.triggerProcessEnabled;
                                watcherRoot.power.savePowerCfg();
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Process Exit"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontSans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: watcherRoot.power.cText
                    }

                    Text {
                        text: watcherRoot.power.watchedProcessRunning ? "● RUNNING" : "○ IDLE"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: watcherRoot.power.watchedProcessRunning ? watcherRoot.power.cSuccess : watcherRoot.power.cTextDim
                    }
                }

                // 5 strictly equal-width process chips (Level 2: 26px)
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
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 26
                            radius: watcherRoot.power.rad6
                            color: watched ? watcherRoot.power.cAccent : (pChipMa.containsMouse ? watcherRoot.power.cHoverTint : watcherRoot.power.cPanelBg)
                            border.width: 1
                            border.color: alive ? watcherRoot.power.cSuccess
                                        : (watched ? watcherRoot.power.cAccent : watcherRoot.power.cHairline)
                            scale: pChipMa.pressed ? 0.94 : ((watcherRoot.power.iosAnimOn && pChipMa.containsMouse) ? 1.02 : 1.0)
                            Behavior on scale {
                                enabled: watcherRoot.power.iosAnimOn
                                NumberAnimation { duration: pChipMa.pressed ? 90 : 220; easing.type: pChipMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                            }
                            Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            Behavior on border.color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: (pChip.alive ? "● " : "") + pChip.modelData
                                textFormat: Text.PlainText
                                font.family: watcherRoot.power.fontMono
                                font.pixelSize: 10
                                font.weight: pChip.watched ? Font.Bold : Font.Medium
                                color: pChip.watched ? watcherRoot.power.cOnAccent : watcherRoot.power.cText
                                Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                            }

                            MouseArea {
                                id: pChipMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: watcherRoot.power.toggleWatchedProcess(pChip.modelData)
                            }
                        }
                    }
                }
            }
        }

        // 5. Trigger 4: Low Battery Threshold (strictly aligned with triggers 1-3, right-pinned pills)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(50, batRow.implicitHeight + 16)
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.triggerBatteryEnabled ? watcherRoot.power.cAccent14 : watcherRoot.power.cTileBg
            border.width: 1
            border.color: watcherRoot.power.triggerBatteryEnabled
                          ? Qt.alpha(watcherRoot.power.cAccent, 0.45)
                          : watcherRoot.power.cHairline

            Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
            Behavior on border.color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

            RowLayout {
                id: batRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    Layout.alignment: Qt.AlignVCenter
                    radius: 4
                    color: watcherRoot.power.triggerBatteryEnabled ? watcherRoot.power.cAccent : "transparent"
                    border.width: 1.5
                    border.color: watcherRoot.power.triggerBatteryEnabled ? watcherRoot.power.cAccent : watcherRoot.power.cTextDim
                    scale: batCbMa.pressed ? 0.88 : ((watcherRoot.power.iosAnimOn && batCbMa.containsMouse) ? 1.08 : 1.0)
                    Behavior on scale {
                        enabled: watcherRoot.power.iosAnimOn
                        NumberAnimation { duration: batCbMa.pressed ? 90 : 220; easing.type: batCbMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                    }
                    Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                    Behavior on border.color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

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
                        id: batCbMa
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            watcherRoot.power.triggerBatteryEnabled = !watcherRoot.power.triggerBatteryEnabled;
                            watcherRoot.power.savePowerCfg();
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Battery Threshold"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontSans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: watcherRoot.power.cText
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: SystemState.hasBattery
                              ? ("Now: " + SystemState.batteryPercent + "% (" + SystemState.batteryStatus + ")")
                              : "No battery detected"
                        textFormat: Text.PlainText
                        font.family: watcherRoot.power.fontMono
                        font.pixelSize: 9
                        color: watcherRoot.power.cTextDim
                    }
                }

                Item {
                    id: batSegBox
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    Layout.preferredWidth: batPresetRow.implicitWidth
                    Layout.preferredHeight: 24
                    readonly property int selIdx: watcherRoot.presetIdx(watcherRoot.batPresets, "pct", watcherRoot.power.batteryThresholdPct)
                    readonly property Item activeChip: (selIdx >= 0 && batRep.count > selIdx) ? batRep.itemAt(selIdx) : null

                    Rectangle {
                        visible: batSegBox.activeChip !== null
                        x: 0
                        y: 0
                        width: 36
                        height: 24
                        radius: watcherRoot.power.rad6
                        color: watcherRoot.power.cAccent
                        transform: Translate {
                            x: batSegBox.activeChip ? Math.round(batSegBox.activeChip.x) : 0
                            Behavior on x {
                                enabled: watcherRoot.power.iosAnimOn
                                NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.72 }
                            }
                        }
                    }

                    Row {
                        id: batPresetRow
                        spacing: 4
                        Repeater {
                            id: batRep
                            model: watcherRoot.batPresets
                            delegate: Rectangle {
                                id: bBtn
                                required property var modelData
                                readonly property bool sel: watcherRoot.power.batteryThresholdPct === modelData.pct
                                width: 36
                                height: 24
                                radius: watcherRoot.power.rad6
                                color: sel ? "transparent" : (bMa.containsMouse ? watcherRoot.power.cHoverTint : watcherRoot.power.cPanelBg)
                                border.width: sel ? 0 : 1
                                border.color: watcherRoot.power.cHairline
                                scale: bMa.pressed ? 0.94 : ((watcherRoot.power.iosAnimOn && bMa.containsMouse && !sel) ? 1.02 : 1.0)
                                Behavior on scale {
                                    enabled: watcherRoot.power.iosAnimOn
                                    NumberAnimation { duration: bMa.pressed ? 90 : 220; easing.type: bMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                                }
                                Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: bBtn.modelData.label
                                    textFormat: Text.PlainText
                                    font.family: watcherRoot.power.fontMono
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    color: bBtn.sel ? watcherRoot.power.cOnAccent : watcherRoot.power.cText
                                    Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
                                }

                                MouseArea {
                                    id: bMa
                                    anchors.fill: parent
                                    hoverEnabled: true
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
        }

        // 6. Target Action Selector — Level 3: 4 equal-width medium (30px) buttons with GPU sliding highlight
        Rectangle {
            id: actSegTrack
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.cTileBg
            border.width: 1
            border.color: watcherRoot.power.cHairline

            readonly property int selIdx: watcherRoot.actionIdx(watcherRoot.power.watcherTargetAction)
            readonly property Item activeBtn: (selIdx >= 0 && waRep.count > selIdx) ? waRep.itemAt(selIdx) : null

            Rectangle {
                visible: actSegTrack.activeBtn !== null
                x: 3
                y: 3
                width: actSegTrack.activeBtn ? Math.round(actSegTrack.activeBtn.width) : 0
                height: actSegTrack.height - 6
                radius: watcherRoot.power.rad6
                color: watcherRoot.power.cAccent14
                border.width: 1
                border.color: watcherRoot.power.cAccent

                transform: Translate {
                    x: actSegTrack.activeBtn ? Math.round(actSegTrack.activeBtn.x) : 0
                    Behavior on x {
                        enabled: watcherRoot.power.iosAnimOn
                        NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.72 }
                    }
                }
                Behavior on width {
                    enabled: watcherRoot.power.iosAnimOn
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 4

                Repeater {
                    id: waRep
                    model: watcherRoot.power.automationActions
                    delegate: Rectangle {
                        id: waBtn
                        required property var modelData
                        readonly property bool sel: watcherRoot.power.watcherTargetAction === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: watcherRoot.power.rad6
                        color: (!sel && waMa.containsMouse) ? watcherRoot.power.cHoverTint : "transparent"
                        scale: waMa.pressed ? 0.94 : ((watcherRoot.power.iosAnimOn && waMa.containsMouse && !sel) ? 1.02 : 1.0)
                        Behavior on scale {
                            enabled: watcherRoot.power.iosAnimOn
                            NumberAnimation { duration: waMa.pressed ? 90 : 220; easing.type: waMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
                        }
                        Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: waBtn.modelData.label
                            textFormat: Text.PlainText
                            font.family: watcherRoot.power.fontSans
                            font.pixelSize: 11
                            font.weight: waBtn.sel ? Font.DemiBold : Font.Medium
                            color: waBtn.sel ? watcherRoot.power.cAccent : watcherRoot.power.cText
                            Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }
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
        }

        // 7. Primary CTA — Level 4: Largest full-width (40px) button
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            radius: watcherRoot.power.rad8
            color: watcherRoot.power.watcherArmed
                   ? (armMa.containsMouse ? Qt.darker(watcherRoot.power.cDanger, 1.08) : watcherRoot.power.cDanger)
                   : (armMa.containsMouse ? Qt.lighter(watcherRoot.power.cAccent, 1.06) : watcherRoot.power.cAccent)
            scale: armMa.pressed ? 0.94 : ((watcherRoot.power.iosAnimOn && armMa.containsMouse) ? 1.02 : 1.0)
            Behavior on scale {
                enabled: watcherRoot.power.iosAnimOn
                NumberAnimation { duration: armMa.pressed ? 90 : 220; easing.type: armMa.pressed ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 1.15 }
            }
            Behavior on color { enabled: watcherRoot.power.iosAnimOn; ColorAnimation { duration: 150 } }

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
