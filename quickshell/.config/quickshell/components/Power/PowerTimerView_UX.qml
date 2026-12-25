pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: timerRoot

    required property var power

    implicitHeight: timerCol.implicitHeight

    readonly property var durationPresets: [
        { "sec": 900,   "label": "15m" },
        { "sec": 1800,  "label": "30m" },
        { "sec": 3600,  "label": "1h"  },
        { "sec": 7200,  "label": "2h"  },
        { "sec": 10800, "label": "3h"  }
    ]

    readonly property var modeItems: [
        { "id": "in", "label": "COUNTDOWN" },
        { "id": "at", "label": "AT CLOCK"  }
    ]

    ColumnLayout {
        id: timerCol
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        // 1. Mode Selector (Countdown vs Exact Time)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: timerRoot.power.rad8
            color: timerRoot.power.cTileBg
            border.width: 1
            border.color: timerRoot.power.cHairline

            RowLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 4

                Repeater {
                    model: timerRoot.modeItems
                    delegate: Rectangle {
                        id: mBtn
                        required property var modelData
                        readonly property bool sel: timerRoot.power.timerMode === modelData.id

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: timerRoot.power.rad6
                        color: sel ? timerRoot.power.cAccent14 : "transparent"
                        border.width: sel ? 1 : 0
                        border.color: Qt.alpha(timerRoot.power.cAccent, 0.45)

                        Text {
                            anchors.centerIn: parent
                            text: mBtn.modelData.label
                            textFormat: Text.PlainText
                            font.family: timerRoot.power.fontMono
                            font.pixelSize: 10
                            font.weight: mBtn.sel ? Font.Bold : Font.Medium
                            font.letterSpacing: 0.8
                            color: mBtn.sel ? timerRoot.power.cAccent : timerRoot.power.cTextDim
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!timerRoot.power.timerRunning) timerRoot.power.timerMode = mBtn.modelData.id
                        }
                    }
                }
            }
        }

        // 2. Hero Countdown / Clock Display Card
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: heroTimerCol.implicitHeight + 24
            radius: timerRoot.power.rad10
            color: timerRoot.power.timerRunning ? timerRoot.power.cDanger16 : timerRoot.power.cTileBg
            border.width: 1
            border.color: timerRoot.power.timerRunning
                          ? Qt.alpha(timerRoot.power.cDanger, 0.55)
                          : timerRoot.power.cHairline

            ColumnLayout {
                id: heroTimerCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: timerRoot.power.timerRunning
                              ? ("RUNNING · " + timerRoot.power.actionLabel(timerRoot.power.timerTargetAction).toUpperCase())
                              : (timerRoot.power.timerMode === "in" ? "SCHEDULED COUNTDOWN" : "EXACT CLOCK TARGET")
                        textFormat: Text.PlainText
                        font.family: timerRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 0.9
                        color: timerRoot.power.timerRunning ? timerRoot.power.cDanger : timerRoot.power.cTextDim
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: timerRoot.power.timerRunning
                              ? ("ETA " + timerRoot.power.formatEta(timerRoot.power.timerRemainingSec))
                              : (timerRoot.power.timerMode === "in"
                                 ? ("ETA " + timerRoot.power.formatEta(timerRoot.power.timerDurationSec))
                                 : (timerRoot.power.pad2(timerRoot.power.timerAtH) + ":" + timerRoot.power.pad2(timerRoot.power.timerAtM)))
                        textFormat: Text.PlainText
                        font.family: timerRoot.power.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        color: timerRoot.power.cTextDim
                    }
                }

                // Big readout (Countdown OR Clock steppers)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        visible: timerRoot.power.timerRunning || timerRoot.power.timerMode === "in"
                        text: timerRoot.power.formatDuration(timerRoot.power.timerRunning
                              ? timerRoot.power.timerRemainingSec
                              : timerRoot.power.timerDurationSec)
                        textFormat: Text.PlainText
                        font.family: timerRoot.power.fontMono
                        font.pixelSize: 32
                        font.weight: Font.Bold
                        color: timerRoot.power.timerRunning ? timerRoot.power.cDanger : timerRoot.power.cText
                    }

                    // Exact clock H:M steppers when mode === "at" and not running
                    RowLayout {
                        visible: !timerRoot.power.timerRunning && timerRoot.power.timerMode === "at"
                        spacing: 6

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 32
                            radius: timerRoot.power.rad6
                            color: timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            Text { anchors.centerIn: parent; text: "−"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 14; color: timerRoot.power.cText }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: timerRoot.power.timerAtH = (timerRoot.power.timerAtH + 23) % 24 }
                        }

                        Text {
                            text: timerRoot.power.pad2(timerRoot.power.timerAtH)
                            textFormat: Text.PlainText
                            font.family: timerRoot.power.fontMono
                            font.pixelSize: 30
                            font.weight: Font.Bold
                            color: timerRoot.power.cText
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 32
                            radius: timerRoot.power.rad6
                            color: timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            Text { anchors.centerIn: parent; text: "+"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 14; color: timerRoot.power.cText }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: timerRoot.power.timerAtH = (timerRoot.power.timerAtH + 1) % 24 }
                        }

                        Text {
                            text: ":"
                            textFormat: Text.PlainText
                            font.family: timerRoot.power.fontMono
                            font.pixelSize: 28
                            font.weight: Font.Bold
                            color: timerRoot.power.cTextDim
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 32
                            radius: timerRoot.power.rad6
                            color: timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            Text { anchors.centerIn: parent; text: "−"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 14; color: timerRoot.power.cText }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: timerRoot.power.timerAtM = (timerRoot.power.timerAtM + 55) % 60 }
                        }

                        Text {
                            text: timerRoot.power.pad2(timerRoot.power.timerAtM)
                            textFormat: Text.PlainText
                            font.family: timerRoot.power.fontMono
                            font.pixelSize: 30
                            font.weight: Font.Bold
                            color: timerRoot.power.cText
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 32
                            radius: timerRoot.power.rad6
                            color: timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            Text { anchors.centerIn: parent; text: "+"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 14; color: timerRoot.power.cText }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: timerRoot.power.timerAtM = (timerRoot.power.timerAtM + 5) % 60 }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // +5m / -5m quick nudges in countdown mode
                    Row {
                        visible: !timerRoot.power.timerRunning && timerRoot.power.timerMode === "in"
                        spacing: 5

                        Rectangle {
                            width: 40
                            height: 28
                            radius: timerRoot.power.rad6
                            color: timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            Text { anchors.centerIn: parent; text: "-5m"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 10; font.weight: Font.Bold; color: timerRoot.power.cText }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    timerRoot.power.timerDurationSec = Math.max(60, timerRoot.power.timerDurationSec - 300);
                                    timerRoot.power.timerRemainingSec = timerRoot.power.timerDurationSec;
                                }
                            }
                        }

                        Rectangle {
                            width: 40
                            height: 28
                            radius: timerRoot.power.rad6
                            color: timerRoot.power.cPanelBg
                            border.width: 1
                            border.color: timerRoot.power.cHairline
                            Text { anchors.centerIn: parent; text: "+5m"; textFormat: Text.PlainText; font.family: timerRoot.power.fontMono; font.pixelSize: 10; font.weight: Font.Bold; color: timerRoot.power.cText }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    timerRoot.power.timerDurationSec = Math.min(86400, timerRoot.power.timerDurationSec + 300);
                                    timerRoot.power.timerRemainingSec = timerRoot.power.timerDurationSec;
                                }
                            }
                        }
                    }
                }

                // Progress bar while running
                Rectangle {
                    visible: timerRoot.power.timerRunning
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4
                    radius: 2
                    color: timerRoot.power.cHairline

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.round(parent.width * timerRoot.power.timerProgress)
                        radius: 2
                        color: timerRoot.power.cDanger
                    }
                }
            }
        }

        // 3. Duration Presets (Countdown mode)
        RowLayout {
            visible: timerRoot.power.timerMode === "in" && !timerRoot.power.timerRunning
            Layout.fillWidth: true
            spacing: 5

            Repeater {
                model: timerRoot.durationPresets
                delegate: Rectangle {
                    id: tPreset
                    required property var modelData
                    readonly property bool sel: timerRoot.power.timerDurationSec === modelData.sec

                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: timerRoot.power.rad8
                    color: sel ? timerRoot.power.cAccent14
                         : (tpMa.containsMouse ? timerRoot.power.cHoverTint : timerRoot.power.cTileBg)
                    border.width: 1
                    border.color: sel ? timerRoot.power.cAccent : timerRoot.power.cHairline

                    Text {
                        anchors.centerIn: parent
                        text: tPreset.modelData.label
                        textFormat: Text.PlainText
                        font.family: timerRoot.power.fontMono
                        font.pixelSize: 11
                        font.weight: tPreset.sel ? Font.Bold : Font.Medium
                        color: tPreset.sel ? timerRoot.power.cAccent : timerRoot.power.cText
                    }

                    MouseArea {
                        id: tpMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            timerRoot.power.timerDurationSec = tPreset.modelData.sec;
                            timerRoot.power.timerRemainingSec = tPreset.modelData.sec;
                        }
                    }
                }
            }
        }

        // 4. Target Action Selector
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            Text {
                text: "ACTION ON COMPLETE"
                textFormat: Text.PlainText
                font.family: timerRoot.power.fontMono
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 0.8
                color: timerRoot.power.cTextDim
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: timerRoot.power.automationActions
                    delegate: Rectangle {
                        id: actBtn
                        required property var modelData
                        readonly property bool sel: timerRoot.power.timerTargetAction === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: timerRoot.power.rad8
                        color: sel ? timerRoot.power.cAccent14
                             : (actMa.containsMouse ? timerRoot.power.cHoverTint : timerRoot.power.cTileBg)
                        border.width: 1
                        border.color: sel ? timerRoot.power.cAccent : timerRoot.power.cHairline

                        Text {
                            anchors.centerIn: parent
                            text: actBtn.modelData.label
                            textFormat: Text.PlainText
                            font.family: timerRoot.power.fontSans
                            font.pixelSize: 11
                            font.weight: actBtn.sel ? Font.DemiBold : Font.Medium
                            color: actBtn.sel ? timerRoot.power.cAccent : timerRoot.power.cText
                        }

                        MouseArea {
                            id: actMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!timerRoot.power.timerRunning) timerRoot.power.timerTargetAction = actBtn.modelData.id
                        }
                    }
                }
            }
        }

        // 5. Start / Cancel Primary Button
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: timerRoot.power.rad8
            color: timerRoot.power.timerRunning
                   ? (startMa.containsMouse ? Qt.darker(timerRoot.power.cDanger, 1.08) : timerRoot.power.cDanger)
                   : (startMa.containsMouse ? Qt.lighter(timerRoot.power.cAccent, 1.06) : timerRoot.power.cAccent)

            Text {
                anchors.centerIn: parent
                text: timerRoot.power.timerRunning
                      ? "CANCEL TIMER"
                      : ("START TIMER → " + timerRoot.power.actionLabel(timerRoot.power.timerTargetAction).toUpperCase())
                textFormat: Text.PlainText
                font.family: timerRoot.power.fontMono
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1
                color: timerRoot.power.cOnAccent
            }

            MouseArea {
                id: startMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (timerRoot.power.timerRunning) {
                        timerRoot.power.timerRunning = false;
                        timerRoot.power.timerRemainingSec = timerRoot.power.timerDurationSec;
                        timerRoot.power.flashStatus("Timer cancelled");
                    } else if (timerRoot.power.timerMode === "at") {
                        timerRoot.power.startTimerAtTarget();
                    } else {
                        timerRoot.power.timerRemainingSec = timerRoot.power.timerDurationSec;
                        timerRoot.power.timerRunning = true;
                        timerRoot.power.flashStatus("Timer started · " + timerRoot.power.fmtDur(timerRoot.power.timerDurationSec));
                    }
                }
            }
        }
    }
}
